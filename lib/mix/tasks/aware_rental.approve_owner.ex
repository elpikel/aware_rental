defmodule Mix.Tasks.AwareRental.ApproveOwner do
  @shortdoc "Approves an Owner user and emails them a set-password link"

  @moduledoc """
  Approves the Owner user with the given email and emails them a link to set a password.

      mix aware_rental.approve_owner anna@firma.pl

  An already approved user without a password gets a fresh link; one who has set a
  password is left as is.
  """
  use Mix.Task
  use AwareRentalWeb, :verified_routes

  alias AwareRental.Accounts
  alias AwareRental.Accounts.User

  @requirements ["app.start"]

  @impl Mix.Task
  def run([email]) do
    case Accounts.get_user_by_email(email) do
      %User{} = user ->
        user
        |> Accounts.approve_user(&url(~p"/haslo/#{&1}"))
        |> report(email)

      nil ->
        Mix.raise("Nie ma użytkownika z adresem #{email} (no user with this email).")
    end
  end

  def run(_arguments) do
    Mix.raise("Użycie (usage): mix aware_rental.approve_owner EMAIL")
  end

  defp report({:ok, :approved}, email) do
    Mix.shell().info(
      "Zatwierdzono #{email}; wysłano link do ustawienia hasła (approved, link sent)."
    )
  end

  defp report({:ok, :link_resent}, email) do
    Mix.shell().info(
      "#{email} był już zatwierdzony; wysłano nowy link do ustawienia hasła (already approved, new link sent)."
    )
  end

  defp report({:ok, :already_active}, email) do
    Mix.shell().info(
      "#{email} jest już zatwierdzony i ma hasło; nic nie zmieniono (already active, nothing changed)."
    )
  end

  defp report({:error, :link_not_delivered}, email) do
    Mix.raise(
      "Zatwierdzono #{email}, ale e-mail z linkiem nie został wysłany; uruchom polecenie ponownie (approved, email not delivered; run again)."
    )
  end
end
