defmodule AwareRental.Properties.Building do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Validations

  @max_name_length 40
  @fields [:name, :area_m2]

  @primary_key false
  embedded_schema do
    field :name, :string
    field :area_m2, :integer
  end

  def changeset(%__MODULE__{} = building, attrs) do
    building
    |> cast(attrs, @fields, message: &Validations.invalid_value_message/2)
    |> Validations.trim_text([:name])
    |> Validations.validate_text([:name], max: @max_name_length)
    |> Validations.validate_area(:area_m2)
    |> validate_both_when_either()
  end

  def max_name_length, do: @max_name_length

  def blank?(%Ecto.Changeset{} = changeset),
    do: Enum.all?(@fields, &is_nil(get_field(changeset, &1))) and changeset.errors == []

  defp validate_both_when_either(changeset) do
    if blank?(changeset),
      do: changeset,
      else: Validations.validate_required_fields(changeset, @fields)
  end
end
