defmodule AwareRental.Properties.Filter do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Properties.Property
  alias AwareRental.Voivodeships

  @param_names_by_field %{
    voivodeship: "woj",
    area: "pow",
    availability: "termin",
    property_type: "typ",
    clear_height: "wys",
    cold_storage: "chlodnia",
    heating: "ogrzewanie",
    with_rent: "czynsz",
    sort: "sort"
  }

  @fields Map.keys(@param_names_by_field)
  @advanced_fields [:property_type, :clear_height, :cold_storage, :heating, :with_rent]

  @primary_key false
  embedded_schema do
    field :voivodeship, Ecto.Enum, values: Voivodeships.slugs()
    field :area, Ecto.Enum, values: [:small_units, :from_2000, :from_5000, :from_10000]
    field :availability, Ecto.Enum, values: [:now, :within_6_months, :within_12_months]
    field :property_type, Ecto.Enum, values: Ecto.Enum.values(Property, :property_type)
    field :clear_height, Ecto.Enum, values: [:from_8, :from_10, :from_12]
    field :cold_storage, :boolean, default: false
    field :heating, :boolean, default: false
    field :with_rent, :boolean, default: false
    field :sort, Ecto.Enum, values: [:match, :rent, :area, :date], default: :match
  end

  def new(params) when is_map(params) do
    @param_names_by_field
    |> Enum.filter(fn {_field, param_name} -> Map.has_key?(params, param_name) end)
    |> Map.new(fn {field, param_name} ->
      {Atom.to_string(field), Map.fetch!(params, param_name)}
    end)
    |> from_form()
  end

  def from_form(form_params) when is_map(form_params) do
    %__MODULE__{}
    |> changeset(form_params)
    |> apply_changes()
  end

  def changeset(%__MODULE__{} = filter, form_params) do
    cast(filter, form_params, @fields, empty_values: ["", nil])
  end

  def to_params(%__MODULE__{} = filter) do
    default = %__MODULE__{}

    @param_names_by_field
    |> Enum.reject(fn {field, _param_name} ->
      Map.fetch!(filter, field) == Map.fetch!(default, field)
    end)
    |> Map.new(fn {field, param_name} ->
      {param_name, filter |> Map.fetch!(field) |> to_string()}
    end)
  end

  def advanced?(%__MODULE__{} = filter) do
    default = %__MODULE__{}

    Enum.any?(@advanced_fields, &(Map.fetch!(filter, &1) != Map.fetch!(default, &1)))
  end

  def same_matches?(%__MODULE__{} = filter, %__MODULE__{} = other) do
    default_sort = %__MODULE__{}.sort
    %{filter | sort: default_sort} == %{other | sort: default_sort}
  end

  def only_voivodeship?(%__MODULE__{voivodeship: nil}), do: false
  def only_voivodeship?(%__MODULE__{} = filter), do: %{filter | voivodeship: nil} == %__MODULE__{}

  def minimum_area_m2(%__MODULE__{area: :from_2000}), do: 2_000
  def minimum_area_m2(%__MODULE__{area: :from_5000}), do: 5_000
  def minimum_area_m2(%__MODULE__{area: :from_10000}), do: 10_000
  def minimum_area_m2(%__MODULE__{area: area}) when area in [nil, :small_units], do: nil

  def minimum_clear_height_m(%__MODULE__{clear_height: :from_8}), do: 8
  def minimum_clear_height_m(%__MODULE__{clear_height: :from_10}), do: 10
  def minimum_clear_height_m(%__MODULE__{clear_height: :from_12}), do: 12
  def minimum_clear_height_m(%__MODULE__{clear_height: nil}), do: nil

  def move_in(%__MODULE__{availability: nil}), do: :now
  def move_in(%__MODULE__{availability: availability}), do: availability

  def months_ahead(%__MODULE__{availability: :within_6_months}), do: 6
  def months_ahead(%__MODULE__{availability: :within_12_months}), do: 12

  def months_ahead(%__MODULE__{availability: availability}) when availability in [nil, :now],
    do: nil
end
