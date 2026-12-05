defmodule AwareRental.Sheet do
  @moduledoc false

  alias AwareRental.Measures

  @max_data_rows 5_000
  @max_columns 40
  @max_cell_length 2_000
  @max_bytes_per_character 4
  @max_total_characters 5_000_000
  @row_forms %{one: "wiersz", few: "wiersze", many: "wierszy"}
  @column_forms %{one: "kolumna", few: "kolumny", many: "kolumn"}
  @character_forms %{one: "znak", few: "znaki", many: "znaków"}

  def check([]), do: {:error, "Plik jest pusty."}

  def check(rows) when is_list(rows) do
    size = %{
      data_rows: length(rows) - 1,
      columns: rows |> Enum.map(&length/1) |> Enum.max()
    }

    with :ok <- check_size(size),
         :ok <- check_cells(rows),
         :ok <- check_total_characters(rows) do
      {:ok, rows}
    end
  end

  def check_size(%{data_rows: data_rows}) when data_rows > @max_data_rows,
    do: {:error, "Plik ma więcej niż #{Measures.counted(@max_data_rows, @row_forms)} danych."}

  def check_size(%{columns: columns}) when columns > @max_columns,
    do: {:error, "Plik ma więcej niż #{Measures.counted(@max_columns, @column_forms)}."}

  def check_size(%{data_rows: _data_rows, columns: _columns}), do: :ok

  def check_cell(cell) when byte_size(cell) <= @max_cell_length, do: :ok

  def check_cell(cell) do
    if byte_size(cell) > max_cell_bytes() or String.length(cell) > @max_cell_length,
      do:
        {:error,
         "Komórka w pliku ma więcej niż #{Measures.counted(@max_cell_length, @character_forms)}."},
      else: :ok
  end

  def max_cell_bytes, do: @max_cell_length * @max_bytes_per_character

  defp check_cells(rows) do
    Enum.find_value(rows, :ok, fn cells ->
      Enum.find_value(cells, fn cell ->
        case check_cell(cell) do
          :ok -> nil
          {:error, message} -> {:error, message}
        end
      end)
    end)
  end

  defp check_total_characters(rows) do
    rows
    |> Stream.concat()
    |> Enum.reduce_while(0, fn cell, total ->
      total = total + String.length(cell)
      if total > @max_total_characters, do: {:halt, :too_much}, else: {:cont, total}
    end)
    |> case do
      :too_much ->
        {:error,
         "Plik ma więcej niż #{Measures.counted(@max_total_characters, @character_forms)} tekstu."}

      _total ->
        :ok
    end
  end
end
