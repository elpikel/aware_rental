defmodule AwareRental.Repo.Migrations.AddDetailsToProperties do
  use Ecto.Migration

  def change do
    alter table(:properties) do
      add :address, :string
      add :description, :text
      add :office_area_m2, :integer
      add :column_grid, :string
      add :floor_load_t_m2, :decimal, precision: 4, scale: 1
      add :fire_protection, :string
      add :loading, :string
      add :lighting, :string
      add :certificate, :string
      add :food_grade, :boolean, null: false, default: false
      add :service_charge_pln_m2, :decimal, precision: 6, scale: 2
      add :min_lease, :string
      add :availability_confirmed_on, :date
    end

    create constraint(:properties, :properties_office_area_m2_not_negative,
             check: "office_area_m2 >= 0"
           )

    create constraint(:properties, :properties_floor_load_t_m2_positive,
             check: "floor_load_t_m2 > 0"
           )

    create constraint(:properties, :properties_service_charge_pln_m2_not_negative,
             check: "service_charge_pln_m2 >= 0"
           )
  end
end
