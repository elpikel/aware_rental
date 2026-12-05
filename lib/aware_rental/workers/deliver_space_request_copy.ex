defmodule AwareRental.Workers.DeliverSpaceRequestCopy do
  @moduledoc false

  use Oban.Worker, queue: :mailers, max_attempts: 5, unique: [period: 300]

  alias AwareRental.JobResult
  alias AwareRental.SpaceRequests

  def job(%{space_request_id: space_request_id}),
    do: new(%{space_request_id: space_request_id})

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"space_request_id" => space_request_id}})
      when is_integer(space_request_id) do
    space_request_id
    |> SpaceRequests.deliver_copy()
    |> JobResult.from("Space Request #{space_request_id} copy email delivery")
  end

  def perform(%Oban.Job{}), do: {:cancel, :invalid_args}
end
