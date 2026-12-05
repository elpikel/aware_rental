defmodule AwareRental.XlsxFixtures do
  @moduledoc """
  Builds minimal `.xlsx` files from handwritten XML with OTP's `:zip`, so the
  reader is tested against real workbook bytes, hostile ones included.
  """

  @workbook """
  <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
  <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
    <sheets><sheet name="Moduły" sheetId="1" r:id="rId1"/><sheet name="Drugi" sheetId="2" r:id="rId2"/></sheets>
  </workbook>
  """

  @relationships """
  <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
  <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
    <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/>
    <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
  </Relationships>
  """

  @second_sheet """
  <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>Drugi arkusz</t></is></c></row></sheetData></worksheet>
  """

  def workbook_entries(sheet_xml, shared_strings_xml \\ nil) do
    %{
      "[Content_Types].xml" => "<Types/>",
      "xl/workbook.xml" => @workbook,
      "xl/_rels/workbook.xml.rels" => @relationships,
      "xl/worksheets/sheet1.xml" => sheet_xml,
      "xl/worksheets/sheet2.xml" => @second_sheet
    }
    |> put_shared_strings(shared_strings_xml)
  end

  def sheet_xml(rows_xml) do
    """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>#{rows_xml}</sheetData></worksheet>
    """
  end

  def shared_strings_xml(strings) do
    items = Enum.map_join(strings, &"<si><t>#{escape(&1)}</t></si>")

    """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="#{length(strings)}">#{items}</sst>
    """
  end

  @doc """
  A `styles.xml` whose cell formats (`cellXfs`, indexed from 0 by a cell's
  `s` attribute) use the given number format ids, with custom format codes by
  id. A cell style format (`cellStyleXfs`) with a date format is always
  included, so a reader that counts it as a cell format reads the wrong styles.
  """
  def styles_xml(%{cell_formats: cell_formats, custom_formats: custom_formats}) do
    number_formats =
      Enum.map_join(custom_formats, fn {id, code} ->
        ~s(<numFmt numFmtId="#{id}" formatCode="#{escape(code)}"/>)
      end)

    cell_xfs = Enum.map_join(cell_formats, &~s(<xf numFmtId="#{&1}" fontId="0"/>))

    """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><numFmts>#{number_formats}</numFmts><cellStyleXfs><xf numFmtId="14"/></cellStyleXfs><cellXfs>#{cell_xfs}</cellXfs></styleSheet>
    """
  end

  def xlsx_binary(entries) when is_map(entries) do
    files = Enum.map(entries, fn {name, content} -> {String.to_charlist(name), content} end)
    {:ok, {_name, binary}} = :zip.create(~c"workbook.xlsx", files, [:memory])
    binary
  end

  def rows_xlsx_binary(rows) do
    strings = rows |> List.flatten() |> Enum.filter(&is_binary/1) |> Enum.uniq()
    string_indexes = strings |> Enum.with_index() |> Map.new()

    rows_xml =
      rows
      |> Enum.with_index(1)
      |> Enum.map_join(fn {cells, row} ->
        cells_xml =
          cells
          |> Enum.with_index()
          |> Enum.map_join(fn {cell, column} ->
            cell_xml(cell, "#{<<?A + column>>}#{row}", string_indexes)
          end)

        ~s(<row r="#{row}">#{cells_xml}</row>)
      end)

    rows_xml
    |> sheet_xml()
    |> workbook_entries(shared_strings_xml(strings))
    |> xlsx_binary()
  end

  def write_file(dir, name, content) do
    path = Path.join(dir, name)
    File.write!(path, content)
    path
  end

  defp cell_xml(nil, _reference, _string_indexes), do: ""

  defp cell_xml(cell, reference, string_indexes) when is_binary(cell),
    do: ~s(<c r="#{reference}" t="s"><v>#{Map.fetch!(string_indexes, cell)}</v></c>)

  defp cell_xml(cell, reference, _string_indexes) when is_number(cell),
    do: ~s(<c r="#{reference}"><v>#{cell}</v></c>)

  defp put_shared_strings(entries, nil), do: entries

  defp put_shared_strings(entries, shared_strings_xml),
    do: Map.put(entries, "xl/sharedStrings.xml", shared_strings_xml)

  defp escape(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end
end
