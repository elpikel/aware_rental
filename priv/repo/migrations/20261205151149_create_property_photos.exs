defmodule AwareRental.Repo.Migrations.CreatePropertyPhotos do
  use Ecto.Migration

  def change do
    create table(:property_photos) do
      add :property_id, references(:properties, on_delete: :delete_all), null: false
      add :storage_key, :string, null: false
      add :content_type, :string, null: false
      add :position, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create index(:property_photos, [:property_id])
    create unique_index(:property_photos, [:storage_key])
  end
end
