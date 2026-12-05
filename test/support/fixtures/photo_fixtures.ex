defmodule AwareRental.PhotoFixtures do
  @moduledoc """
  Writes small files for photo upload tests. Only the file header is checked when a
  photo is added, so a JPEG or PNG here is its signature followed by padding, not a
  decodable image.
  """

  @jpeg_signature <<0xFF, 0xD8, 0xFF, 0xE0>>
  @png_signature <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A>>
  @padding String.duplicate(<<0>>, 64)

  def jpeg_file_fixture(dir, name \\ "photo.jpg"),
    do: write_file(dir, name, @jpeg_signature <> @padding)

  def png_file_fixture(dir, name \\ "photo.png"),
    do: write_file(dir, name, @png_signature <> @padding)

  def text_file_fixture(dir, name \\ "photo.jpg"),
    do: write_file(dir, name, "To nie jest zdjęcie.\n")

  def jpeg_file_of_size_fixture(dir, size) do
    write_file(dir, "large.jpg", @jpeg_signature <> :binary.copy(<<0>>, size - 4))
  end

  defp write_file(dir, name, content) do
    path = Path.join(dir, name)
    File.write!(path, content)
    path
  end
end
