defmodule AwareRental.JobResult do
  @moduledoc false

  require Logger

  alias AwareRental.Mailer

  def from({:ok, _result}, _description), do: :ok
  def from({:error, :not_found}, _description), do: {:cancel, :not_found}

  def from({:error, reason}, description) do
    failure = failure_type(reason)
    Logger.error("#{description} failed: #{failure}")
    {:error, failure}
  end

  defp failure_type(%Ecto.Changeset{errors: errors}),
    do: "invalid #{errors |> Keyword.keys() |> Enum.map_join(", ", &Atom.to_string/1)}"

  defp failure_type(reason), do: Mailer.failure_type(reason)
end
