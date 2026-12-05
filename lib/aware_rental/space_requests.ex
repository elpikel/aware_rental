defmodule AwareRental.SpaceRequests do
  @moduledoc false

  import Ecto.Query

  alias AwareRental.Jobs
  alias AwareRental.MoveIn
  alias AwareRental.Properties.Filter
  alias AwareRental.Repo
  alias AwareRental.SpaceRequests.Notifier
  alias AwareRental.SpaceRequests.SpaceRequest
  alias AwareRental.Voivodeships
  alias AwareRental.Workers.DeliverSpaceRequestCopy
  alias AwareRental.Workers.MatchSpaceRequest

  @periods [:days_30, :days_90, :months_12]
  @default_period :days_30
  @area_bands [:under_2000, :from_2000_to_4999, :from_5000_to_9999, :from_10000]
  @top_voivodeships 4
  @top_requirements 5
  @minimum_demand_sample 5

  def from_filter(%Filter{} = filter) do
    %SpaceRequest{
      voivodeship: filter.voivodeship,
      area_min_m2: Filter.minimum_area_m2(filter),
      move_in: Filter.move_in(filter),
      property_type: filter.property_type,
      min_clear_height_m: Filter.minimum_clear_height_m(filter),
      cold_storage: filter.cold_storage,
      heating: filter.heating
    }
  end

  def change_space_request(%SpaceRequest{} = space_request, attrs) do
    SpaceRequest.changeset(space_request, attrs)
  end

  def create_space_request(attrs, %{panel_url: panel_url}) do
    Repo.transact(fn ->
      with {:ok, space_request} <-
             %SpaceRequest{} |> SpaceRequest.changeset(attrs) |> Repo.insert(),
           {:ok, _jobs} <-
             Jobs.insert_each([
               DeliverSpaceRequestCopy.job(%{space_request_id: space_request.id}),
               MatchSpaceRequest.job(%{space_request_id: space_request.id, panel_url: panel_url})
             ]) do
        {:ok, space_request}
      end
    end)
  end

  def get_space_request(space_request_id), do: Repo.get(SpaceRequest, space_request_id)

  def deliver_copy(space_request_id) do
    case get_space_request(space_request_id) do
      %SpaceRequest{} = space_request -> Notifier.deliver_copy(space_request)
      nil -> {:error, :not_found}
    end
  end

  def periods, do: @periods

  def period_from_param(param) when is_binary(param),
    do: Enum.find(@periods, @default_period, &(Atom.to_string(&1) == param))

  def period_from_param(_param), do: @default_period

  def voivodeship_from_param(param) when is_binary(param),
    do: Enum.find(Voivodeships.slugs(), &(Atom.to_string(&1) == param))

  def voivodeship_from_param(_param), do: nil

  def demand_summary(%{voivodeship: voivodeship, period: period}, now \\ DateTime.utc_now())
      when period in @periods do
    requests =
      SpaceRequest
      |> from(as: :space_request)
      |> where(
        [space_request: space_request],
        space_request.inserted_at >= ^period_start(period, now) and
          space_request.inserted_at <= ^now
      )
      |> where_voivodeship(voivodeship)

    counts = requests |> demand_counts_query() |> Repo.one!()

    if counts.total < @minimum_demand_sample do
      %{total: counts.total, enough?: false, groups: []}
    else
      %{
        total: counts.total,
        enough?: true,
        groups: [
          %{key: :voivodeship, rows: voivodeship_rows(requests, counts.total)},
          %{key: :area, rows: fixed_rows(@area_bands, counts, counts.total)},
          %{key: :move_in, rows: move_in_rows(requests, counts.total)},
          %{key: :requirement, rows: requirement_rows(counts)}
        ]
      }
    end
  end

  defp period_start(:days_30, now), do: DateTime.add(now, -30, :day)
  defp period_start(:days_90, now), do: DateTime.add(now, -90, :day)
  defp period_start(:months_12, now), do: DateTime.shift(now, month: -12)

  defp where_voivodeship(query, nil), do: query

  defp where_voivodeship(query, voivodeship) do
    where(
      query,
      [space_request: space_request],
      space_request.voivodeship == ^voivodeship or is_nil(space_request.voivodeship)
    )
  end

  defp demand_counts_query(requests) do
    select(requests, [space_request: space_request], %{
      total: count(space_request.id),
      under_2000: filter(count(space_request.id), space_request.area_min_m2 < 2_000),
      from_2000_to_4999:
        filter(
          count(space_request.id),
          space_request.area_min_m2 >= 2_000 and space_request.area_min_m2 < 5_000
        ),
      from_5000_to_9999:
        filter(
          count(space_request.id),
          space_request.area_min_m2 >= 5_000 and space_request.area_min_m2 < 10_000
        ),
      from_10000: filter(count(space_request.id), space_request.area_min_m2 >= 10_000),
      cold_storage: filter(count(space_request.id), space_request.cold_storage),
      heating: filter(count(space_request.id), space_request.heating),
      food_grade: filter(count(space_request.id), space_request.food_grade),
      high_power: filter(count(space_request.id), space_request.high_power),
      loading_docks: filter(count(space_request.id), space_request.loading_docks),
      light_production:
        filter(
          count(space_request.id),
          space_request.property_type == ^SpaceRequest.demand_property_type()
        )
    })
  end

  defp voivodeship_rows(requests, total) do
    {nationwide, by_voivodeship} =
      requests
      |> group_counts(:voivodeship)
      |> Enum.split_with(&is_nil(&1.value))

    {top, rest} =
      by_voivodeship
      |> Enum.sort_by(&{-&1.count, voivodeship_position(&1.value)})
      |> Enum.split(@top_voivodeships)

    (Enum.map(top, &%{label_key: &1.value, count: &1.count}) ++
       Enum.map(nationwide, &%{label_key: :nationwide, count: &1.count}) ++
       rest_row(rest))
    |> Enum.map(&put_percent(&1, total))
  end

  defp voivodeship_position(voivodeship),
    do: Enum.find_index(Voivodeships.slugs(), &(&1 == voivodeship))

  defp rest_row([]), do: []
  defp rest_row(rest), do: [%{label_key: :other, count: Enum.sum_by(rest, & &1.count)}]

  defp move_in_rows(requests, total) do
    counts = Map.new(group_counts(requests, :move_in), &{&1.value, &1.count})
    fixed_rows(MoveIn.values(), counts, total)
  end

  defp requirement_rows(counts) do
    SpaceRequest.demand_requirements()
    |> Enum.map(&%{label_key: &1, count: Map.fetch!(counts, &1)})
    |> Enum.filter(&(&1.count > 0))
    |> Enum.sort_by(& &1.count, :desc)
    |> Enum.take(@top_requirements)
    |> Enum.map(&put_percent(&1, counts.total))
  end

  defp fixed_rows(keys, counts, total) do
    Enum.map(keys, &put_percent(%{label_key: &1, count: Map.get(counts, &1, 0)}, total))
  end

  defp group_counts(requests, field) do
    requests
    |> group_by([space_request: space_request], field(space_request, ^field))
    |> select([space_request: space_request], %{
      value: field(space_request, ^field),
      count: count(space_request.id)
    })
    |> Repo.all()
  end

  defp put_percent(%{count: count} = row, total),
    do: Map.put(row, :percent, div(count * 200 + total, total * 2))
end
