defmodule AwareRental.Release do
  @moduledoc """
  Tasks for a release, which has no Mix:

      bin/aware_rental eval AwareRental.Release.migrate
      bin/aware_rental eval 'AwareRental.Release.rollback(AwareRental.Repo, 20261205120000)'
      bin/aware_rental eval 'AwareRental.Release.approve_owner("anna@firma.pl")'
      bin/aware_rental eval AwareRental.Release.seed_example_properties

  `bin/migrate`, `bin/approve_owner EMAIL` and `bin/seed_example_properties` wrap the first and
  the last two.
  """
  use AwareRentalWeb, :verified_routes

  alias AwareRental.Accounts
  alias AwareRental.Accounts.User
  alias AwareRental.ExampleProperties
  alias AwareRental.Validations

  @app :aware_rental

  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end
  end

  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
  end

  def approve_owner(email) when is_binary(email) do
    {:ok, _started} = Application.ensure_all_started(@app)

    case run_owner_approval(email) do
      {:ok, message} -> IO.puts(message)
      {:error, message} -> raise message
    end
  end

  @doc """
  Loads the example Owners, Properties and Units, with their availability and completion dates
  and their photos.

  Only those: no sign-in, Inquiry or Space Request is created and no email is sent. Running it
  again adds nothing.
  """
  def seed_example_properties do
    {:ok, _started} = Application.ensure_all_started(@app)

    created = ExampleProperties.load()
    :ok = ExampleProperties.set_dates()
    filled = ExampleProperties.fill_details()
    photos = ExampleProperties.attach_photos()

    IO.puts(
      "Dodano #{created} przykładowych nieruchomości i #{photos} zdjęć, uzupełniono dane #{filled}; " <>
        "pozostałe już istniały (example Properties added: #{created}, photos: #{photos}, " <>
        "details filled in: #{filled}; the rest already existed)."
    )
  end

  def run_owner_approval(email) when is_binary(email) do
    if Validations.valid_email?(email),
      do: approve_existing_owner(email),
      else: {:error, "Nieprawidłowy adres e-mail (invalid email)."}
  end

  defp approve_existing_owner(email) do
    case Accounts.get_user_by_email(email) do
      %User{} = user ->
        user
        |> Accounts.approve_user(&url(~p"/haslo/#{&1}"))
        |> approval_message(email)

      nil ->
        {:error, "Nie ma użytkownika z adresem #{email} (no user with this email)."}
    end
  end

  defp approval_message({:ok, :approved}, email),
    do: {:ok, "Zatwierdzono #{email}; wysłano link do ustawienia hasła (approved, link sent)."}

  defp approval_message({:ok, :link_resent}, email),
    do:
      {:ok,
       "#{email} był już zatwierdzony; wysłano nowy link do ustawienia hasła (already approved, new link sent)."}

  defp approval_message({:ok, :already_active}, email),
    do:
      {:ok,
       "#{email} jest już zatwierdzony i ma hasło; nic nie zmieniono (already active, nothing changed)."}

  defp approval_message({:error, :link_not_delivered}, email),
    do:
      {:error,
       "Zatwierdzono #{email}, ale e-mail z linkiem nie został wysłany; uruchom polecenie ponownie (approved, email not delivered; run again)."}

  defp repos, do: Application.fetch_env!(@app, :ecto_repos)

  defp load_app do
    Application.ensure_all_started(:ssl)
    Application.ensure_loaded(@app)
  end
end
