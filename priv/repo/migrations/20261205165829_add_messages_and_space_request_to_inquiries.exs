defmodule AwareRental.Repo.Migrations.AddMessagesAndSpaceRequestToInquiries do
  use Ecto.Migration

  def change do
    alter table(:inquiries) do
      add :space_request_id, references(:space_requests, on_delete: :nilify_all)
      add :show_company, :boolean, null: false, default: true
    end

    create unique_index(:inquiries, [:space_request_id, :property_id],
             where: "space_request_id IS NOT NULL",
             name: :inquiries_space_request_id_property_id_index
           )

    create table(:inquiry_messages) do
      add :inquiry_id, references(:inquiries, on_delete: :delete_all), null: false
      add :author, :string, null: false
      add :user_id, references(:users, on_delete: :nilify_all)
      add :body, :text, null: false

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:inquiry_messages, [:inquiry_id])
    create index(:inquiry_messages, [:user_id])
  end
end
