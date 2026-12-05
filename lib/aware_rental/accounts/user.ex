defmodule AwareRental.Accounts.User do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Accounts.OwnerRegistration
  alias AwareRental.Owners.Owner
  alias AwareRental.Validations

  @min_password_length 12
  @max_password_length 72

  schema "users" do
    field :email, :string
    field :name, :string
    field :phone, :string
    field :password, :string, virtual: true, redact: true
    field :hashed_password, :string, redact: true
    field :approved_at, :utc_datetime

    belongs_to :owner, Owner

    timestamps(type: :utc_datetime)
  end

  def registration_changeset(%OwnerRegistration{} = registration, %Owner{id: owner_id}) do
    %__MODULE__{
      owner_id: owner_id,
      email: registration.email,
      name: registration.name,
      phone: registration.phone
    }
    |> change()
    |> unique_constraint(:email)
  end

  def approval_changeset(%__MODULE__{} = user) do
    change(user, approved_at: DateTime.utc_now(:second))
  end

  def password_changeset(%__MODULE__{} = user, attrs, options \\ []) do
    user
    |> cast(attrs, [:password], message: &Validations.invalid_value_message/2)
    |> validate_required([:password], message: "Uzupełnij to pole")
    |> validate_length(:password,
      min: @min_password_length,
      message: "Hasło musi mieć co najmniej %{count} znaków"
    )
    |> validate_length(:password,
      max: @max_password_length,
      count: :bytes,
      message: "Hasło jest zbyt długie"
    )
    |> validate_confirmation(:password, required: true, message: "Hasła się nie zgadzają")
    |> maybe_hash_password(Keyword.get(options, :hash_password, true))
  end

  def valid_password?(%__MODULE__{hashed_password: hashed_password}, password)
      when is_binary(hashed_password) and is_binary(password) and byte_size(password) > 0 do
    Bcrypt.verify_pass(password, hashed_password)
  end

  def valid_password?(_user, _password) do
    Bcrypt.no_user_verify()
    false
  end

  defp maybe_hash_password(%Ecto.Changeset{valid?: true} = changeset, true) do
    password = get_change(changeset, :password)

    changeset
    |> put_change(:hashed_password, Bcrypt.hash_pwd_salt(password))
    |> delete_change(:password)
  end

  defp maybe_hash_password(changeset, _hash_password), do: changeset
end
