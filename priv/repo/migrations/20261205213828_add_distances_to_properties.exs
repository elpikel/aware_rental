defmodule AwareRental.Repo.Migrations.AddDistancesToProperties do
  use Ecto.Migration

  def change do
    alter table(:properties) do
      add :distances, :map, null: false, default: fragment("'[]'::jsonb")
    end
  end
end
