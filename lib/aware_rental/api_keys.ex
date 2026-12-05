defmodule AwareRental.ApiKeys do
  @moduledoc false

  import Ecto.Query

  alias AwareRental.Accounts.Scope
  alias AwareRental.ApiKeys.ApiKey
  alias AwareRental.Owners.Owner
  alias AwareRental.Repo

  @token_prefix "ar_"
  @random_bytes 32
  @shown_prefix_length 8
  @token_format ~r/\Aar_[A-Za-z0-9_-]{43}\z/
  @token_length byte_size(@token_prefix) + 43
  @last_used_resolution_seconds 60

  def create_key(%Scope{owner: %Owner{id: owner_id}} = scope) do
    token =
      @token_prefix <> Base.url_encode64(:crypto.strong_rand_bytes(@random_bytes), padding: false)

    Repo.transact(fn ->
      :ok = revoke_key(scope)

      %{
        owner_id: owner_id,
        token_hash: hash(token),
        token_prefix: String.slice(token, 0, @shown_prefix_length)
      }
      |> ApiKey.create_changeset()
      |> Repo.insert()
      |> case do
        {:ok, key} -> {:ok, %{key: key, token: token}}
        {:error, changeset} -> {:error, changeset}
      end
    end)
  end

  def revoke_key(%Scope{owner: %Owner{id: owner_id}}) do
    owner_id
    |> active_keys_query()
    |> Repo.update_all(set: [revoked_at: now()])

    :ok
  end

  def active_key(%Scope{owner: %Owner{id: owner_id}}) do
    owner_id
    |> active_keys_query()
    |> Repo.one()
  end

  def authenticate(token) when is_binary(token) and byte_size(token) == @token_length do
    if Regex.match?(@token_format, token), do: authenticate_hash(hash(token)), else: :error
  end

  def authenticate(_token), do: :error

  defp authenticate_hash(token_hash) do
    ApiKey
    |> from(as: :api_key)
    |> where([api_key: api_key], api_key.token_hash == ^token_hash and is_nil(api_key.revoked_at))
    |> preload(:owner)
    |> Repo.one()
    |> case do
      %ApiKey{owner: %Owner{} = owner} = key ->
        touch(key)
        {:ok, Scope.for_owner(owner)}

      nil ->
        :error
    end
  end

  defp touch(%ApiKey{id: id}) do
    now = now()
    stale_before = DateTime.add(now, -@last_used_resolution_seconds, :second)

    ApiKey
    |> from(as: :api_key)
    |> where([api_key: api_key], api_key.id == ^id)
    |> where(
      [api_key: api_key],
      is_nil(api_key.last_used_at) or api_key.last_used_at <= ^stale_before
    )
    |> Repo.update_all(set: [last_used_at: now])
  end

  defp active_keys_query(owner_id) do
    ApiKey
    |> from(as: :api_key)
    |> where([api_key: api_key], api_key.owner_id == ^owner_id and is_nil(api_key.revoked_at))
  end

  defp hash(token), do: :crypto.hash(:sha256, token)

  defp now, do: DateTime.truncate(DateTime.utc_now(), :second)
end
