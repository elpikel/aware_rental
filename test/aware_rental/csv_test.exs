defmodule AwareRental.CSVTest do
  use ExUnit.Case, async: true

  alias AwareRental.CSV

  @bom "\uFEFF"

  test "rows are encoded with a byte order mark, commas between cells and CRLF line ends" do
    assert encoded([["Nieruchomość", "Województwo"], ["Park Łódź", "łódzkie"]]) ==
             @bom <> "Nieruchomość,Województwo\r\nPark Łódź,łódzkie\r\n"
  end

  test "no rows encode to the byte order mark alone" do
    assert encoded([]) == @bom
  end

  test "numbers are written as they are and nil as an empty cell" do
    assert encoded([[46_751, nil, "4,50"]]) == @bom <> "46751,,\"4,50\"\r\n"
  end

  test "a cell with a comma, a quote or a line break is quoted with its quotes doubled" do
    assert encoded([["a,b", "say \"hi\"", "line\nbreak", "carriage\rreturn"]]) ==
             @bom <> "\"a,b\",\"say \"\"hi\"\"\",\"line\nbreak\",\"carriage\rreturn\"\r\n"
  end

  test "a cell starting with a formula character gets a leading single quote" do
    assert encoded([["=1+1", "+48 600", "-5", "@SUM(A1)", "\tx", "\rx"]]) ==
             @bom <> "'=1+1,'+48 600,'-5,'@SUM(A1),'\tx,\"'\rx\"\r\n"
  end

  test "a formula cell that also needs quoting is defused inside the quotes" do
    assert encoded([["=cmd|' /C calc'!A0", "=HYPERLINK(\"http://x\",\"y\")"]]) ==
             @bom <> "'=cmd|' /C calc'!A0,\"'=HYPERLINK(\"\"http://x\"\",\"\"y\"\")\"\r\n"
  end

  test "a formula character later in the cell is left alone" do
    assert encoded([["Park A-2", "a=b"]]) == @bom <> "Park A-2,a=b\r\n"
  end

  test "a comma-separated file decodes into rows of cells" do
    assert CSV.decode("Nieruchomość,Moduł\nPark Łódź,A1\nPark Łódź,A2\n") ==
             {:ok, [["Nieruchomość", "Moduł"], ["Park Łódź", "A1"], ["Park Łódź", "A2"]]}
  end

  test "a semicolon header, as Polish Excel writes, makes the semicolon the separator" do
    assert CSV.decode("Nieruchomość;Czynsz bazowy\r\nPark;4,50\r\n") ==
             {:ok, [["Nieruchomość", "Czynsz bazowy"], ["Park", "4,50"]]}
  end

  test "quoted cells keep separators, line breaks and doubled quotes" do
    assert CSV.decode(~s(a,b\r\n"x, y","line\r\nbreak"\n"say ""hi""",""\n)) ==
             {:ok, [["a", "b"], ["x, y", "line\r\nbreak"], [~s(say "hi"), ""]]}
  end

  test "a byte order mark is dropped and a file without a final line end keeps its last row" do
    assert CSV.decode(@bom <> "a,b\n1,2") == {:ok, [["a", "b"], ["1", "2"]]}
  end

  test "empty cells, a trailing separator, blank lines and a lone CR are kept as cells and rows" do
    assert CSV.decode("a,b,\n\n,x\r1,2") ==
             {:ok, [["a", "b", ""], [""], ["", "x"], ["1", "2"]]}
  end

  test "a quote inside an unquoted cell or text after a closing quote is kept as text" do
    assert CSV.decode(~s(a,b\n5" pipe,"x"y\n)) == {:ok, [["a", "b"], [~s(5" pipe), "xy"]]}
  end

  test "an encoded file decodes back to its rows" do
    rows = [["Nieruchomość", "Opis"], ["Park, \"A\"", "linia\nbreak"]]

    assert rows |> CSV.encode() |> IO.iodata_to_binary() |> CSV.decode() == {:ok, rows}
  end

  test "a file that is not UTF-8 is refused" do
    assert CSV.decode("Nieruchomo\xB6\xE6;Modu\xB3\n") ==
             {:error, "Plik nie jest w kodowaniu UTF-8."}

    assert CSV.decode(<<0xFF, 0xFE, 0, 0, 0x89, 0x50>>) ==
             {:error, "Plik nie jest w kodowaniu UTF-8."}
  end

  test "an empty file or one with only whitespace is refused" do
    assert CSV.decode("") == {:error, "Plik jest pusty."}
    assert CSV.decode(@bom <> " \r\n\n") == {:error, "Plik jest pusty."}
  end

  test "an unclosed quote is refused" do
    assert CSV.decode(~s(a,b\n"open,1\n)) == {:error, "Plik CSV ma niezamknięty cudzysłów."}
  end

  test "more than 5 000 data rows, 40 columns or 2 000 characters in a cell are refused" do
    header = "a\n"

    assert CSV.decode(header <> String.duplicate("x\n", 5_000)) ==
             {:ok, [["a"] | List.duplicate(["x"], 5_000)]}

    assert CSV.decode(header <> String.duplicate("x\n", 5_001)) ==
             {:error, "Plik ma więcej niż 5\u00A0000\u00A0wierszy danych."}

    assert {:ok, [columns]} = CSV.decode(Enum.join(List.duplicate("c", 40), ","))
    assert length(columns) == 40

    assert CSV.decode(Enum.join(List.duplicate("c", 41), ",")) ==
             {:error, "Plik ma więcej niż 40\u00A0kolumn."}

    assert CSV.decode("a\n" <> String.duplicate("ą", 2_000)) ==
             {:ok, [["a"], [String.duplicate("ą", 2_000)]]}

    assert CSV.decode("a\n" <> String.duplicate("ą", 2_001)) ==
             {:error, "Komórka w pliku ma więcej niż 2\u00A0000\u00A0znaków."}
  end

  test "a file of line breaks stops at the row limit instead of decoding every row" do
    assert CSV.decode("a\n" <> String.duplicate("\n", 10 * 1024 * 1024)) ==
             {:error, "Plik ma więcej niż 5\u00A0000\u00A0wierszy danych."}
  end

  test "a line of separators stops at the column limit instead of decoding every cell" do
    assert CSV.decode(String.duplicate(",", 10 * 1024 * 1024)) ==
             {:error, "Plik ma więcej niż 40\u00A0kolumn."}
  end

  test "a quoted cell of doubled quotes stops at the cell limit while it is read" do
    assert CSV.decode("a\n\"" <> String.duplicate("\"\"", 5 * 1024 * 1024) <> "\"") ==
             {:error, "Komórka w pliku ma więcej niż 2\u00A0000\u00A0znaków."}
  end

  test "more than 5 000 000 characters of text in the whole file are refused" do
    cell = String.duplicate("x", 2_000)
    row = Enum.join(List.duplicate(cell, 40), ",")

    assert CSV.decode("a\n" <> Enum.join(List.duplicate(row, 63), "\n")) ==
             {:error, "Plik ma więcej niż 5\u00A0000\u00A0000\u00A0znaków tekstu."}

    assert {:ok, _rows} = CSV.decode("a\n" <> Enum.join(List.duplicate(row, 62), "\n"))
  end

  defp encoded(rows) do
    rows
    |> CSV.encode()
    |> IO.iodata_to_binary()
  end
end
