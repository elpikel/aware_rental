defmodule AwareRental.Repo.Migrations.CreateApiKeys do
  use Ecto.Migration

  def change do
    create table(:api_keys) do
      add :owner_id, references(:owners, on_delete: :delete_all), null: false
      add :token_hash, :binary, null: false
      add :token_prefix, :string, null: false
      add :last_used_at, :utc_datetime
      add :revoked_at, :utc_datetime

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:api_keys, [:owner_id])
    create unique_index(:api_keys, [:token_hash])

    create unique_index(:api_keys, [:owner_id],
             where: "revoked_at IS NULL",
             name: :api_keys_owner_id_active_index
           )
  end
end
