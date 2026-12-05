defmodule AwareRental.CSV do
  @moduledoc false

  alias AwareRental.Sheet

  @byte_order_mark "﻿"
  @line_end "\r\n"
  @formula_starts ["=", "+", "-", "@", "\t", "\r"]
  @characters_needing_quotes ["\"", ",", "\n", "\r"]
  @line_breaks ["\r\n", "\n", "\r"]
  @separator_sniff_bytes 64 * 1024

  def encode(rows) when is_list(rows) do
    [@byte_order_mark | encode_rows(rows)]
  end

  def encode_rows(rows) when is_list(rows), do: Enum.map(rows, &encode_row/1)

  def decode(binary) when is_binary(binary) do
    text = String.replace_prefix(binary, @byte_order_mark, "")

    cond do
      not String.valid?(text) ->
        {:error, "Plik nie jest w kodowaniu UTF-8."}

      String.trim(text) == "" ->
        {:error, "Plik jest pusty."}

      true ->
        with {:ok, rows} <-
               next_field(text, %{
                 separator: separator(text),
                 row: [],
                 columns: 0,
                 rows: [],
                 row_count: 0
               }) do
          Sheet.check(rows)
        end
    end
  end

  defp encode_row(cells) when is_list(cells) do
    [Enum.map_intersperse(cells, ",", &encode_cell/1), @line_end]
  end

  defp encode_cell(cell) do
    cell
    |> cell_text()
    |> defuse_formula()
    |> quote_when_needed()
  end

  defp cell_text(nil), do: ""
  defp cell_text(cell) when is_binary(cell), do: cell
  defp cell_text(cell), do: to_string(cell)

  defp defuse_formula(text) do
    if String.starts_with?(text, @formula_starts), do: "'" <> text, else: text
  end

  defp quote_when_needed(text) do
    if String.contains?(text, @characters_needing_quotes),
      do: [?", String.replace(text, "\"", "\"\""), ?"],
      else: text
  end

  defp separator(text) do
    [header_line | _rest] =
      text
      |> binary_part(0, min(byte_size(text), @separator_sniff_bytes))
      |> String.split(@line_breaks, parts: 2)

    semicolons = header_line |> :binary.matches(";") |> length()
    commas = header_line |> :binary.matches(",") |> length()

    if semicolons > commas, do: ";", else: ","
  end

  defp next_field(<<?", rest::binary>>, state), do: quoted_field(rest, "", state)
  defp next_field(text, state), do: unquoted_field(text, "", state)

  defp unquoted_field(text, prefix, state) do
    case :binary.match(text, [state.separator | @line_breaks]) do
      :nomatch ->
        with {:ok, state} <- add_field(state, prefix <> text), do: finish(state)

      {position, length} ->
        <<field::binary-size(^position), delimiter::binary-size(^length), rest::binary>> = text

        with {:ok, state} <- add_field(state, prefix <> field),
             do: after_field(rest, delimiter, state)
    end
  end

  defp quoted_field(text, collected, state) do
    case :binary.match(text, "\"") do
      :nomatch ->
        {:error, "Plik CSV ma niezamknięty cudzysłów."}

      {position, 1} ->
        <<chunk::binary-size(^position), ?", rest::binary>> = text
        collected = collected <> chunk

        cond do
          byte_size(collected) > Sheet.max_cell_bytes() ->
            Sheet.check_cell(collected)

          match?(<<?", _rest::binary>>, rest) ->
            quoted_field(tail(rest), collected <> "\"", state)

          true ->
            unquoted_field(rest, collected, state)
        end
    end
  end

  defp tail(<<_first, rest::binary>>), do: rest

  defp after_field(rest, separator, %{separator: separator} = state), do: next_field(rest, state)
  defp after_field("", _line_break, state), do: finish(state)

  defp after_field(rest, _line_break, state) do
    with {:ok, state} <- end_row(state), do: next_field(rest, state)
  end

  defp add_field(state, field) do
    with :ok <- Sheet.check_cell(field),
         :ok <- Sheet.check_size(%{data_rows: 0, columns: state.columns + 1}) do
      {:ok, %{state | row: [field | state.row], columns: state.columns + 1}}
    end
  end

  defp end_row(state) do
    with :ok <- Sheet.check_size(%{data_rows: state.row_count, columns: 0}) do
      {:ok,
       %{
         state
         | row: [],
           columns: 0,
           rows: [Enum.reverse(state.row) | state.rows],
           row_count: state.row_count + 1
       }}
    end
  end

  defp finish(state) do
    with {:ok, %{rows: rows}} <- end_row(state), do: {:ok, Enum.reverse(rows)}
  end
end
