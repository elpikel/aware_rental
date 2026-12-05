defmodule Mix.Tasks.AwareRental.ApproveOwner do
  @shortdoc "Approves an Owner user and emails them a set-password link"

  @moduledoc """
  Approves the Owner user with the given email and emails them a link to set a password.

      mix aware_rental.approve_owner anna@firma.pl

  An already approved user without a password gets a fresh link; one who has set a
  password is left as is. A release runs the same approval with `bin/approve_owner EMAIL`
  (`AwareRental.Release.approve_owner/1`).
  """
  use Mix.Task

  alias AwareRental.Release

  @requirements ["app.start"]

  @impl Mix.Task
  def run([email]) do
    case Release.run_owner_approval(email) do
      {:ok, message} -> Mix.shell().info(message)
      {:error, message} -> Mix.raise(message)
    end
  end

  def run(_arguments) do
    Mix.raise("Użycie (usage): mix aware_rental.approve_owner EMAIL")
  end
end
