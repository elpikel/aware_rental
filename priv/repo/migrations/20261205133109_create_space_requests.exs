defmodule AwareRental.Repo.Migrations.CreateSpaceRequests do
  use Ecto.Migration

  def change do
    create table(:space_requests) do
      add :voivodeship, :string
      add :area_min_m2, :integer, null: false
      add :area_max_m2, :integer
      add :office_area_m2, :integer
      add :move_in, :string, null: false
      add :lease_length, :string, null: false, default: "undecided"
      add :property_type, :string
      add :min_clear_height_m, :integer
      add :cold_storage, :boolean, null: false, default: false
      add :heating, :boolean, null: false, default: false
      add :food_grade, :boolean, null: false, default: false
      add :high_power, :boolean, null: false, default: false
      add :loading_docks, :boolean, null: false, default: false
      add :other_requirements, :text
      add :name, :string, null: false
      add :company, :string, null: false
      add :email, :string, null: false
      add :phone, :string, null: false
      add :advisor_email, :string
      add :show_company, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create index(:space_requests, [:voivodeship])

    create constraint(:space_requests, :space_requests_area_min_m2_positive,
             check: "area_min_m2 > 0"
           )

    create constraint(:space_requests, :space_requests_area_max_m2_not_below_min,
             check: "area_max_m2 >= area_min_m2"
           )

    create constraint(:space_requests, :space_requests_office_area_m2_not_negative,
             check: "office_area_m2 >= 0"
           )
  end
end
