defmodule AwareRental.Properties.FilterTest do
  use ExUnit.Case, async: true

  alias AwareRental.Properties.Filter

  test "a Filter from no params covers all of Poland, any area and any date, sorted by match" do
    assert Filter.new(%{}) == %Filter{
             voivodeship: nil,
             area: nil,
             availability: nil,
             property_type: nil,
             clear_height: nil,
             cold_storage: false,
             heating: false,
             with_rent: false,
             sort: :match
           }
  end

  test "a Filter takes its Voivodeship from woj" do
    assert %Filter{voivodeship: :kujawsko_pomorskie} =
             Filter.new(%{"woj" => "kujawsko_pomorskie"})
  end

  test "a Filter takes its area from pow" do
    assert %Filter{area: :from_5000} = Filter.new(%{"pow" => "from_5000"})
  end

  test "a Filter takes its availability from termin" do
    assert %Filter{availability: :within_6_months} =
             Filter.new(%{"termin" => "within_6_months"})
  end

  test "a Filter takes its Property type from typ" do
    assert %Filter{property_type: :small_units} = Filter.new(%{"typ" => "small_units"})
  end

  test "a Filter takes its clear height from wys" do
    assert %Filter{clear_height: :from_10} = Filter.new(%{"wys" => "from_10"})
  end

  test "a Filter takes cold storage from chlodnia" do
    assert %Filter{cold_storage: true} = Filter.new(%{"chlodnia" => "true"})
  end

  test "a Filter takes heating from ogrzewanie" do
    assert %Filter{heating: true} = Filter.new(%{"ogrzewanie" => "true"})
  end

  test "a Filter takes only-with-rent from czynsz" do
    assert %Filter{with_rent: true} = Filter.new(%{"czynsz" => "true"})
  end

  test "a Filter takes its sort order from sort" do
    assert %Filter{sort: :rent} = Filter.new(%{"sort" => "rent"})
  end

  test "a Filter leaves each filter with an unknown value at its default" do
    assert Filter.new(%{
             "woj" => "bawaria",
             "pow" => "from_1",
             "termin" => "yesterday",
             "typ" => "castle",
             "wys" => "from_100",
             "chlodnia" => "maybe",
             "ogrzewanie" => ["true"],
             "czynsz" => "",
             "sort" => ""
           }) == %Filter{}
  end

  test "a Filter keeps the known values next to an unknown one" do
    assert Filter.new(%{"woj" => "bawaria", "pow" => "from_2000"}) == %Filter{area: :from_2000}
  end

  test "a Filter ignores unknown params, including field names" do
    assert Filter.new(%{"page" => "2", "voivodeship" => "slaskie"}) == %Filter{}
  end

  test "the default Filter gives no params" do
    assert Filter.to_params(%Filter{}) == %{}
  end

  test "a Filter gives its non-default values as params" do
    filter = %Filter{
      voivodeship: :slaskie,
      area: :small_units,
      availability: :now,
      property_type: :big_box,
      clear_height: :from_12,
      cold_storage: true,
      heating: true,
      with_rent: true,
      sort: :date
    }

    assert Filter.to_params(filter) == %{
             "woj" => "slaskie",
             "pow" => "small_units",
             "termin" => "now",
             "typ" => "big_box",
             "wys" => "from_12",
             "chlodnia" => "true",
             "ogrzewanie" => "true",
             "czynsz" => "true",
             "sort" => "date"
           }
  end

  test "a Filter survives the round trip through its params" do
    filter = %Filter{voivodeship: :mazowieckie, clear_height: :from_8, heating: true, sort: :area}

    assert filter |> Filter.to_params() |> Filter.new() == filter
  end

  test "a Filter with only simple filters and a sort order is not advanced" do
    filter = %Filter{voivodeship: :slaskie, area: :from_2000, availability: :now, sort: :rent}

    refute Filter.advanced?(filter)
  end

  test "a Filter is advanced when any advanced filter is set" do
    filters = [
      %Filter{property_type: :urban_logistics},
      %Filter{clear_height: :from_8},
      %Filter{cold_storage: true},
      %Filter{heating: true},
      %Filter{with_rent: true}
    ]

    assert Enum.map(filters, &Filter.advanced?/1) == [true, true, true, true, true]
  end

  test "a Filter's form shows the Filter's values under the filter name" do
    form =
      %Filter{voivodeship: :slaskie, heating: true}
      |> Filter.changeset(%{})
      |> Phoenix.Component.to_form()

    assert form.name == "filter"
    assert form[:voivodeship].value == :slaskie
    assert form[:heating].value == true
  end

  test "a Filter is built from submitted form values" do
    form_params = %{
      "voivodeship" => "pomorskie",
      "area" => "from_10000",
      "availability" => "within_12_months",
      "property_type" => "light_production",
      "clear_height" => "from_8",
      "cold_storage" => "true",
      "heating" => "false",
      "with_rent" => "true",
      "sort" => "area"
    }

    assert Filter.from_form(form_params) == %Filter{
             voivodeship: :pomorskie,
             area: :from_10000,
             availability: :within_12_months,
             property_type: :light_production,
             clear_height: :from_8,
             cold_storage: true,
             heating: false,
             with_rent: true,
             sort: :area
           }
  end

  test "a Filter from a form with empty choices keeps the defaults" do
    form_params = %{
      "voivodeship" => "",
      "area" => "",
      "availability" => "",
      "property_type" => "",
      "clear_height" => "",
      "cold_storage" => "false",
      "heating" => "false",
      "with_rent" => "false",
      "sort" => ""
    }

    assert Filter.from_form(form_params) == %Filter{}
  end

  test "a Filter falls back to the defaults for nil values, from params and from a form" do
    nil_params = %{"sort" => nil, "chlodnia" => nil, "ogrzewanie" => nil, "czynsz" => nil}

    nil_form_params = %{
      "sort" => nil,
      "cold_storage" => nil,
      "heating" => nil,
      "with_rent" => nil
    }

    assert Filter.new(nil_params) == %Filter{}
    assert Filter.from_form(nil_form_params) == %Filter{}
  end

  test "each area filter gives its minimum area, and small units or no area give none" do
    assert Filter.minimum_area_m2(%Filter{area: :from_2000}) == 2_000
    assert Filter.minimum_area_m2(%Filter{area: :from_5000}) == 5_000
    assert Filter.minimum_area_m2(%Filter{area: :from_10000}) == 10_000
    assert Filter.minimum_area_m2(%Filter{area: :small_units}) == nil
    assert Filter.minimum_area_m2(%Filter{area: nil}) == nil
  end

  test "each clear height filter gives its minimum clear height, and no clear height gives none" do
    assert Filter.minimum_clear_height_m(%Filter{clear_height: :from_8}) == 8
    assert Filter.minimum_clear_height_m(%Filter{clear_height: :from_10}) == 10
    assert Filter.minimum_clear_height_m(%Filter{clear_height: :from_12}) == 12
    assert Filter.minimum_clear_height_m(%Filter{clear_height: nil}) == nil
  end

  test "each availability filter gives its move-in date, and no availability means from now" do
    assert Filter.move_in(%Filter{availability: :now}) == :now
    assert Filter.move_in(%Filter{availability: :within_6_months}) == :within_6_months
    assert Filter.move_in(%Filter{availability: :within_12_months}) == :within_12_months
    assert Filter.move_in(%Filter{availability: nil}) == :now
  end

  test "an availability within months gives how many months ahead, and from now or none gives none" do
    assert Filter.months_ahead(%Filter{availability: :within_6_months}) == 6
    assert Filter.months_ahead(%Filter{availability: :within_12_months}) == 12
    assert Filter.months_ahead(%Filter{availability: :now}) == nil
    assert Filter.months_ahead(%Filter{availability: nil}) == nil
  end

  test "a filter is only a Voivodeship when the Voivodeship is its one choice, the sort order included" do
    assert Filter.only_voivodeship?(%Filter{voivodeship: :slaskie})
    refute Filter.only_voivodeship?(%Filter{})
    refute Filter.only_voivodeship?(%Filter{voivodeship: :slaskie, area: :from_2000})
    refute Filter.only_voivodeship?(%Filter{voivodeship: :slaskie, sort: :rent})
    refute Filter.only_voivodeship?(%Filter{voivodeship: :slaskie, heating: true})
  end

  test "two filters have the same matches when they differ in the sort order only" do
    assert Filter.same_matches?(%Filter{voivodeship: :slaskie}, %Filter{voivodeship: :slaskie})

    assert Filter.same_matches?(
             %Filter{voivodeship: :slaskie, sort: :match},
             %Filter{voivodeship: :slaskie, sort: :rent}
           )

    refute Filter.same_matches?(%Filter{voivodeship: :slaskie}, %Filter{})
    refute Filter.same_matches?(%Filter{heating: true, sort: :area}, %Filter{sort: :area})
  end
end
