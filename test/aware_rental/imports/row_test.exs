defmodule AwareRental.Imports.RowTest do
  use ExUnit.Case, async: true

  alias AwareRental.Imports.Row

  @all_columns %{
    property: 0,
    unit_label: 1,
    area_m2: 2,
    status: 3,
    tenant_name: 4,
    lease_end: 5,
    base_rent: 6
  }

  test "a full row gives the Property name, the Unit label, the Unit values and the rent" do
    assert Row.parse(
             [
               " Park Łódź ",
               " A1 ",
               "2 380",
               "Wynajęte",
               " Firma sp. z o.o. ",
               "03.2029",
               "4,50"
             ],
             @all_columns
           ) ==
             {:ok,
              %{
                property_name: "Park Łódź",
                label: "A1",
                unit_attrs: %{
                  area_m2: 2_380,
                  status: :leased,
                  tenant_name: "Firma sp. z o.o.",
                  lease_end: ~D[2029-03-01]
                },
                base_rent: Decimal.new("4.50")
              }}
  end

  test "empty optional cells are nil and unmapped optional fields are left out of the Unit values" do
    assert Row.parse(["Park", "", "100", "dostępne", "", "", ""], @all_columns) ==
             {:ok,
              %{
                property_name: "Park",
                label: nil,
                unit_attrs: %{area_m2: 100, status: :available, tenant_name: nil, lease_end: nil},
                base_rent: nil
              }}

    assert Row.parse(["Park", "100", "available"], %{property: 0, area_m2: 1, status: 2}) ==
             {:ok,
              %{
                property_name: "Park",
                label: nil,
                unit_attrs: %{area_m2: 100, status: :available},
                base_rent: nil
              }}
  end

  test "an area is read with spaces or a zero fraction" do
    for {text, area_m2} <- [
          {"2380", 2_380},
          {"2 380", 2_380},
          {"2 380", 2_380},
          {"2380.0", 2_380},
          {"2380,00", 2_380}
        ] do
      assert {:ok, %{unit_attrs: %{area_m2: ^area_m2}}} = parse_area(text)
    end
  end

  test "an area that is missing, zero, fractional or not a number is refused" do
    assert parse_area("") == {:error, :missing_area}

    for text <- ["0", "-5", "12.5", "2.380", "abc", "1e3", "9999999999"] do
      assert parse_area(text) == {:error, :invalid_area}
    end
  end

  test "a status is read from its Polish label or its name, in any case" do
    for {text, status} <- [
          {"Dostępne", :available},
          {"W NEGOCJACJACH", :negotiating},
          {"wynajęte", :leased},
          {"W przygotowaniu", :in_preparation},
          {"available", :available},
          {"Negotiating", :negotiating},
          {"LEASED", :leased},
          {"in_preparation", :in_preparation}
        ] do
      assert {:ok, %{unit_attrs: %{status: ^status}}} = parse_status(text)
    end
  end

  test "a missing or unknown status is refused" do
    assert parse_status("") == {:error, :missing_status}
    assert parse_status("Sprzedane") == {:error, :unknown_status}
  end

  test "a lease end is the first day of its month in every accepted form" do
    for text <- ["03.2029", "3.2029", "2029-03", "03/2029", "31.03.2029", "2029-03-31"] do
      assert {:ok, %{unit_attrs: %{lease_end: ~D[2029-03-01]}}} = parse_lease_end(text)
    end
  end

  test "a cell that is not text is refused with the code of its field" do
    assert Row.parse(["Park", "A1", %{"a" => 1}, "Dostępne"], @all_columns) ==
             {:error, :invalid_area}

    assert Row.parse([["Park"], "A1", "100", "Dostępne"], @all_columns) ==
             {:error, :invalid_property}

    assert Row.parse(nil, @all_columns) == {:error, :invalid_unit}
  end

  test "a lease end in no accepted form, digits alone included, is refused" do
    for text <- ["13.2029", "marzec 2029", "2029-13", "0", "99999999", "2029", "46000", "47208.5"] do
      assert parse_lease_end(text) == {:error, :invalid_lease_end}
    end
  end

  test "a rent is read with a decimal comma or point within the rate limits" do
    assert {:ok, %{base_rent: rent}} = parse_rent("4,5")
    assert Decimal.equal?(rent, "4.5")
    assert {:ok, %{base_rent: rent}} = parse_rent("1000")
    assert Decimal.equal?(rent, "1000")

    for text <- ["0", "4,555", "1000,01", "abc", "-4"] do
      assert parse_rent(text) == {:error, :invalid_rent}
    end
  end

  test "a row without a Property name is refused first" do
    assert Row.parse(["", "A1", "", ""], @all_columns) == {:error, :missing_property}
  end

  test "a row of empty or whitespace cells is blank" do
    assert Row.blank?(["", " ", "\t"])
    assert Row.blank?([])
    refute Row.blank?(["", "x"])
  end

  defp parse_area(text), do: Row.parse(["Park", "", text, "Dostępne"], @all_columns)

  defp parse_status(text), do: Row.parse(["Park", "", "100", text], @all_columns)

  defp parse_lease_end(text),
    do: Row.parse(["Park", "", "100", "Wynajęte", "", text], @all_columns)

  defp parse_rent(text),
    do: Row.parse(["Park", "", "100", "Wynajęte", "", "", text], @all_columns)
end
