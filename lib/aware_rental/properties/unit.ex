defmodule AwareRental.Properties.Unit do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Properties.Month
  alias AwareRental.Properties.Property
  alias AwareRental.Validations

  @statuses [:leased, :negotiating, :available, :in_preparation]
  @max_label_length 40
  @max_tenant_name_length 160

  schema "units" do
    belongs_to :property, Property
    field :label, :string
    field :area_m2, :integer
    field :status, Ecto.Enum, values: @statuses
    field :tenant_name, :string
    field :lease_end, Month
    field :position, :integer, default: 0

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @statuses

  def status_label(:leased), do: "Wynajęte"
  def status_label(:negotiating), do: "W negocjacjach"
  def status_label(:available), do: "Dostępne"
  def status_label(:in_preparation), do: "W przygotowaniu"

  def max_length(:label), do: @max_label_length
  def max_length(:tenant_name), do: @max_tenant_name_length

  def changeset(%__MODULE__{} = unit, attrs) do
    unit
    |> cast(attrs, [:label, :area_m2, :status, :tenant_name, :lease_end],
      message: &Validations.invalid_value_message/2
    )
    |> Validations.trim_text([:label, :tenant_name])
    |> Validations.validate_required_fields([:area_m2, :status])
    |> Validations.validate_text([:label], max: @max_label_length)
    |> Validations.validate_text([:tenant_name], max: @max_tenant_name_length)
    |> Validations.validate_area(:area_m2)
    |> check_constraint(:area_m2, name: :units_area_m2_positive)
    |> unique_constraint([:property_id, :label],
      name: :units_property_id_label_index,
      error_key: :label,
      message: "Ten moduł ma już takie oznaczenie w tej nieruchomości"
    )
    |> foreign_key_constraint(:property_id)
  end
end
