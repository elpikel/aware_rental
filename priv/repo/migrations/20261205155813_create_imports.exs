defmodule AwareRental.Repo.Migrations.CreateImports do
  use Ecto.Migration

  def change do
    create table(:imports) do
      add :owner_id, references(:owners, on_delete: :delete_all), null: false
      add :source, :string, null: false
      add :filename, :string, size: 160
      add :added_count, :integer, null: false, default: 0
      add :changed_count, :integer, null: false, default: 0
      add :error_count, :integer, null: false, default: 0

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:imports, [:owner_id, :inserted_at])
  end
end
