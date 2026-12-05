defmodule AwareRental.Properties.Photo do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Properties.Property

  @image_types [
    %{signature: <<0xFF, 0xD8, 0xFF>>, content_type: "image/jpeg", extension: "jpg"},
    %{
      signature: <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A>>,
      content_type: "image/png",
      extension: "png"
    }
  ]
  @header_bytes 8
  @random_key_bytes 16

  schema "property_photos" do
    belongs_to :property, Property
    field :storage_key, :string
    field :content_type, :string
    field :position, :integer, default: 0

    timestamps(type: :utc_datetime)
  end

  def create_changeset(%{} = attrs) do
    %__MODULE__{}
    |> change(Map.take(attrs, [:property_id, :storage_key, :content_type, :position]))
    |> unique_constraint(:storage_key)
    |> foreign_key_constraint(:property_id)
  end

  def image_type(path) do
    with {:ok, header} <- read_header(path),
         %{} = image_type <- Enum.find(@image_types, &String.starts_with?(header, &1.signature)) do
      {:ok, Map.take(image_type, [:content_type, :extension])}
    else
      _not_an_image -> {:error, :not_an_image}
    end
  end

  def storage_key(property_id, extension) when is_integer(property_id) do
    random_name = @random_key_bytes |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    "properties/#{property_id}/#{random_name}.#{extension}"
  end

  defp read_header(path) do
    case File.open(path, [:read, :binary], &IO.binread(&1, @header_bytes)) do
      {:ok, header} when is_binary(header) -> {:ok, header}
      _unreadable -> :error
    end
  end
end
