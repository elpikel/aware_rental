defmodule AwareRental.Storage do
  @moduledoc false

  @key_format ~r/\A[a-z0-9_.\-]+(?:\/[a-z0-9_.\-]+)*\z/
  @url_prefix "/uploads/"

  def store(source_path, key) do
    with {:ok, destination} <- destination(key),
         :ok <- File.mkdir_p(Path.dirname(destination)) do
      File.cp(source_path, destination)
    end
  end

  def delete(key) do
    with {:ok, destination} <- destination(key) do
      case File.rm(destination) do
        {:error, :enoent} -> :ok
        result -> result
      end
    end
  end

  def exists?(key) do
    case destination(key) do
      {:ok, destination} -> File.regular?(destination)
      {:error, :invalid_key} -> false
    end
  end

  def url(key), do: @url_prefix <> key

  defp destination(key) when is_binary(key) do
    if valid_key?(key),
      do: {:ok, Path.join(uploads_dir(), key)},
      else: {:error, :invalid_key}
  end

  defp destination(_key), do: {:error, :invalid_key}

  defp valid_key?(key) do
    Regex.match?(@key_format, key) and
      key |> String.split("/") |> Enum.all?(&(&1 not in [".", ".."]))
  end

  defp uploads_dir, do: Application.fetch_env!(:aware_rental, :uploads_dir)
end
