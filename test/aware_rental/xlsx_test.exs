defmodule AwareRental.XlsxTest do
  use ExUnit.Case, async: true

  import AwareRental.XlsxFixtures

  alias AwareRental.Xlsx

  @moduletag :tmp_dir

  test "the first worksheet is read with shared strings and numbers as text", %{tmp_dir: tmp_dir} do
    binary =
      rows_xlsx_binary([
        ["Nieruchomość", "Powierzchnia m2", "Czynsz bazowy"],
        ["Park Łódź & Co", 2380.0, 4.5],
        ["Park <Opole>", 1200, nil]
      ])

    assert read(tmp_dir, binary) ==
             {:ok,
              [
                ["Nieruchomość", "Powierzchnia m2", "Czynsz bazowy"],
                ["Park Łódź & Co", "2380", "4.5"],
                ["Park <Opole>", "1200"]
              ]}
  end

  test "inline strings, formula strings, booleans and errors are read by their cell type", %{
    tmp_dir: tmp_dir
  } do
    rows_xml = """
    <row r="1">
      <c r="A1" t="inlineStr"><is><t>Moduł</t></is></c>
      <c r="B1" t="inlineStr"><is><r><t>W </t></r><r><t>negocjacjach</t></r></is></c>
      <c r="C1" t="str"><f>A1</f><v>Moduł</v></c>
      <c r="D1" t="b"><v>1</v></c>
      <c r="E1" t="b"><v>0</v></c>
      <c r="F1" t="e"><v>#DIV/0!</v></c>
      <c r="G1" t="n"><v>-12.000</v></c>
    </row>
    """

    assert read(tmp_dir, rows_xml |> sheet_xml() |> workbook_entries() |> xlsx_binary()) ==
             {:ok, [["Moduł", "W negocjacjach", "Moduł", "PRAWDA", "FAŁSZ", "", "-12"]]}
  end

  test "a shared string's rich text runs are joined and its phonetic hint left out", %{
    tmp_dir: tmp_dir
  } do
    shared_strings = """
    <sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
      <si><r><t>Park </t></r><r><t>Łódź</t></r><rPh><t>パーク</t></rPh></si>
    </sst>
    """

    binary =
      ~s(<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>7</v></c></row>)
      |> sheet_xml()
      |> workbook_entries(shared_strings)
      |> xlsx_binary()

    assert read(tmp_dir, binary) == {:ok, [["Park Łódź"]]}
  end

  test "sparse cells are placed by their reference and empty rows are kept as empty", %{
    tmp_dir: tmp_dir
  } do
    rows_xml = """
    <row r="1"><c r="C1" t="inlineStr"><is><t>c</t></is></c><c r="A1" t="inlineStr"><is><t>a</t></is></c></row>
    <row r="3"><c r="B3"><v>2</v></c><c r="D3" s="1"/></row>
    <row><c t="inlineStr"><is><t>x</t></is></c><c t="inlineStr"><is><t>y</t></is></c></row>
    """

    assert read(tmp_dir, rows_xml |> sheet_xml() |> workbook_entries() |> xlsx_binary()) ==
             {:ok, [["a", "", "c"], [], ["", "2"], ["x", "y"]]}
  end

  test "an absolute sheet target in the relationships is followed", %{tmp_dir: tmp_dir} do
    relationships = """
    <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
      <Relationship Id="rId1" Target="/xl/worksheets/sheet1.xml"/>
    </Relationships>
    """

    binary =
      ~s(<row r="1"><c r="A1" t="inlineStr"><is><t>ok</t></is></c></row>)
      |> sheet_xml()
      |> workbook_entries()
      |> Map.put("xl/_rels/workbook.xml.rels", relationships)
      |> xlsx_binary()

    assert read(tmp_dir, binary) == {:ok, [["ok"]]}
  end

  test "a file that is not a zip, or junk bytes after a zip signature, is not an xlsx", %{
    tmp_dir: tmp_dir
  } do
    assert read(tmp_dir, "Nieruchomość;Moduł\n") ==
             {:error, "Plik nie jest prawidłowym plikiem .xlsx."}

    assert read(tmp_dir, "PK\x03\x04" <> :crypto.strong_rand_bytes(200)) ==
             {:error, "Plik nie jest prawidłowym plikiem .xlsx."}

    assert read(tmp_dir, "") == {:error, "Plik nie jest prawidłowym plikiem .xlsx."}
  end

  test "a zip without a workbook or with malformed XML is not an xlsx", %{tmp_dir: tmp_dir} do
    assert read(tmp_dir, xlsx_binary(%{"word/document.xml" => "<w/>"})) ==
             {:error, "Plik nie jest prawidłowym plikiem .xlsx."}

    broken = "<row r=\"1\"><c r=\"A1\"><v>1</v></row>" |> sheet_xml() |> workbook_entries()

    assert read(tmp_dir, xlsx_binary(broken)) ==
             {:error, "Plik nie jest prawidłowym plikiem .xlsx."}
  end

  test "a workbook whose first sheet is missing is refused", %{tmp_dir: tmp_dir} do
    without_sheet =
      ""
      |> sheet_xml()
      |> workbook_entries()
      |> Map.delete("xl/worksheets/sheet1.xml")

    assert read(tmp_dir, xlsx_binary(without_sheet)) == {:error, "W pliku brakuje arkusza."}

    no_sheets =
      ""
      |> sheet_xml()
      |> workbook_entries()
      |> Map.put("xl/workbook.xml", "<workbook><sheets/></workbook>")

    assert read(tmp_dir, xlsx_binary(no_sheets)) == {:error, "W pliku brakuje arkusza."}

    traversal =
      ""
      |> sheet_xml()
      |> workbook_entries()
      |> Map.put(
        "xl/_rels/workbook.xml.rels",
        ~s(<Relationships><Relationship Id="rId1" Target="../../../etc/passwd"/></Relationships>)
      )

    assert read(tmp_dir, xlsx_binary(traversal)) == {:error, "W pliku brakuje arkusza."}
  end

  test "XML with a DOCTYPE or an ENTITY anywhere it is read is refused", %{tmp_dir: tmp_dir} do
    bomb = """
    <?xml version="1.0"?>
    <!DOCTYPE lolz [<!ENTITY lol "lol"><!ENTITY lol2 "&lol;&lol;&lol;&lol;">]>
    <worksheet><sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>&lol2;</t></is></c></row></sheetData></worksheet>
    """

    assert read(tmp_dir, bomb |> workbook_entries() |> xlsx_binary()) ==
             {:error, "Plik zawiera niedozwolone elementy XML."}

    entity_strings = ~s(<sst><!entity x SYSTEM "file:///etc/passwd"><si><t>x</t></si></sst>)

    assert read(tmp_dir, "" |> sheet_xml() |> workbook_entries(entity_strings) |> xlsx_binary()) ==
             {:error, "Plik zawiera niedozwolone elementy XML."}

    doctype_workbook =
      ""
      |> sheet_xml()
      |> workbook_entries()
      |> Map.update!("xl/workbook.xml", &String.replace(&1, "<workbook", "<!DOCTYPE w><workbook"))

    assert read(tmp_dir, xlsx_binary(doctype_workbook)) ==
             {:error, "Plik zawiera niedozwolone elementy XML."}
  end

  test "an entry declared over 8 MB is refused before unzipping", %{tmp_dir: tmp_dir} do
    oversized_sheet = sheet_xml(String.duplicate(" ", 8 * 1024 * 1024))

    assert read(tmp_dir, oversized_sheet |> workbook_entries() |> xlsx_binary()) ==
             {:error, "Plik .xlsx jest za duży po rozpakowaniu."}
  end

  test "an entry that inflates past 8 MB while declaring a small size is stopped", %{
    tmp_dir: tmp_dir
  } do
    binary =
      " "
      |> String.duplicate(9 * 1024 * 1024)
      |> sheet_xml()
      |> workbook_entries()
      |> xlsx_binary()
      |> declare_small_sizes()

    assert read(tmp_dir, binary) == {:error, "Plik .xlsx jest za duży po rozpakowaniu."}
  end

  test "the entries read inflating past 16 MB together are stopped even when each lies small", %{
    tmp_dir: tmp_dir
  } do
    padding = String.duplicate(" ", 6 * 1024 * 1024)

    binary =
      ~s(<row r="1"><c r="A1" t="s"><v>0</v></c></row>#{padding})
      |> sheet_xml()
      |> workbook_entries(shared_strings_xml(["a"]) <> padding)
      |> Map.update!("xl/workbook.xml", &(&1 <> padding))
      |> xlsx_binary()
      |> declare_small_sizes()

    assert read(tmp_dir, binary) == {:error, "Plik .xlsx jest za duży po rozpakowaniu."}
  end

  test "entries that are never read do not count towards the size limit", %{tmp_dir: tmp_dir} do
    padding = :binary.copy(<<0>>, 9 * 1024 * 1024)

    binary =
      ~s(<row r="1"><c r="A1"><v>1</v></c></row>)
      |> sheet_xml()
      |> workbook_entries()
      |> Map.merge(%{"xl/media/a.bin" => padding, "xl/media/b.bin" => padding})
      |> xlsx_binary()

    assert read(tmp_dir, binary) == {:ok, [["1"]]}
  end

  test "more than 200 000 shared strings are refused while they are read", %{tmp_dir: tmp_dir} do
    items = String.duplicate("<si><t>a</t></si>", 200_001)

    binary =
      ~s(<row r="1"><c r="A1"><v>1</v></c></row>)
      |> sheet_xml()
      |> workbook_entries("<sst>#{items}</sst>")
      |> xlsx_binary()

    assert read(tmp_dir, binary) == {:error, "Plik .xlsx jest zbyt złożony."}
  end

  test "elements nested deeper than 32 levels are refused while they are read", %{
    tmp_dir: tmp_dir
  } do
    nested = String.duplicate("<x>", 100_000) <> String.duplicate("</x>", 100_000)

    binary = nested |> sheet_xml() |> workbook_entries() |> xlsx_binary()

    assert read(tmp_dir, binary) == {:error, "Plik .xlsx jest zbyt złożony."}
  end

  test "a cell longer than 2 000 characters stops the sheet as soon as it is read", %{
    tmp_dir: tmp_dir
  } do
    long = String.duplicate("ą", 2_001)

    binary =
      ~s(<row r="1"><c r="A1" t="inlineStr"><is><t>#{long}</t></is></c></row>)
      |> sheet_xml()
      |> workbook_entries()
      |> xlsx_binary()

    assert read(tmp_dir, binary) ==
             {:error, "Komórka w pliku ma więcej niż 2\u00A0000\u00A0znaków."}
  end

  test "a cell reference to row 0 is not trusted and the cell stays in its row", %{
    tmp_dir: tmp_dir
  } do
    rows_xml = """
    <c r="B0"><v>9</v></c>
    <row r="1"><c r="A1"><v>1</v></c></row>
    <row r="2"><c r="A0"><v>2</v></c></row>
    """

    assert read(tmp_dir, rows_xml |> sheet_xml() |> workbook_entries() |> xlsx_binary()) ==
             {:ok, [["1"], ["2"]]}

    only_row_zero = ~s(<c r="A0"><v>9</v></c>)

    assert read(tmp_dir, only_row_zero |> sheet_xml() |> workbook_entries() |> xlsx_binary()) ==
             {:error, "Plik jest pusty."}
  end

  test "a character reference to a surrogate or past Unicode is not a valid xlsx", %{
    tmp_dir: tmp_dir
  } do
    for reference <- ["&#xD800;", "&#1114112;", "&#0;"] do
      binary =
        ~s(<row r="1"><c r="A1" t="inlineStr"><is><t>a#{reference}</t></is></c></row>)
        |> sheet_xml()
        |> workbook_entries()
        |> xlsx_binary()

      assert read(tmp_dir, binary) == {:error, "Plik nie jest prawidłowym plikiem .xlsx."}
    end
  end

  test "values past 40 columns or 5 000 data rows are refused, empty styled cells are not", %{
    tmp_dir: tmp_dir
  } do
    styled = ~s(<row r="1"><c r="A1"><v>1</v></c><c r="AZ1" s="2"/></row><row r="9000" s="1"/>)

    assert read(tmp_dir, styled |> sheet_xml() |> workbook_entries() |> xlsx_binary()) ==
             {:ok, [["1"]]}

    wide = ~s(<row r="1"><c r="AO1"><v>1</v></c></row>)

    assert read(tmp_dir, wide |> sheet_xml() |> workbook_entries() |> xlsx_binary()) ==
             {:error, "Plik ma więcej niż 40 kolumn."}

    long = ~s(<row r="5002"><c r="A5002"><v>1</v></c></row>)

    assert read(tmp_dir, long |> sheet_xml() |> workbook_entries() |> xlsx_binary()) ==
             {:error, "Plik ma więcej niż 5 000 wierszy danych."}

    assert {:ok, rows} =
             ~s(<row r="5001"><c r="A5001"><v>1</v></c></row>)
             |> sheet_xml()
             |> workbook_entries()
             |> xlsx_binary()
             |> then(&read(tmp_dir, &1))

    assert length(rows) == 5_001
  end

  test "a sheet without any value is empty", %{tmp_dir: tmp_dir} do
    assert read(tmp_dir, "<row r=\"1\"/>" |> sheet_xml() |> workbook_entries() |> xlsx_binary()) ==
             {:error, "Plik jest pusty."}
  end

  test "a UTF-16 sheet with a DOCTYPE and an ENTITY is refused, little or big endian, with or without a BOM",
       %{tmp_dir: tmp_dir} do
    sheet = """
    <?xml version="1.0" encoding="UTF-16"?>
    <!DOCTYPE worksheet [<!ENTITY x "PWNED">]>
    <worksheet><sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>&x;</t></is></c></row></sheetData></worksheet>
    """

    for encoding <- [{:utf16, :little}, {:utf16, :big}], bom? <- [true, false] do
      encoded = :unicode.characters_to_binary(sheet, :utf8, encoding)
      encoded = if bom?, do: :unicode.encoding_to_bom(encoding) <> encoded, else: encoded

      assert read(tmp_dir, encoded |> workbook_entries() |> xlsx_binary()) ==
               {:error, "Plik nie jest prawidłowym plikiem .xlsx."}
    end
  end

  test "a UTF-8 sheet declaring an internal entity or a SYSTEM external entity is refused", %{
    tmp_dir: tmp_dir
  } do
    for declaration <- [~s(<!ENTITY x "PWNED">), ~s(<!ENTITY x SYSTEM "file:///etc/passwd">)] do
      sheet =
        ~s(<?xml version="1.0"?><!DOCTYPE worksheet [#{declaration}]><worksheet><sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>&x;</t></is></c></row></sheetData></worksheet>)

      assert read(tmp_dir, sheet |> workbook_entries() |> xlsx_binary()) ==
               {:error, "Plik zawiera niedozwolone elementy XML."}
    end
  end

  test "element and attribute names from the file never become atoms", %{tmp_dir: tmp_dir} do
    rows_xml =
      ~s(<row r="1" never_an_atom_attr_5c1e="x"><never_an_atom_tag_5c1e/><c r="A1"><v>1</v></c></row>)

    assert read(tmp_dir, rows_xml |> sheet_xml() |> workbook_entries() |> xlsx_binary()) ==
             {:ok, [["1"]]}

    assert_raise ArgumentError, fn -> String.to_existing_atom("never_an_atom_tag_5c1e") end
    assert_raise ArgumentError, fn -> String.to_existing_atom("never_an_atom_attr_5c1e") end
  end

  test "a number in a cell with a date format is read as its ISO date, other numbers stay numbers",
       %{tmp_dir: tmp_dir} do
    rows_xml = """
    <row r="1">
      <c r="A1" s="1"><v>47192</v></c>
      <c r="B1" s="2"><v>47192.75</v></c>
      <c r="C1" s="3"><v>47192</v></c>
      <c r="D1" s="0"><v>47192</v></c>
      <c r="E1"><v>47192</v></c>
      <c r="F1" s="4"><v>47192</v></c>
      <c r="G1" s="5"><v>47192</v></c>
      <c r="H1" s="1" t="s"><v>0</v></c>
      <c r="I1" s="1"><v>0</v></c>
      <c r="J1" s="1"><v>9999999</v></c>
      <c r="K1" s="9"><v>47192</v></c>
    </row>
    """

    styles =
      styles_xml(%{
        cell_formats: [0, 14, 22, 164, 165, 166],
        custom_formats: %{164 => "dd.mm.yyyy", 165 => "#,##0\\ \"zł\"", 166 => "[$-415]mmm yy"}
      })

    binary =
      rows_xml
      |> sheet_xml()
      |> workbook_entries(shared_strings_xml(["2029"]))
      |> Map.put("xl/styles.xml", styles)
      |> xlsx_binary()

    assert read(tmp_dir, binary) ==
             {:ok,
              [
                [
                  "2029-03-15",
                  "2029-03-15",
                  "2029-03-15",
                  "47192",
                  "47192",
                  "47192",
                  "2029-03-15",
                  "2029",
                  "0",
                  "9999999",
                  "47192"
                ]
              ]}
  end

  test "a styles part with a DOCTYPE is refused", %{tmp_dir: tmp_dir} do
    styles =
      %{cell_formats: [14], custom_formats: %{}}
      |> styles_xml()
      |> String.replace("<styleSheet", "<!DOCTYPE s><styleSheet")

    binary =
      ~s(<row r="1"><c r="A1" s="0"><v>47192</v></c></row>)
      |> sheet_xml()
      |> workbook_entries()
      |> Map.put("xl/styles.xml", styles)
      |> xlsx_binary()

    assert read(tmp_dir, binary) == {:error, "Plik zawiera niedozwolone elementy XML."}
  end

  test "a custom number format longer than 255 bytes is not a date format", %{tmp_dir: tmp_dir} do
    styles =
      styles_xml(%{
        cell_formats: [164, 165],
        custom_formats: %{
          164 => "[" <> String.duplicate("d", 255),
          165 => "[" <> String.duplicate("d", 254)
        }
      })

    binary =
      ~s(<row r="1"><c r="A1" s="0"><v>47192</v></c><c r="B1" s="1"><v>47192</v></c></row>)
      |> sheet_xml()
      |> workbook_entries()
      |> Map.put("xl/styles.xml", styles)
      |> xlsx_binary()

    assert read(tmp_dir, binary) == {:ok, [["47192", "2029-03-15"]]}
  end

  test "without a styles part every number stays a number", %{tmp_dir: tmp_dir} do
    binary =
      ~s(<row r="1"><c r="A1" s="1"><v>47192</v></c></row>)
      |> sheet_xml()
      |> workbook_entries()
      |> xlsx_binary()

    assert read(tmp_dir, binary) == {:ok, [["47192"]]}
  end

  defp read(tmp_dir, binary) do
    tmp_dir
    |> write_file("plik-#{System.unique_integer([:positive])}.xlsx", binary)
    |> Xlsx.read()
  end

  defp declare_small_sizes(zip) do
    zip
    |> :binary.matches(<<0x50, 0x4B, 0x01, 0x02>>)
    |> Enum.reduce(zip, fn {offset, _length}, patched ->
      <<before::binary-size(^offset + 24), _size::32, rest::binary>> = patched
      <<before::binary, 100::little-32, rest::binary>>
    end)
  end
end
