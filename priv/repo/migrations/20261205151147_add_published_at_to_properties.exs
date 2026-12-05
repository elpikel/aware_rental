defmodule AwareRental.Repo.Migrations.AddPublishedAtToProperties do
  use Ecto.Migration

  @draft_optional_columns [:town, :voivodeship, :status, :total_area_m2, :latitude, :longitude]

  def up do
    alter table(:properties) do
      add :published_at, :utc_datetime
    end

    execute "UPDATE properties SET published_at = inserted_at"

    create index(:properties, [:published_at])

    alter table(:properties) do
      for column <- @draft_optional_columns do
        modify column, column_type(column), null: true
      end
    end

    create constraint(:properties, :properties_published_complete,
             check:
               "published_at IS NULL OR (town IS NOT NULL AND voivodeship IS NOT NULL " <>
                 "AND status IS NOT NULL AND total_area_m2 IS NOT NULL " <>
                 "AND latitude IS NOT NULL AND longitude IS NOT NULL)"
           )
  end

  def down do
    drop constraint(:properties, :properties_published_complete)

    execute "DELETE FROM properties WHERE published_at IS NULL AND (" <>
              Enum.map_join(@draft_optional_columns, " OR ", &"#{&1} IS NULL") <> ")"

    alter table(:properties) do
      for column <- @draft_optional_columns do
        modify column, column_type(column), null: false
      end
    end

    drop index(:properties, [:published_at])

    alter table(:properties) do
      remove :published_at
    end
  end

  defp column_type(column) when column in [:town, :voivodeship, :status], do: :string
  defp column_type(:total_area_m2), do: :integer
  defp column_type(column) when column in [:latitude, :longitude], do: :float
end
