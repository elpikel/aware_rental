defmodule AwareRental.ApiKeys.ApiKey do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Owners.Owner

  schema "api_keys" do
    belongs_to :owner, Owner
    field :token_hash, :binary, redact: true
    field :token_prefix, :string
    field :last_used_at, :utc_datetime
    field :revoked_at, :utc_datetime

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def create_changeset(%{owner_id: owner_id, token_hash: token_hash, token_prefix: token_prefix}) do
    %__MODULE__{owner_id: owner_id, token_hash: token_hash, token_prefix: token_prefix}
    |> change()
    |> validate_required([:owner_id, :token_hash, :token_prefix])
    |> unique_constraint(:owner_id, name: :api_keys_owner_id_active_index)
    |> unique_constraint(:token_hash)
    |> foreign_key_constraint(:owner_id)
  end
end
