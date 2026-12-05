defmodule AwareRental.ApiKeysTest do
  use AwareRental.DataCase, async: true

  alias AwareRental.Accounts.Scope
  alias AwareRental.ApiKeys
  alias AwareRental.ApiKeys.ApiKey
  alias AwareRental.PropertiesFixtures
  alias AwareRental.Repo

  test "creating a key returns a token of the exact format once and stores only its hash and prefix" do
    scope = owner_scope()

    assert {:ok, %{key: %ApiKey{} = key, token: token}} = ApiKeys.create_key(scope)

    assert token =~ ~r/\Aar_[A-Za-z0-9_-]{43}\z/
    assert key.token_prefix == String.slice(token, 0, 8)
    assert key.token_hash == :crypto.hash(:sha256, token)
    refute Map.has_key?(Map.from_struct(key), :token)

    stored = Repo.reload!(key)
    assert stored.token_hash == :crypto.hash(:sha256, token)
    refute stored.token_hash == token
    assert ApiKeys.active_key(scope).id == key.id
  end

  test "two keys never share a token" do
    {:ok, %{token: first}} = ApiKeys.create_key(owner_scope())
    {:ok, %{token: second}} = ApiKeys.create_key(owner_scope())

    refute first == second
  end

  test "creating a new key revokes the old one, so only the new token works" do
    scope = owner_scope()
    {:ok, %{key: old_key, token: old_token}} = ApiKeys.create_key(scope)
    {:ok, %{key: new_key, token: new_token}} = ApiKeys.create_key(scope)

    assert %ApiKey{revoked_at: %DateTime{}} = Repo.reload!(old_key)
    assert ApiKeys.active_key(scope).id == new_key.id
    assert ApiKeys.authenticate(old_token) == :error
    assert {:ok, %Scope{}} = ApiKeys.authenticate(new_token)
  end

  test "revoking a key stops its token and revoking again is fine" do
    scope = owner_scope()
    {:ok, %{token: token}} = ApiKeys.create_key(scope)

    assert ApiKeys.revoke_key(scope) == :ok
    assert ApiKeys.revoke_key(scope) == :ok
    assert ApiKeys.active_key(scope) == nil
    assert ApiKeys.authenticate(token) == :error
  end

  test "revoking leaves another Owner's key working" do
    scope = owner_scope()
    other_scope = owner_scope()
    {:ok, %{token: other_token}} = ApiKeys.create_key(other_scope)

    assert ApiKeys.revoke_key(scope) == :ok
    assert {:ok, %Scope{}} = ApiKeys.authenticate(other_token)
  end

  test "a valid token authenticates as an API scope for its Owner, with no user" do
    owner = PropertiesFixtures.owner_fixture()
    {:ok, %{token: token}} = ApiKeys.create_key(Scope.for_owner(owner))

    assert {:ok, %Scope{user: nil, owner: authenticated_owner}} = ApiKeys.authenticate(token)
    assert authenticated_owner.id == owner.id
  end

  test "an unknown, malformed or very long token does not authenticate" do
    {:ok, %{token: token}} = ApiKeys.create_key(owner_scope())
    unknown = "ar_" <> Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)

    for candidate <- [
          unknown,
          "",
          "ar_",
          String.replace_prefix(token, "ar_", "xx_"),
          token <> "A",
          String.slice(token, 0, 45),
          String.replace(token, ~r/.\z/, "!"),
          " " <> String.slice(token, 1..-1//1),
          String.duplicate("A", 1_000_000)
        ] do
      assert ApiKeys.authenticate(candidate) == :error
    end

    assert ApiKeys.authenticate(nil) == :error
  end

  test "one active key per Owner is enforced by the database" do
    owner = PropertiesFixtures.owner_fixture()
    {:ok, _created} = ApiKeys.create_key(Scope.for_owner(owner))

    assert {:error, %Ecto.Changeset{errors: [owner_id: {"has already been taken", _details}]}} =
             %{
               owner_id: owner.id,
               token_hash: :crypto.strong_rand_bytes(32),
               token_prefix: "ar_abcde"
             }
             |> ApiKey.create_changeset()
             |> Repo.insert()
  end

  test "authenticating sets the last use, at most once a minute" do
    scope = owner_scope()
    {:ok, %{key: key, token: token}} = ApiKeys.create_key(scope)
    assert key.last_used_at == nil

    {:ok, _scope} = ApiKeys.authenticate(token)
    first_use = Repo.reload!(key).last_used_at
    assert %DateTime{} = first_use

    a_while_ago = DateTime.add(first_use, -30, :second)
    key |> Ecto.Changeset.change(last_used_at: a_while_ago) |> Repo.update!()
    {:ok, _scope} = ApiKeys.authenticate(token)
    assert Repo.reload!(key).last_used_at == a_while_ago

    long_ago = DateTime.add(first_use, -61, :second)
    key |> Ecto.Changeset.change(last_used_at: long_ago) |> Repo.update!()
    {:ok, _scope} = ApiKeys.authenticate(token)
    assert DateTime.compare(Repo.reload!(key).last_used_at, long_ago) == :gt
  end

  defp owner_scope, do: Scope.for_owner(PropertiesFixtures.owner_fixture())
end
