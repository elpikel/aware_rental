defmodule AwareRental.StorageTest do
  use ExUnit.Case, async: true

  alias AwareRental.Storage

  @tag :tmp_dir
  test "a stored file is copied under its key in the uploads directory, creating directories",
       %{tmp_dir: tmp_dir} do
    source = Path.join(tmp_dir, "source.jpg")
    File.write!(source, "zawartość")
    key = "test/#{System.unique_integer([:positive])}/abc_1-2.jpg"

    assert Storage.store(source, key) == :ok
    assert File.read!(uploaded_path(key)) == "zawartość"
    assert File.read!(source) == "zawartość"
  end

  @tag :tmp_dir
  test "a deleted file is gone, and deleting a missing file is fine", %{tmp_dir: tmp_dir} do
    source = Path.join(tmp_dir, "source.jpg")
    File.write!(source, "zawartość")
    key = "test/#{System.unique_integer([:positive])}/photo.jpg"
    :ok = Storage.store(source, key)

    assert Storage.delete(key) == :ok
    refute File.exists?(uploaded_path(key))
    assert Storage.delete(key) == :ok
  end

  test "a file's address is under /uploads/" do
    assert Storage.url("properties/7/abc.jpg") == "/uploads/properties/7/abc.jpg"
  end

  @tag :tmp_dir
  test "keys that could leave the uploads directory or carry other characters are refused",
       %{tmp_dir: tmp_dir} do
    source = Path.join(tmp_dir, "source.jpg")
    File.write!(source, "zawartość")

    for key <- [
          "../escaped.jpg",
          "properties/../../escaped.jpg",
          "properties/..",
          "./photo.jpg",
          "/etc/passwd",
          "properties//photo.jpg",
          "properties/photo.jpg/",
          "Properties/Photo.JPG",
          "properties/zdjęcie.jpg",
          "properties/photo .jpg",
          "properties\\photo.jpg",
          "properties/photo.jpg\n",
          "",
          nil
        ] do
      assert Storage.store(source, key) == {:error, :invalid_key}
      assert Storage.delete(key) == {:error, :invalid_key}
    end

    refute File.exists?(Path.join(Path.dirname(uploads_dir()), "escaped.jpg"))
  end

  defp uploaded_path(key), do: Path.join(uploads_dir(), key)

  defp uploads_dir, do: Application.fetch_env!(:aware_rental, :uploads_dir)
end
