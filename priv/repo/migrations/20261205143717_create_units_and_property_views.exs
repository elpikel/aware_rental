defmodule AwareRental.Repo.Migrations.CreateUnitsAndPropertyViews do
  use Ecto.Migration

  def change do
    create table(:units) do
      add :property_id, references(:properties, on_delete: :delete_all), null: false
      add :label, :string, size: 40
      add :area_m2, :integer, null: false
      add :status, :string, null: false
      add :tenant_name, :string, size: 160
      add :lease_end, :date
      add :position, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create index(:units, [:property_id])

    create unique_index(:units, [:property_id, :label],
             where: "label IS NOT NULL",
             name: :units_property_id_label_index
           )

    create constraint(:units, :units_area_m2_positive, check: "area_m2 > 0")

    alter table(:properties) do
      add :views_count, :integer, null: false, default: 0
    end
  end
end
