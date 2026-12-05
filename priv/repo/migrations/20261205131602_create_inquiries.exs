defmodule AwareRental.Repo.Migrations.CreateInquiries do
  use Ecto.Migration

  def change do
    create table(:inquiries) do
      add :property_id, references(:properties, on_delete: :restrict), null: false
      add :kind, :string, null: false
      add :status, :string, null: false, default: "new"
      add :name, :string, null: false
      add :company, :string, null: false
      add :email, :string, null: false
      add :area_needed_m2, :integer, null: false
      add :move_in, :string, null: false
      add :advisor_email, :string

      timestamps(type: :utc_datetime)
    end

    create index(:inquiries, [:property_id])

    create constraint(:inquiries, :inquiries_area_needed_m2_positive, check: "area_needed_m2 > 0")
  end
end
