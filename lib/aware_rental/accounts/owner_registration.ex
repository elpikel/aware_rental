defmodule AwareRental.Accounts.OwnerRegistration do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Validations

  @fields [:company, :name, :email, :phone]
  @max_text_length 160

  @primary_key false
  embedded_schema do
    field :company, :string
    field :name, :string
    field :email, :string
    field :phone, :string
  end

  def changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, @fields, message: &Validations.invalid_value_message/2)
    |> Validations.trim_text(@fields)
    |> Validations.validate_required_fields(@fields)
    |> Validations.validate_text([:company, :name], max: @max_text_length)
    |> Validations.validate_email(:email)
    |> Validations.validate_phone(:phone)
  end

  def max_length(field) when field in [:company, :name], do: @max_text_length
  def max_length(:email), do: Validations.max_email_length()
  def max_length(:phone), do: Validations.max_phone_length()
end
