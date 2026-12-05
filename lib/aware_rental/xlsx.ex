defmodule AwareRental.Xlsx do
  @moduledoc false

  alias AwareRental.Sheet

  @max_entry_bytes 8 * 1024 * 1024
  @max_total_bytes 16 * 1024 * 1024
  @max_shared_strings 200_000
  @max_depth 32
  @workbook "xl/workbook.xml"
  @workbook_relationships "xl/_rels/workbook.xml.rels"
  @shared_strings "xl/sharedStrings.xml"
  @styles "xl/styles.xml"
  @built_in_date_formats Enum.concat([14..17, [22], 27..36, 50..58])
  @format_literals ~r/"[^"]*"|\[[^\]]*\]|\\.|_.|\*./
  @max_format_code_bytes 255
  @date_format_letters ~r/[dy]/i
  @excel_epoch ~D[1899-12-30]
  @last_excel_serial 2_958_465
  @local_header_bytes 30
  @stored 0
  @deflated 8
  @encrypted_flag 1
  @forbidden_markup ~r/<!(DOCTYPE|ENTITY)/i
  @ascii_check_bytes 64
  @parser_guards [:disallow_entities, :skip_external_dtd, {:external_entities, :none}]
  @cell_reference ~r/\A([A-Za-z]{1,3})([1-9][0-9]{0,6})\z/
  @whole_number_with_zero_fraction ~r/\A(-?[0-9]+)\.0+\z/
  @not_xlsx "Plik nie jest prawidłowym plikiem .xlsx."
  @too_large "Plik .xlsx jest za duży po rozpakowaniu."
  @missing_sheet "W pliku brakuje arkusza."
  @forbidden "Plik zawiera niedozwolone elementy XML."
  @too_complex "Plik .xlsx jest zbyt złożony."

  def read(path) when is_binary(path) do
    with {:ok, entries} <- list_entries(path),
         archive = %{path: path, entries: entries},
         {:ok, workbook} <- read_xml(archive, @workbook, @max_total_bytes),
         {:ok, relationships} <- read_xml(archive, @workbook_relationships, workbook.budget),
         {:ok, sheet_entry} <- first_sheet_entry(workbook.xml, relationships.xml),
         {:ok, shared_strings} <- read_shared_strings(archive, relationships.budget),
         {:ok, styles} <- read_styles(archive, shared_strings.budget),
         {:ok, sheet} <- read_sheet(archive, sheet_entry, styles.budget),
         {:ok, rows} <-
           sheet_rows(sheet.xml, %{
             shared_strings: shared_strings.strings,
             date_styles: styles.date_styles
           }) do
      Sheet.check(rows)
    end
  end

  defp list_entries(path) do
    case :zip.list_dir(String.to_charlist(path)) do
      {:ok, [_comment | files]} -> {:ok, Map.new(files, &entry/1)}
      _not_a_zip -> {:error, @not_xlsx}
    end
  catch
    _kind, _reason -> {:error, @not_xlsx}
  end

  defp entry({:zip_file, name, info, _comment, offset, compressed_size}) do
    {List.to_string(name),
     %{size: elem(info, 1), offset: offset, compressed_size: compressed_size}}
  end

  defp read_sheet(archive, sheet_entry, budget) do
    if Map.has_key?(archive.entries, sheet_entry),
      do: read_xml(archive, sheet_entry, budget),
      else: {:error, @missing_sheet}
  end

  defp read_shared_strings(archive, budget) do
    if Map.has_key?(archive.entries, @shared_strings) do
      with {:ok, %{xml: xml, budget: budget}} <- read_xml(archive, @shared_strings, budget),
           {:ok, strings} <- shared_strings(xml) do
        {:ok, %{strings: strings, budget: budget}}
      end
    else
      {:ok, %{strings: {}, budget: budget}}
    end
  end

  defp read_styles(archive, budget) do
    if Map.has_key?(archive.entries, @styles) do
      with {:ok, %{xml: xml, budget: budget}} <- read_xml(archive, @styles, budget),
           {:ok, date_styles} <- date_styles(xml) do
        {:ok, %{date_styles: date_styles, budget: budget}}
      end
    else
      {:ok, %{date_styles: MapSet.new(), budget: budget}}
    end
  end

  defp read_xml(archive, name, budget) do
    with {:ok, entry} <- fetch_entry(archive.entries, name),
         :ok <- check_declared_size(entry),
         {:ok, xml} <- read_entry(archive.path, entry, min(@max_entry_bytes, budget)),
         :ok <- check_markup(xml) do
      {:ok, %{xml: xml, budget: budget - byte_size(xml)}}
    end
  end

  defp check_declared_size(%{size: size}) when size > @max_entry_bytes, do: {:error, @too_large}
  defp check_declared_size(_entry), do: :ok

  defp check_markup(xml) do
    cond do
      not ascii_compatible?(xml) -> {:error, @not_xlsx}
      Regex.match?(@forbidden_markup, xml) -> {:error, @forbidden}
      true -> :ok
    end
  end

  defp ascii_compatible?(<<0xFF, 0xFE, _rest::binary>>), do: false
  defp ascii_compatible?(<<0xFE, 0xFF, _rest::binary>>), do: false

  defp ascii_compatible?(xml) do
    start = binary_part(xml, 0, min(byte_size(xml), @ascii_check_bytes))
    not String.contains?(start, <<0>>)
  end

  defp fetch_entry(entries, name) do
    case Map.fetch(entries, name) do
      {:ok, entry} -> {:ok, entry}
      :error -> {:error, @not_xlsx}
    end
  end

  defp read_entry(path, entry, limit) do
    File.open(path, [:read, :binary], fn file ->
      with {:ok, header} <- :file.pread(file, entry.offset, @local_header_bytes),
           {:ok, %{method: method, data_offset: data_offset}} <- local_header(header, entry),
           {:ok, data} <- :file.pread(file, data_offset, entry.compressed_size) do
        entry_data(method, data, limit)
      else
        _unreadable -> {:error, @not_xlsx}
      end
    end)
    |> case do
      {:ok, {:ok, xml}} -> {:ok, xml}
      {:ok, {:error, reason}} -> {:error, reason}
      {:error, _reason} -> {:error, @not_xlsx}
    end
  end

  defp local_header(
         <<0x50, 0x4B, 0x03, 0x04, _version::16, flags::little-16, method::little-16,
           _modified::32, _crc::32, _compressed::32, _size::32, name_length::little-16,
           extra_length::little-16>>,
         entry
       )
       when Bitwise.band(flags, @encrypted_flag) == 0 do
    data_offset = entry.offset + @local_header_bytes + name_length + extra_length
    {:ok, %{method: method, data_offset: data_offset}}
  end

  defp local_header(_header, _entry), do: {:error, @not_xlsx}

  defp entry_data(@stored, data, limit) when byte_size(data) <= limit, do: {:ok, data}
  defp entry_data(@stored, _data, _limit), do: {:error, @too_large}
  defp entry_data(@deflated, data, limit), do: inflate(data, limit)
  defp entry_data(_method, _data, _limit), do: {:error, @not_xlsx}

  defp inflate(data, limit) do
    stream = :zlib.open()

    try do
      :ok = :zlib.inflateInit(stream, -15)

      stream
      |> :zlib.safeInflate(data)
      |> inflate_chunks(stream, %{chunks: [], size: 0, limit: limit})
    catch
      _kind, _reason -> {:error, @not_xlsx}
    after
      :zlib.close(stream)
    end
  end

  defp inflate_chunks({status, output}, stream, inflated) when status in [:continue, :finished] do
    size = inflated.size + IO.iodata_length(output)
    inflated = %{inflated | chunks: [inflated.chunks | output], size: size}

    cond do
      size > inflated.limit -> {:error, @too_large}
      status == :finished -> {:ok, IO.iodata_to_binary(inflated.chunks)}
      true -> stream |> :zlib.safeInflate([]) |> inflate_chunks(stream, inflated)
    end
  end

  defp inflate_chunks(_status, _stream, _inflated), do: {:error, @not_xlsx}

  defp first_sheet_entry(workbook, relationships) do
    with {:ok, relationship_id} <- first_sheet_relationship(workbook),
         {:ok, targets} <- relationship_targets(relationships),
         {:ok, target} <- Map.fetch(targets, relationship_id) do
      {:ok, entry_name(target)}
    else
      {:error, reason} -> {:error, reason}
      _no_sheet -> {:error, @missing_sheet}
    end
  end

  defp first_sheet_relationship(workbook) do
    parse(workbook, nil, fn
      {:startElement, _uri, ~c"sheet", _name, attributes}, nil ->
        prefixed_attribute(attributes, ~c"id")

      _event, found ->
        found
    end)
  end

  defp relationship_targets(relationships) do
    parse(relationships, %{}, fn
      {:startElement, _uri, ~c"Relationship", _name, attributes}, targets ->
        case {attribute(attributes, ~c"Id"), attribute(attributes, ~c"Target")} do
          {id, target} when is_binary(id) and is_binary(target) ->
            Map.put_new(targets, id, target)

          _incomplete ->
            targets
        end

      _event, targets ->
        targets
    end)
  end

  defp entry_name("/" <> absolute_target), do: absolute_target
  defp entry_name(target), do: "xl/" <> target

  defp shared_strings(xml) do
    initial = %{strings: [], count: 0, current: nil, in_text?: false, phonetic_depth: 0}

    with {:ok, state} <- parse(xml, initial, &shared_strings_event/2) do
      {:ok, state.strings |> Enum.reverse() |> List.to_tuple()}
    end
  end

  defp shared_strings_event({:startElement, _uri, ~c"si", _name, _attributes}, state),
    do: %{state | current: []}

  defp shared_strings_event({:startElement, _uri, ~c"rPh", _name, _attributes}, state),
    do: %{state | phonetic_depth: state.phonetic_depth + 1}

  defp shared_strings_event({:endElement, _uri, ~c"rPh", _name}, state),
    do: %{state | phonetic_depth: state.phonetic_depth - 1}

  defp shared_strings_event(
         {:startElement, _uri, ~c"t", _name, _attributes},
         %{current: current, phonetic_depth: 0} = state
       )
       when is_list(current),
       do: %{state | in_text?: true}

  defp shared_strings_event({:endElement, _uri, ~c"t", _name}, state),
    do: %{state | in_text?: false}

  defp shared_strings_event({:characters, characters}, %{in_text?: true} = state),
    do: %{state | current: [state.current | text(characters)]}

  defp shared_strings_event({:endElement, _uri, ~c"si", _name}, %{count: @max_shared_strings}),
    do: throw({:xlsx_error, @too_complex})

  defp shared_strings_event({:endElement, _uri, ~c"si", _name}, state) do
    %{
      state
      | strings: [IO.iodata_to_binary(state.current || []) | state.strings],
        count: state.count + 1,
        current: nil
    }
  end

  defp shared_strings_event(_event, state), do: state

  defp date_styles(xml) do
    initial = %{custom_formats: %{}, in_cell_formats?: false, cell_formats: []}

    with {:ok, state} <- parse(xml, initial, &styles_event/2) do
      date_format_by_id =
        state.cell_formats
        |> Enum.uniq()
        |> Map.new(&{&1, date_format?(&1, state.custom_formats)})

      {:ok,
       state.cell_formats
       |> Enum.reverse()
       |> Enum.with_index()
       |> Enum.filter(fn {format_id, _style} -> Map.fetch!(date_format_by_id, format_id) end)
       |> MapSet.new(fn {_format_id, style} -> style end)}
    end
  end

  defp styles_event({:startElement, _uri, ~c"numFmt", _name, attributes}, state) do
    case {attributes |> attribute(~c"numFmtId") |> whole_number(),
          attribute(attributes, ~c"formatCode")} do
      {format_id, code} when is_integer(format_id) and is_binary(code) ->
        %{state | custom_formats: Map.put(state.custom_formats, format_id, code)}

      _incomplete ->
        state
    end
  end

  defp styles_event({:startElement, _uri, ~c"cellXfs", _name, _attributes}, state),
    do: %{state | in_cell_formats?: true}

  defp styles_event({:endElement, _uri, ~c"cellXfs", _name}, state),
    do: %{state | in_cell_formats?: false}

  defp styles_event(
         {:startElement, _uri, ~c"xf", _name, attributes},
         %{in_cell_formats?: true} = state
       ) do
    format_id = attributes |> attribute(~c"numFmtId") |> whole_number()
    %{state | cell_formats: [format_id | state.cell_formats]}
  end

  defp styles_event(_event, state), do: state

  defp date_format?(format_id, custom_formats) do
    case Map.fetch(custom_formats, format_id) do
      {:ok, code} when byte_size(code) > @max_format_code_bytes -> false
      {:ok, code} -> Regex.match?(@date_format_letters, Regex.replace(@format_literals, code, ""))
      :error -> format_id in @built_in_date_formats
    end
  end

  defp sheet_rows(xml, %{shared_strings: shared_strings, date_styles: date_styles}) do
    initial = %{
      shared_strings: shared_strings,
      date_styles: date_styles,
      row: 0,
      next_column: 0,
      cell: nil,
      values: %{}
    }

    with {:ok, %{values: values}} <- parse(xml, initial, &sheet_event/2) do
      {:ok, dense_rows(values)}
    end
  end

  defp sheet_event({:startElement, _uri, ~c"row", _name, attributes}, state) do
    row =
      case attributes |> attribute(~c"r") |> whole_number() do
        row when is_integer(row) and row > 0 -> row
        _no_row -> state.row + 1
      end

    %{state | row: row, next_column: 0}
  end

  defp sheet_event({:startElement, _uri, ~c"c", _name, attributes}, state) do
    position = cell_position(attribute(attributes, ~c"r"), state)

    %{
      state
      | row: position.row,
        cell: %{
          column: position.column,
          type: attribute(attributes, ~c"t"),
          style: attributes |> attribute(~c"s") |> whole_number(),
          text: [],
          capturing?: false
        }
    }
  end

  defp sheet_event(
         {:startElement, _uri, element, _name, _attributes},
         %{cell: %{} = cell} = state
       )
       when element in [~c"v", ~c"t"],
       do: %{state | cell: %{cell | capturing?: true}}

  defp sheet_event({:endElement, _uri, element, _name}, %{cell: %{} = cell} = state)
       when element in [~c"v", ~c"t"],
       do: %{state | cell: %{cell | capturing?: false}}

  defp sheet_event({:characters, characters}, %{cell: %{capturing?: true} = cell} = state),
    do: %{state | cell: %{cell | text: [cell.text | text(characters)]}}

  defp sheet_event({:endElement, _uri, ~c"c", _name}, %{cell: %{} = cell} = state) do
    value = cell_value(cell, IO.iodata_to_binary(cell.text), state)

    put_value(
      %{state | cell: nil, next_column: cell.column + 1},
      %{row: state.row, column: cell.column, value: value}
    )
  end

  defp sheet_event(_event, state), do: state

  defp cell_position(reference, state) when is_binary(reference) do
    case Regex.run(@cell_reference, reference) do
      [_reference, letters, digits] ->
        %{row: String.to_integer(digits), column: column_index(letters)}

      nil ->
        %{row: state.row, column: state.next_column}
    end
  end

  defp cell_position(_reference, state), do: %{row: state.row, column: state.next_column}

  defp column_index(letters) do
    letters
    |> String.upcase()
    |> String.to_charlist()
    |> Enum.reduce(0, fn letter, index -> index * 26 + (letter - ?A + 1) end)
    |> Kernel.-(1)
  end

  defp cell_value(%{type: "s"}, text, %{shared_strings: shared_strings}) do
    case whole_number(text) do
      index when is_integer(index) and index >= 0 and index < tuple_size(shared_strings) ->
        elem(shared_strings, index)

      _not_an_index ->
        ""
    end
  end

  defp cell_value(%{type: type}, text, _sheet) when type in ["inlineStr", "str"], do: text
  defp cell_value(%{type: "b"}, "1", _sheet), do: "PRAWDA"
  defp cell_value(%{type: "b"}, "0", _sheet), do: "FAŁSZ"
  defp cell_value(%{type: "e"}, _text, _sheet), do: ""

  defp cell_value(%{style: style}, text, %{date_styles: date_styles}) do
    if MapSet.member?(date_styles, style),
      do: date_or_number_text(text),
      else: number_text(text)
  end

  defp date_or_number_text(text) do
    case Float.parse(text) do
      {serial, ""} when serial >= 1 and serial < @last_excel_serial + 1 ->
        @excel_epoch |> Date.add(trunc(serial)) |> Date.to_iso8601()

      _not_a_date_serial ->
        number_text(text)
    end
  end

  defp number_text(text), do: Regex.replace(@whole_number_with_zero_fraction, text, "\\1")

  defp put_value(state, %{value: ""}), do: state
  defp put_value(state, %{row: row}) when row < 1, do: state

  defp put_value(state, %{row: row, column: column, value: value}) do
    with :ok <- Sheet.check_size(%{data_rows: row - 1, columns: column + 1}),
         :ok <- Sheet.check_cell(value) do
      %{
        state
        | values: Map.update(state.values, row, %{column => value}, &Map.put(&1, column, value))
      }
    else
      {:error, message} -> throw({:xlsx_error, message})
    end
  end

  defp dense_rows(values) when map_size(values) == 0, do: []

  defp dense_rows(values) do
    last_row = values |> Map.keys() |> Enum.max()

    Enum.map(1..last_row//1, fn row ->
      case Map.get(values, row) do
        nil -> []
        cells -> Enum.map(0..(cells |> Map.keys() |> Enum.max())//1, &Map.get(cells, &1, ""))
      end
    end)
  end

  defp parse(xml, initial_state, handler) do
    event_fun = fn event, _location, parsing ->
      %{parsing | depth: depth(event, parsing.depth), state: handler.(event, parsing.state)}
    end

    options =
      @parser_guards ++ [event_fun: event_fun, event_state: %{depth: 0, state: initial_state}]

    case :xmerl_sax_parser.stream(xml, options) do
      {:ok, %{state: state}, _rest} -> {:ok, state}
      {:xlsx_error, _location, message, _end_tags, _event_state} -> {:error, message}
      _parse_error -> {:error, @not_xlsx}
    end
  catch
    _kind, _reason -> {:error, @not_xlsx}
  end

  defp depth({:startElement, _uri, _local_name, _name, _attributes}, @max_depth),
    do: throw({:xlsx_error, @too_complex})

  defp depth({:startElement, _uri, _local_name, _name, _attributes}, depth), do: depth + 1
  defp depth({:endElement, _uri, _local_name, _name}, depth), do: depth - 1
  defp depth(_event, depth), do: depth

  defp prefixed_attribute(attributes, local_name) do
    Enum.find_value(attributes, fn
      {_uri, prefix, ^local_name, value} when prefix != [] -> text(value)
      _attribute -> nil
    end)
  end

  defp attribute(attributes, local_name) do
    Enum.find_value(attributes, fn
      {_uri, [], ^local_name, value} -> text(value)
      _attribute -> nil
    end)
  end

  defp whole_number(text) when is_binary(text) do
    case Integer.parse(text) do
      {number, ""} -> number
      _not_a_number -> nil
    end
  end

  defp whole_number(_text), do: nil

  defp text(characters) do
    case :unicode.characters_to_binary(characters) do
      text when is_binary(text) -> text
      _invalid -> throw({:xlsx_error, @not_xlsx})
    end
  end
end
