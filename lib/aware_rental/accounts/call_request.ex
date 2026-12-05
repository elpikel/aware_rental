defmodule AwareRental.Accounts.CallRequest do
  @moduledoc false
  use Ecto.Schema

  alias AwareRental.Accounts.OwnerRegistration

  schema "call_requests" do
    field :company, :string
    field :name, :string
    field :email, :string
    field :phone, :string

    timestamps(type: :utc_datetime)
  end

  def from_registration(%OwnerRegistration{} = registration) do
    %__MODULE__{
      company: registration.company,
      name: registration.name,
      email: registration.email,
      phone: registration.phone
    }
  end
end
