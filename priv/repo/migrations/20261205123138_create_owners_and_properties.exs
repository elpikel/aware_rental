defmodule AwareRental.Repo.Migrations.CreateOwnersAndProperties do
  use Ecto.Migration

  def change do
    create table(:owners) do
      add :name, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create table(:properties) do
      add :name, :string, null: false
      add :town, :string, null: false
      add :voivodeship, :string, null: false
      add :owner_id, references(:owners, on_delete: :restrict), null: false
      add :status, :string, null: false
      add :total_area_m2, :integer, null: false
      add :available_area_m2, :integer
      add :summary, :text
      add :latitude, :float, null: false
      add :longitude, :float, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:properties, [:voivodeship])
    create index(:properties, [:owner_id])

    create constraint(:properties, :properties_total_area_m2_positive, check: "total_area_m2 > 0")

    create constraint(:properties, :properties_available_area_m2_not_negative,
             check: "available_area_m2 >= 0"
           )

    create constraint(:properties, :properties_latitude_range,
             check: "latitude BETWEEN -90 AND 90"
           )

    create constraint(:properties, :properties_longitude_range,
             check: "longitude BETWEEN -180 AND 180"
           )
  end
end
