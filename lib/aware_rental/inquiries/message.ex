defmodule AwareRental.Inquiries.Message do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Accounts.User
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Validations

  @authors [:tenant, :owner]
  @max_body_length 5000

  schema "inquiry_messages" do
    belongs_to :inquiry, Inquiry
    belongs_to :user, User
    field :author, Ecto.Enum, values: @authors
    field :body, :string

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(%__MODULE__{} = message, attrs) do
    message
    |> cast(attrs, [:body], message: &Validations.invalid_value_message/2)
    |> Validations.trim_text([:body])
    |> validate_required([:body], message: "Napisz wiadomość")
    |> Validations.validate_multiline_text(:body, max: @max_body_length)
    |> foreign_key_constraint(:inquiry_id)
  end

  def max_body_length, do: @max_body_length
end
