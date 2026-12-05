defmodule AwareRental.Properties.Distance do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Validations

  @max_text_lengths %{place: 80, distance: 20}
  @fields Map.keys(@max_text_lengths)

  @primary_key false
  embedded_schema do
    field :place, :string
    field :distance, :string
  end

  def changeset(%__MODULE__{} = distance, attrs) do
    distance
    |> cast(attrs, @fields, message: &Validations.invalid_value_message/2)
    |> Validations.trim_text(@fields)
    |> validate_texts()
    |> validate_both_when_either()
  end

  def max_length(field), do: Map.fetch!(@max_text_lengths, field)

  def blank?(%Ecto.Changeset{} = changeset),
    do: Enum.all?(@fields, &is_nil(get_field(changeset, &1)))

  defp validate_texts(changeset) do
    Enum.reduce(@max_text_lengths, changeset, fn {field, max_length}, changeset ->
      Validations.validate_text(changeset, [field], max: max_length)
    end)
  end

  defp validate_both_when_either(changeset) do
    if blank?(changeset),
      do: changeset,
      else: Validations.validate_required_fields(changeset, @fields)
  end
end
