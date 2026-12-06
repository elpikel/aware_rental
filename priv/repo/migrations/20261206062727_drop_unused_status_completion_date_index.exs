defmodule AwareRental.Repo.Migrations.DropUnusedStatusCompletionDateIndex do
  use Ecto.Migration

  @index_name :properties_published_status_completion_date_index

  def up do
    drop_if_exists index(:properties, [:status, :completion_date], name: @index_name)
  end

  def down do
    create_if_not_exists index(:properties, [:status, :completion_date],
                           where: "published_at IS NOT NULL",
                           name: @index_name
                         )
  end
end
