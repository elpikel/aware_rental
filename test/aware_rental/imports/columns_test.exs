defmodule AwareRental.Imports.ColumnsTest do
  use ExUnit.Case, async: true

  alias AwareRental.Imports.Columns

  test "the template header lists the import fields by their Polish labels" do
    assert Columns.template_header() == [
             "Nieruchomość",
             "Moduł",
             "Powierzchnia m2",
             "Status",
             "Najemca",
             "Koniec umowy",
             "Czynsz bazowy"
           ]
  end

  test "the template header is mapped back onto the import fields in order" do
    assert Columns.guess_mapping(Columns.template_header()) == %{
             0 => :property,
             1 => :unit_label,
             2 => :area_m2,
             3 => :status,
             4 => :tenant_name,
             5 => :lease_end,
             6 => :base_rent
           }
  end

  test "synonyms are recognised regardless of case, diacritics and punctuation" do
    assert Columns.guess_mapping([
             "PARK",
             " Nr. modułu ",
             "Pow. (m²)",
             "STATUS",
             "najemca:",
             "Do",
             "Stawka €"
           ]) == %{
             0 => :property,
             1 => :unit_label,
             2 => :area_m2,
             3 => :status,
             4 => :tenant_name,
             5 => :lease_end,
             6 => :base_rent
           }

    assert Columns.guess_mapping(["Obiekt", "Oznaczenie", "Powierzchnia", "Czynsz"]) == %{
             0 => :property,
             1 => :unit_label,
             2 => :area_m2,
             3 => :base_rent
           }
  end

  test "an unknown header, an empty one or a field already taken is left unmapped" do
    assert Columns.guess_mapping(["Nieruchomość", "Obiekt", "Uwagi", "", "Pow"]) == %{
             0 => :property,
             1 => nil,
             2 => nil,
             3 => nil,
             4 => :area_m2
           }
  end

  test "a field is read from its name and anything else is no field" do
    assert Columns.field_from_param("area_m2") == :area_m2
    assert Columns.field_from_param("property") == :property

    for param <- [
          "",
          "skip",
          "Property",
          "owner_id",
          "never_an_import_field_3b7",
          nil,
          ["property"],
          %{}
        ] do
      assert Columns.field_from_param(param) == nil
    end

    assert_raise ArgumentError, fn -> String.to_existing_atom("never_an_import_field_3b7") end
  end

  test "each field is read from the first column mapped to it and junk mappings are ignored" do
    assert Columns.field_columns(%{
             3 => :area_m2,
             0 => :property,
             1 => :area_m2,
             2 => nil,
             "4" => :status,
             5 => :owner_id
           }) == %{property: 0, area_m2: 1}
  end
end
