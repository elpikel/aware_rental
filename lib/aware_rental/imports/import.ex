defmodule AwareRental.Imports.Import do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Owners.Owner
  alias AwareRental.Validations

  @sources [:file, :api]
  @max_filename_length 160

  schema "imports" do
    belongs_to :owner, Owner
    field :source, Ecto.Enum, values: @sources
    field :filename, :string
    field :added_count, :integer, default: 0
    field :changed_count, :integer, default: 0
    field :error_count, :integer, default: 0

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def create_changeset(%{owner_id: owner_id, source: source} = attrs) do
    %__MODULE__{owner_id: owner_id, source: source}
    |> change(Map.take(attrs, [:added_count, :changed_count, :error_count]))
    |> put_change(:filename, safe_filename(Map.get(attrs, :filename)))
    |> validate_required([:owner_id, :source])
    |> validate_inclusion(:source, @sources)
    |> foreign_key_constraint(:owner_id)
  end

  defp safe_filename(filename) when is_binary(filename) do
    filename
    |> String.replace_invalid()
    |> String.split(["/", "\\"])
    |> List.last()
    |> Validations.strip_control_characters()
    |> String.trim()
    |> :unicode.characters_to_nfc_binary()
    |> String.to_charlist()
    |> Enum.take(@max_filename_length)
    |> List.to_string()
    |> blank_to_nil()
  end

  defp safe_filename(_filename), do: nil

  defp blank_to_nil(""), do: nil
  defp blank_to_nil(filename), do: filename
end
