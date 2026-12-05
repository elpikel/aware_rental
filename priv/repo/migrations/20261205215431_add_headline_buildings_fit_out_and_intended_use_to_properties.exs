defmodule AwareRental.Repo.Migrations.AddHeadlineBuildingsFitOutAndIntendedUseToProperties do
  use Ecto.Migration

  def change do
    alter table(:properties) do
      add :headline, :string
      add :buildings, :map, null: false, default: fragment("'[]'::jsonb")
      add :office_fit_out, :string
      add :intended_use, :string
    end
  end
end
