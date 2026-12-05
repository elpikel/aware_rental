defmodule AwareRental.Workers.MatchSpaceRequest do
  @moduledoc false

  use Oban.Worker, queue: :matching, max_attempts: 5, unique: [period: 300]

  alias AwareRental.Inquiries
  alias AwareRental.JobResult
  alias AwareRental.SpaceRequests
  alias AwareRental.SpaceRequests.SpaceRequest

  def job(%{space_request_id: space_request_id, panel_url: panel_url}),
    do: new(%{space_request_id: space_request_id, panel_url: panel_url})

  @impl Oban.Worker
  def perform(%Oban.Job{
        args: %{"space_request_id" => space_request_id, "panel_url" => panel_url}
      })
      when is_integer(space_request_id) and is_binary(panel_url) do
    case SpaceRequests.get_space_request(space_request_id) do
      %SpaceRequest{} = space_request ->
        space_request
        |> Inquiries.create_for_space_request(%{panel_url: panel_url})
        |> JobResult.from("Space Request #{space_request_id} matching")

      nil ->
        {:cancel, :not_found}
    end
  end

  def perform(%Oban.Job{}), do: {:cancel, :invalid_args}
end
