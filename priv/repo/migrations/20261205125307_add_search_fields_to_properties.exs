defmodule AwareRental.Repo.Migrations.AddSearchFieldsToProperties do
  use Ecto.Migration

  def change do
    alter table(:properties) do
      add :smallest_unit_m2, :integer
      add :completion_date, :date
      add :property_type, :string
      add :clear_height_m, :decimal, precision: 4, scale: 1
      add :cold_storage, :boolean, null: false, default: false
      add :heating, :boolean, null: false, default: false
      add :base_rent_eur_m2, :decimal, precision: 6, scale: 2
    end

    create constraint(:properties, :properties_smallest_unit_m2_positive,
             check: "smallest_unit_m2 > 0"
           )

    create constraint(:properties, :properties_clear_height_m_positive,
             check: "clear_height_m > 0"
           )

    create constraint(:properties, :properties_base_rent_eur_m2_not_negative,
             check: "base_rent_eur_m2 >= 0"
           )
  end
end
