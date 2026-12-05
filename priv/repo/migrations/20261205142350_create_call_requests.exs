defmodule AwareRental.Repo.Migrations.CreateCallRequests do
  use Ecto.Migration

  def change do
    create table(:call_requests) do
      add :company, :string, null: false
      add :name, :string, null: false
      add :email, :string, null: false
      add :phone, :string, null: false

      timestamps(type: :utc_datetime)
    end
  end
end
