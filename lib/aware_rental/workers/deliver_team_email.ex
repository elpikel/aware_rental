defmodule AwareRental.Workers.DeliverTeamEmail do
  @moduledoc false

  use Oban.Worker, queue: :mailers, max_attempts: 5, unique: [period: 300]

  alias AwareRental.Accounts
  alias AwareRental.JobResult

  def job(%{email: :owner_registration, user_id: user_id}),
    do: new(%{email: "owner_registration", user_id: user_id})

  def job(%{email: :call_request, call_request_id: call_request_id}),
    do: new(%{email: "call_request", call_request_id: call_request_id})

  @impl Oban.Worker
  def perform(%Oban.Job{args: args}) do
    case delivery(args) do
      %{} = delivery ->
        delivery
        |> Accounts.deliver_team_email()
        |> JobResult.from(description(delivery))

      nil ->
        {:cancel, :invalid_args}
    end
  end

  defp delivery(%{"email" => "owner_registration", "user_id" => user_id})
       when is_integer(user_id),
       do: %{email: :owner_registration, user_id: user_id}

  defp delivery(%{"email" => "call_request", "call_request_id" => call_request_id})
       when is_integer(call_request_id),
       do: %{email: :call_request, call_request_id: call_request_id}

  defp delivery(_args), do: nil

  defp description(%{email: :owner_registration, user_id: user_id}),
    do: "User #{user_id} registration team email delivery"

  defp description(%{email: :call_request, call_request_id: call_request_id}),
    do: "Call request #{call_request_id} team email delivery"
end
