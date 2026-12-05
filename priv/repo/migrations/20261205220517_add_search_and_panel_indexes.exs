defmodule AwareRental.Repo.Migrations.AddSearchAndPanelIndexes do
  use Ecto.Migration

  @published "published_at IS NOT NULL"

  def change do
    create index(:properties, [:longitude, :latitude],
             where: @published,
             name: :properties_published_longitude_latitude_index
           )

    create index(:properties, [:status, :completion_date],
             where: @published,
             name: :properties_published_status_completion_date_index
           )

    create index(:properties, ["base_rent_eur_m2 ASC NULLS LAST", :name, :id],
             where: @published,
             name: :properties_published_rent_order_index
           )

    create index(:properties, ["coalesce(available_area_m2, total_area_m2) DESC", :name, :id],
             where: @published,
             name: :properties_published_area_order_index
           )

    drop index(:properties, [:owner_id])
    create index(:properties, [:owner_id, :name, :id])

    drop index(:inquiries, [:property_id])
    create index(:inquiries, [:property_id, :inserted_at, :id])

    create index(:space_requests, [:inserted_at])
  end
end
