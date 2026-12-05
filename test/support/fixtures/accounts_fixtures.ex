defmodule AwareRental.AccountsFixtures do
  @moduledoc """
  Test helpers for creating Owner users and their set-password links.
  """

  import Ecto.Query

  alias AwareRental.Accounts
  alias AwareRental.Accounts.Scope
  alias AwareRental.Accounts.User
  alias AwareRental.Accounts.UserToken
  alias AwareRental.PropertiesFixtures
  alias AwareRental.Repo

  def unique_user_email, do: "wlasciciel#{System.unique_integer([:positive])}@firma.pl"

  def valid_user_password, do: "bezpieczne hasło 123"

  def user_fixture(attrs \\ %{}) do
    attrs
    |> Map.new()
    |> Map.put_new(:approved_at, DateTime.utc_now(:second))
    |> insert_user()
  end

  def unapproved_user_fixture(attrs \\ %{}) do
    attrs
    |> Map.new()
    |> Map.put(:approved_at, nil)
    |> insert_user()
  end

  def scope_fixture(attrs \\ %{}) do
    attrs
    |> user_fixture()
    |> Scope.for_user()
  end

  def set_password_token_fixture(%User{} = user) do
    {:ok, email} = Accounts.deliver_set_password_instructions(user, &"[TOKEN]#{&1}[TOKEN]")
    [_before, token | _after] = String.split(email.text_body, "[TOKEN]")
    token
  end

  def age_user_tokens(%User{} = user, hours) do
    inserted_at = DateTime.add(DateTime.utc_now(:second), -hours, :hour)

    user
    |> UserToken.by_user_query()
    |> Repo.update_all(set: [inserted_at: inserted_at])
  end

  def user_token_count(%User{} = user) do
    user
    |> UserToken.by_user_query()
    |> select([user_token: user_token], count(user_token.id))
    |> Repo.one()
  end

  defp insert_user(attrs) do
    {owner, attrs} = Map.pop_lazy(attrs, :owner, fn -> PropertiesFixtures.owner_fixture() end)
    {password, attrs} = Map.pop(attrs, :password, valid_user_password())

    user_fields =
      Map.merge(
        %{
          email: unique_user_email(),
          name: "Anna Nowak",
          phone: "+48 600 100 200"
        },
        attrs
      )

    User
    |> struct(Map.put(user_fields, :owner_id, owner.id))
    |> with_password(password)
    |> Repo.insert!()
    |> Repo.preload(:owner)
  end

  defp with_password(%User{} = user, nil), do: user

  defp with_password(%User{} = user, password) do
    User.password_changeset(user, %{password: password, password_confirmation: password})
  end
end
