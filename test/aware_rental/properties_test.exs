defmodule AwareRental.PropertiesTest do
  use AwareRental.DataCase, async: true

  alias AwareRental.AccountsFixtures
  alias AwareRental.Owners.Owner
  alias AwareRental.PhotoFixtures
  alias AwareRental.Properties
  alias AwareRental.Properties.Building
  alias AwareRental.Properties.Distance
  alias AwareRental.Properties.Filter
  alias AwareRental.Properties.MapArea
  alias AwareRental.Properties.Photo
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.PropertiesFixtures
  alias AwareRental.Storage

  @today ~D[2026-12-05]

  test "Properties are listed in the fixed Voivodeship order, then by name" do
    in_mazowieckie_b =
      PropertiesFixtures.property_fixture(%{voivodeship: :mazowieckie, name: "B"})

    in_lodzkie = PropertiesFixtures.property_fixture(%{voivodeship: :lodzkie, name: "A"})
    in_slaskie = PropertiesFixtures.property_fixture(%{voivodeship: :slaskie, name: "A"})
    in_lubuskie = PropertiesFixtures.property_fixture(%{voivodeship: :lubuskie, name: "A"})

    in_mazowieckie_c =
      PropertiesFixtures.property_fixture(%{voivodeship: :mazowieckie, name: "C"})

    in_lubelskie = PropertiesFixtures.property_fixture(%{voivodeship: :lubelskie, name: "A"})

    in_dolnoslaskie =
      PropertiesFixtures.property_fixture(%{voivodeship: :dolnoslaskie, name: "Z"})

    assert Enum.map(Properties.list_properties(%Filter{}, %{limit: 100, offset: 0}), & &1.id) == [
             in_dolnoslaskie.id,
             in_lubelskie.id,
             in_lubuskie.id,
             in_lodzkie.id,
             in_mazowieckie_b.id,
             in_mazowieckie_c.id,
             in_slaskie.id
           ]
  end

  test "listed Properties come with their Voivodeship" do
    property = PropertiesFixtures.property_fixture(%{voivodeship: :lodzkie})

    assert [%Property{id: listed_id, voivodeship: :lodzkie}] =
             Properties.list_properties(%Filter{}, %{limit: 100, offset: 0})

    assert listed_id == property.id
  end

  test "the Voivodeship filter lists only that Voivodeship's Properties" do
    PropertiesFixtures.property_fixture(%{name: "Park Pruszków", voivodeship: :mazowieckie})
    PropertiesFixtures.property_fixture(%{name: "Park Bytom", voivodeship: :slaskie})

    assert listed_names(%Filter{voivodeship: :slaskie}) == ["Park Bytom"]
  end

  test "the area filter lists Properties with at least that much available area" do
    PropertiesFixtures.property_fixture(%{name: "Small", available_area_m2: 2_380})
    PropertiesFixtures.property_fixture(%{name: "Large", available_area_m2: 12_000})

    assert listed_names(%Filter{area: :from_5000}) == ["Large"]
  end

  test "the area filter falls back to the total area when no available area is given" do
    PropertiesFixtures.property_fixture(%{
      name: "Poznań West Gate",
      available_area_m2: nil,
      total_area_m2: 59_600
    })

    assert listed_names(%Filter{area: :from_10000}) == ["Poznań West Gate"]
  end

  test "the small Units filter lists Properties whose smallest Unit is at most 2 000 m²" do
    PropertiesFixtures.property_fixture(%{name: "Modules", smallest_unit_m2: 1_000})
    PropertiesFixtures.property_fixture(%{name: "No modules", smallest_unit_m2: nil})

    assert listed_names(%Filter{area: :small_units}) == ["Modules"]
  end

  test "the available-now filter lists only available Properties" do
    PropertiesFixtures.property_fixture(%{name: "Ready", status: :available})

    PropertiesFixtures.property_fixture(%{
      name: "Building",
      status: :under_construction,
      completion_date: ~D[2027-01-05]
    })

    assert listed_names(%Filter{availability: :now}) == ["Ready"]
  end

  test "the within-6-months filter lists available Properties and those completing within 6 months" do
    timeline_properties_fixture()

    assert listed_names(%Filter{availability: :within_6_months}) == ["In 4 months", "Ready"]
  end

  test "the within-6-months filter includes a completion exactly 6 months ahead and excludes the day after" do
    PropertiesFixtures.property_fixture(%{
      name: "On the boundary",
      status: :under_construction,
      completion_date: ~D[2027-06-05]
    })

    PropertiesFixtures.property_fixture(%{
      name: "A day too late",
      status: :under_construction,
      completion_date: ~D[2027-06-06]
    })

    assert listed_names(%Filter{availability: :within_6_months}) == ["On the boundary"]
  end

  test "the within-12-months filter lists available Properties and those completing within 12 months" do
    timeline_properties_fixture()

    assert listed_names(%Filter{availability: :within_12_months}) == [
             "In 10 months",
             "In 4 months",
             "Ready"
           ]
  end

  test "the any-time filter lists Properties of all three statuses" do
    timeline_properties_fixture()

    assert listed_names(%Filter{availability: nil}) == [
             "In 10 months",
             "In 4 months",
             "Planned",
             "Ready"
           ]
  end

  test "the Property type filter lists only Properties of that type" do
    PropertiesFixtures.property_fixture(%{name: "Big box", property_type: :big_box})
    PropertiesFixtures.property_fixture(%{name: "SBU", property_type: :small_units})

    assert listed_names(%Filter{property_type: :small_units}) == ["SBU"]
  end

  test "the clear height filter lists Properties at least that high" do
    PropertiesFixtures.property_fixture(%{name: "8 m", clear_height_m: "8"})
    PropertiesFixtures.property_fixture(%{name: "12 m", clear_height_m: "12"})
    PropertiesFixtures.property_fixture(%{name: "Unknown height", clear_height_m: nil})

    assert listed_names(%Filter{clear_height: :from_10}) == ["12 m"]
  end

  test "the cold storage filter lists only Properties with cold storage" do
    PropertiesFixtures.property_fixture(%{name: "Cold", cold_storage: true})
    PropertiesFixtures.property_fixture(%{name: "Dry", cold_storage: false})

    assert listed_names(%Filter{cold_storage: true}) == ["Cold"]
  end

  test "the heating filter lists only heated Properties" do
    PropertiesFixtures.property_fixture(%{name: "Heated", heating: true})
    PropertiesFixtures.property_fixture(%{name: "Unheated", heating: false})

    assert listed_names(%Filter{heating: true}) == ["Heated"]
  end

  test "the only-with-rent filter lists only Properties with a base rent" do
    PropertiesFixtures.property_fixture(%{name: "Priced", base_rent_eur_m2: "4.50"})
    PropertiesFixtures.property_fixture(%{name: "Unpriced", base_rent_eur_m2: nil})

    assert listed_names(%Filter{with_rent: true}) == ["Priced"]
  end

  test "filters combine so only Properties meeting all of them are listed" do
    PropertiesFixtures.property_fixture(%{
      name: "Heated in Silesia",
      voivodeship: :slaskie,
      heating: true
    })

    PropertiesFixtures.property_fixture(%{
      name: "Cold in Silesia",
      voivodeship: :slaskie,
      heating: false
    })

    PropertiesFixtures.property_fixture(%{
      name: "Heated in Masovia",
      voivodeship: :mazowieckie,
      heating: true
    })

    assert listed_names(%Filter{voivodeship: :slaskie, heating: true}) == ["Heated in Silesia"]
  end

  test "sorting by rent lists the lowest rent first and Properties without a rent last" do
    PropertiesFixtures.property_fixture(%{name: "A no rent", base_rent_eur_m2: nil})
    PropertiesFixtures.property_fixture(%{name: "B 4.50", base_rent_eur_m2: "4.50"})
    PropertiesFixtures.property_fixture(%{name: "C 3.90", base_rent_eur_m2: "3.90"})

    assert listed_names(%Filter{sort: :rent}) == ["C 3.90", "B 4.50", "A no rent"]
  end

  test "sorting by area lists the largest first, using the total area when no available area is given" do
    PropertiesFixtures.property_fixture(%{name: "A 2 000", available_area_m2: 2_000})
    PropertiesFixtures.property_fixture(%{name: "B 9 000", available_area_m2: 9_000})

    PropertiesFixtures.property_fixture(%{
      name: "C 5 000 total",
      available_area_m2: nil,
      total_area_m2: 5_000
    })

    assert listed_names(%Filter{sort: :area}) == ["B 9 000", "C 5 000 total", "A 2 000"]
  end

  test "sorting by date lists available Properties first, then by completion date, undated last" do
    timeline_properties_fixture()

    assert listed_names(%Filter{sort: :date}) == [
             "Ready",
             "In 4 months",
             "In 10 months",
             "Planned"
           ]
  end

  test "a Property is created with its name, town, Voivodeship, status and areas" do
    owner = PropertiesFixtures.owner_fixture()

    assert {:ok, property} =
             Properties.create_published_property(owner, %{
               name: "Park Gdańsk",
               town: "Gdańsk",
               voivodeship: :pomorskie,
               status: :under_construction,
               total_area_m2: 24_000,
               available_area_m2: 8_000,
               latitude: 54.35,
               longitude: 18.65
             })

    assert %Property{
             name: "Park Gdańsk",
             town: "Gdańsk",
             voivodeship: :pomorskie,
             status: :under_construction,
             total_area_m2: 24_000,
             available_area_m2: 8_000
           } = property

    assert property.owner_id == owner.id
  end

  test "a Property is created with its search fields" do
    owner = PropertiesFixtures.owner_fixture()

    assert {:ok, property} =
             Properties.create_published_property(owner, %{
               name: "Park Wrocław",
               town: "Wrocław",
               voivodeship: :dolnoslaskie,
               status: :under_construction,
               total_area_m2: 30_000,
               latitude: 51.1,
               longitude: 17.0,
               smallest_unit_m2: 1_500,
               completion_date: ~D[2027-06-30],
               property_type: :light_production,
               clear_height_m: "12.5",
               cold_storage: true,
               heating: true,
               base_rent_eur_m2: "4.25"
             })

    assert %Property{
             smallest_unit_m2: 1_500,
             completion_date: ~D[2027-06-30],
             property_type: :light_production,
             cold_storage: true,
             heating: true
           } = property

    assert Decimal.equal?(property.clear_height_m, "12.5")
    assert Decimal.equal?(property.base_rent_eur_m2, "4.25")
  end

  test "a Property has no cold storage and no heating unless stated" do
    property = PropertiesFixtures.property_fixture()

    assert %Property{cold_storage: false, heating: false} = property
  end

  test "a Property's available area may be absent" do
    property = PropertiesFixtures.property_fixture(%{available_area_m2: nil})

    assert [%Property{id: id, available_area_m2: nil}] =
             Properties.list_properties(%Filter{}, %{limit: 100, offset: 0})

    assert id == property.id
  end

  test "a Property needs a positive total area" do
    assert {:error, changeset} = create_published_property(%{total_area_m2: 0})

    assert %{total_area_m2: ["Podaj powierzchnię większą od zera"]} = errors_on(changeset)
  end

  test "a Property's available area cannot be negative" do
    assert {:error, changeset} = create_published_property(%{available_area_m2: -1})

    assert %{available_area_m2: ["Podaj powierzchnię nie mniejszą od zera"]} =
             errors_on(changeset)
  end

  test "a Property's latitude must lie within Poland, 48.5 to 55.5" do
    for latitude <- [48.49, 55.51, 90.5, -10.0] do
      assert {:error, changeset} = create_published_property(%{latitude: latitude})
      assert errors_on(changeset) == %{latitude: ["Wskaż miejsce w Polsce."]}
    end

    for latitude <- [48.5, 55.5] do
      assert {:ok, %Property{latitude: ^latitude}} =
               create_published_property(%{latitude: latitude})
    end
  end

  test "a Property's longitude must lie within Poland, 13.5 to 24.5" do
    for longitude <- [13.49, 24.51, -180.5, 30.52] do
      assert {:error, changeset} = create_published_property(%{longitude: longitude})
      assert errors_on(changeset) == %{longitude: ["Wskaż miejsce w Polsce."]}
    end

    for longitude <- [13.5, 24.5] do
      assert {:ok, %Property{longitude: ^longitude}} =
               create_published_property(%{longitude: longitude})
    end
  end

  test "a draft cannot be given a location outside Poland either" do
    scope = AccountsFixtures.scope_fixture()

    assert {:error, changeset} =
             Properties.save_draft(scope, %{
               "name" => "Park",
               "latitude" => "50.45",
               "longitude" => "30.52"
             })

    assert errors_on(changeset) == %{longitude: ["Wskaż miejsce w Polsce."]}
  end

  test "a Property needs a name, town, Voivodeship, status, total area and coordinates" do
    owner = PropertiesFixtures.owner_fixture()

    assert {:error, changeset} = Properties.create_published_property(owner, %{})

    assert errors_on(changeset) == %{
             name: ["Uzupełnij to pole"],
             town: ["Uzupełnij to pole"],
             voivodeship: ["Uzupełnij to pole"],
             status: ["Uzupełnij to pole"],
             total_area_m2: ["Uzupełnij to pole"],
             latitude: ["Wskaż położenie na mapie"],
             longitude: ["Wskaż położenie na mapie"]
           }
  end

  test "a Property rejects an unknown Voivodeship" do
    assert {:error, changeset} = create_published_property(%{voivodeship: "bawaria"})

    assert errors_on(changeset) == %{voivodeship: ["Nieprawidłowa wartość"]}
  end

  test "a Property rejects an unknown status" do
    assert {:error, changeset} = create_published_property(%{status: "sold"})

    assert %{status: ["Nieprawidłowa wartość"]} = errors_on(changeset)
  end

  test "a Property's smallest Unit must be positive" do
    assert {:error, changeset} = create_published_property(%{smallest_unit_m2: 0})

    assert errors_on(changeset) == %{smallest_unit_m2: ["Podaj powierzchnię większą od zera"]}
  end

  test "a Property's clear height must be positive" do
    assert {:error, changeset} = create_published_property(%{clear_height_m: "0"})

    assert errors_on(changeset) == %{clear_height_m: ["Podaj wartość większą od zera"]}
  end

  test "a Property's base rent must be a positive number" do
    assert {:error, changeset} = create_published_property(%{base_rent_eur_m2: "-0.01"})
    assert errors_on(changeset) == %{base_rent_eur_m2: ["Podaj stawkę liczbą, np. 4,50"]}

    assert {:error, changeset} = create_published_property(%{base_rent_eur_m2: "0"})
    assert errors_on(changeset) == %{base_rent_eur_m2: ["Podaj stawkę większą od zera"]}
  end

  test "a Property rejects an unknown type" do
    assert {:error, changeset} = create_published_property(%{property_type: "castle"})

    assert errors_on(changeset) == %{property_type: ["Nieprawidłowa wartość"]}
  end

  test "a Property is created with its descriptive fields" do
    owner = PropertiesFixtures.owner_fixture()

    assert {:ok, property} =
             Properties.create_published_property(owner, %{
               name: "Park Pruszków",
               town: "Pruszków",
               voivodeship: :mazowieckie,
               status: :available,
               total_area_m2: 46_751,
               latitude: 52.17,
               longitude: 20.81,
               address: "ul. Żytnia 67, Pruszków",
               description: "Dwa budynki klasy A.",
               office_area_m2: 173,
               column_grid: "12 × 22,5 m",
               floor_load_t_m2: "5",
               fire_protection: "Tryskacze ESFR",
               loading: "Doki",
               lighting: "LED",
               certificate: "BREEAM Excellent",
               food_grade: true,
               service_charge_pln_m2: "6.20",
               min_lease: :years_3
             })

    assert %Property{
             address: "ul. Żytnia 67, Pruszków",
             description: "Dwa budynki klasy A.",
             office_area_m2: 173,
             column_grid: "12 × 22,5 m",
             fire_protection: "Tryskacze ESFR",
             loading: "Doki",
             lighting: "LED",
             certificate: "BREEAM Excellent",
             food_grade: true,
             min_lease: :years_3,
             availability_confirmed_on: nil
           } = property

    assert Decimal.equal?(property.floor_load_t_m2, "5")
    assert Decimal.equal?(property.service_charge_pln_m2, "6.20")
  end

  test "a Property is not food grade unless stated" do
    property = PropertiesFixtures.property_fixture()

    assert property.food_grade == false
  end

  test "the availability confirmation date is not taken from the attributes" do
    {:ok, property} = create_published_property(%{availability_confirmed_on: ~D[2026-11-28]})

    assert property.availability_confirmed_on == nil
  end

  test "a Property's office area cannot be negative" do
    assert {:error, changeset} = create_published_property(%{office_area_m2: -1})

    assert errors_on(changeset) == %{office_area_m2: ["Podaj powierzchnię nie mniejszą od zera"]}
  end

  test "a Property's floor load must be positive" do
    assert {:error, changeset} = create_published_property(%{floor_load_t_m2: "0"})

    assert errors_on(changeset) == %{floor_load_t_m2: ["Podaj wartość większą od zera"]}
  end

  test "a Property's service charge cannot be negative" do
    assert {:error, changeset} = create_published_property(%{service_charge_pln_m2: "-0.01"})
    assert errors_on(changeset) == %{service_charge_pln_m2: ["Podaj stawkę liczbą, np. 4,50"]}

    assert {:error, changeset} =
             create_published_property(%{service_charge_pln_m2: Decimal.new("-0.01")})

    assert errors_on(changeset) == %{service_charge_pln_m2: ["Podaj stawkę nie mniejszą od zera"]}
  end

  test "a Property rejects an unknown shortest lease" do
    assert {:error, changeset} = create_published_property(%{min_lease: "forever"})

    assert errors_on(changeset) == %{min_lease: ["Nieprawidłowa wartość"]}
  end

  test "a published Property's id and name are found for its address; a draft, an unknown or an unstorable id are not" do
    property = PropertiesFixtures.property_fixture(%{name: "Park Pruszków"})
    draft = PropertiesFixtures.draft_property_fixture()

    assert %Property{id: id, name: "Park Pruszków"} =
             Properties.get_property_for_path(property.id)

    assert id == property.id
    assert Properties.get_property_for_path(draft.id) == nil
    assert Properties.get_property_for_path(property.id + 1000) == nil
    assert Properties.get_property_for_path(99_999_999_999_999_999_999) == nil
  end

  test "the sitemap entries are the published Properties' ids, names and change times, most recently changed first, up to the limit" do
    older = PropertiesFixtures.property_fixture(%{name: "Starszy"})
    newest = PropertiesFixtures.property_fixture(%{name: "Najnowszy"})
    oldest = PropertiesFixtures.property_fixture(%{name: "Najstarszy"})
    PropertiesFixtures.draft_property_fixture()

    for change <- [
          %{property: older, updated_at: ~U[2026-11-02 10:00:00Z]},
          %{property: newest, updated_at: ~U[2026-11-03 10:00:00Z]},
          %{property: oldest, updated_at: ~U[2026-11-01 10:00:00Z]}
        ] do
      change.property |> Ecto.Changeset.change(updated_at: change.updated_at) |> Repo.update!()
    end

    assert Enum.map(Properties.list_sitemap_entries(10), &Map.take(&1, [:id, :name, :updated_at])) ==
             [
               %{id: newest.id, name: "Najnowszy", updated_at: ~U[2026-11-03 10:00:00Z]},
               %{id: older.id, name: "Starszy", updated_at: ~U[2026-11-02 10:00:00Z]},
               %{id: oldest.id, name: "Najstarszy", updated_at: ~U[2026-11-01 10:00:00Z]}
             ]

    assert Enum.map(Properties.list_sitemap_entries(2), & &1.id) == [newest.id, older.id]
  end

  test "get_property! returns the Property with its Owner by integer or string id" do
    owner = PropertiesFixtures.owner_fixture(%{name: "Panattoni"})
    property = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Pruszków"})

    assert %Property{name: "Park Pruszków", owner: %Owner{name: "Panattoni"}} =
             Properties.get_property!(property.id)

    assert %Property{name: "Park Pruszków"} =
             Properties.get_property!(Integer.to_string(property.id))
  end

  test "get_property! raises for an unknown id" do
    property = PropertiesFixtures.property_fixture()

    assert_raise Ecto.NoResultsError, fn -> Properties.get_property!(property.id + 1000) end
  end

  test "get_property! raises a not-found error for a malformed id" do
    assert_raise Ecto.NoResultsError, fn -> Properties.get_property!("abc") end
  end

  test "get_property! raises a not-found error for an id beyond the bigint range" do
    assert_raise Ecto.NoResultsError, fn ->
      Properties.get_property!("99999999999999999999")
    end

    assert_raise Ecto.NoResultsError, fn ->
      Properties.get_property!("-99999999999999999999")
    end
  end

  test "an Owner's Properties with Units are listed first, then by name, with their Units, and no other Owner's" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    lublin = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Lublin"})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Kraków"})
    PropertiesFixtures.property_fixture(%{name: "Park Innego Właściciela"})

    second =
      Repo.insert!(%Unit{property_id: lublin.id, area_m2: 2_000, status: :leased, position: 2})

    first =
      Repo.insert!(%Unit{property_id: lublin.id, area_m2: 1_000, status: :leased, position: 1})

    properties = Properties.list_owner_properties(scope)

    assert Enum.map(properties, & &1.name) == ["Park Lublin", "Park Kraków"]
    assert [%Property{units: units}, %Property{units: []}] = properties
    assert Enum.map(units, & &1.id) == [first.id, second.id]
  end

  test "an Owner's Properties without Units, drafts among them, follow the ones with Units by name" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    plain_d = PropertiesFixtures.property_fixture(%{owner: owner, name: "D"})
    with_units_c = PropertiesFixtures.property_fixture(%{owner: owner, name: "C"})
    draft_b = PropertiesFixtures.draft_property_fixture(%{owner: owner, name: "B"})
    plain_a = PropertiesFixtures.property_fixture(%{owner: owner, name: "A"})
    with_units_e = PropertiesFixtures.property_fixture(%{owner: owner, name: "E"})
    PropertiesFixtures.unit_fixture(%{property: with_units_c})
    PropertiesFixtures.unit_fixture(%{property: with_units_e})
    PropertiesFixtures.unit_fixture(%{property: with_units_e})

    assert scope |> Properties.list_owner_properties() |> Enum.map(& &1.id) == [
             with_units_c.id,
             with_units_e.id,
             plain_a.id,
             draft_b.id,
             plain_d.id
           ]
  end

  test "an Owner's Properties come a page at a time in the same order, and the count covers drafts but no other Owner's" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    plain_b = PropertiesFixtures.property_fixture(%{owner: owner, name: "B"})
    draft_a = PropertiesFixtures.draft_property_fixture(%{owner: owner, name: "A"})
    with_units = PropertiesFixtures.property_fixture(%{owner: owner, name: "C"})
    PropertiesFixtures.unit_fixture(%{property: with_units})
    PropertiesFixtures.property_fixture(%{name: "Obcy"})

    first = Properties.list_owner_properties(scope, %{limit: 2, except_ids: []})

    rest =
      Properties.list_owner_properties(scope, %{limit: 2, except_ids: Enum.map(first, & &1.id)})

    assert Enum.map(first ++ rest, & &1.id) == [with_units.id, draft_a.id, plain_b.id]
    assert [%Property{units: [_unit]} | _properties] = first
    assert Properties.count_owner_properties(scope) == 3
  end

  test "an Owner gets their own Property with its Units by id" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Lublin"})
    unit = PropertiesFixtures.unit_fixture(%{property: property})

    assert %Property{name: "Park Lublin", units: [%Unit{id: unit_id}]} =
             Properties.get_owner_property!(scope, Integer.to_string(property.id))

    assert unit_id == unit.id
  end

  test "another Owner's, an unknown or a malformed Property id is not found for an Owner" do
    scope = AccountsFixtures.scope_fixture()
    foreign = PropertiesFixtures.property_fixture()

    for property_id <- [foreign.id, foreign.id + 1000, "abc", "99999999999999999999", nil] do
      assert_raise Ecto.NoResultsError, fn ->
        Properties.get_owner_property!(scope, property_id)
      end
    end
  end

  test "the Owner summary counts the Owner's Properties, available area and views only" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})

    first =
      PropertiesFixtures.property_fixture(%{owner: owner, available_area_m2: 2_380})

    PropertiesFixtures.property_fixture(%{owner: owner, available_area_m2: 7_275})

    PropertiesFixtures.property_fixture(%{
      owner: owner,
      status: :planned,
      available_area_m2: nil
    })

    foreign =
      PropertiesFixtures.property_fixture(%{total_area_m2: 60_000, available_area_m2: 50_000})

    Properties.record_view(first)
    Properties.record_view(first)
    Properties.record_view(foreign)

    assert Properties.owner_summary(scope) == %{
             properties: 3,
             available_m2: 9_655,
             views: 2,
             without_rent: 3
           }
  end

  test "the Owner summary counts the Owner's Properties without a base rent" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    PropertiesFixtures.property_fixture(%{owner: owner, base_rent_eur_m2: "4.50"})
    PropertiesFixtures.property_fixture(%{owner: owner})
    PropertiesFixtures.property_fixture()

    assert Properties.owner_summary(scope).without_rent == 1
  end

  test "the Owner summary of an Owner without Properties is all zeros" do
    PropertiesFixtures.property_fixture()

    assert Properties.owner_summary(AccountsFixtures.scope_fixture()) ==
             %{properties: 0, available_m2: 0, views: 0, without_rent: 0}
  end

  test "confirming availability stores the given day on the Owner's Property" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    assert {:ok, %Property{availability_confirmed_on: ~D[2026-11-28]}} =
             Properties.confirm_availability(scope, property.id, ~D[2026-11-28])

    assert Properties.get_property!(property.id).availability_confirmed_on == ~D[2026-11-28]
  end

  test "confirming availability without a day stores today" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    {:ok, _property} = Properties.confirm_availability(scope, property.id)

    assert Properties.get_property!(property.id).availability_confirmed_on == Date.utc_today()
  end

  test "confirming availability of a Property under construction or planned is refused and changes nothing" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})

    for status <- [:under_construction, :planned] do
      property = PropertiesFixtures.property_fixture(%{owner: owner, status: status})

      assert Properties.confirm_availability(scope, property.id, @today) ==
               {:error, :not_available}

      assert Repo.reload!(property).availability_confirmed_on == nil
    end
  end

  test "confirming another Owner's Property is not found and changes nothing" do
    scope = AccountsFixtures.scope_fixture()
    foreign = PropertiesFixtures.property_fixture()

    assert_raise Ecto.NoResultsError, fn ->
      Properties.confirm_availability(scope, foreign.id, @today)
    end

    assert Properties.get_property!(foreign.id).availability_confirmed_on == nil
  end

  test "a completion date is stored for the Owner's Property under construction or planned" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    completion_date = Date.shift(Date.utc_today(), month: 6)

    for status <- [:under_construction, :planned] do
      property = PropertiesFixtures.property_fixture(%{owner: owner, status: status})

      assert {:ok, %Property{completion_date: ^completion_date}} =
               Properties.set_completion_date(scope, property.id, %{
                 "completion_date" => Date.to_iso8601(completion_date)
               })

      assert Properties.get_property!(property.id).completion_date == completion_date
    end
  end

  test "a completion date may be today" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner, status: :planned})

    assert {:ok, %Property{}} =
             Properties.set_completion_date(scope, property.id, %{
               "completion_date" => Date.utc_today()
             })
  end

  test "an available Property gets no completion date" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner, status: :available})

    assert {:error, changeset} =
             Properties.set_completion_date(scope, property.id, %{
               "completion_date" => Date.shift(Date.utc_today(), month: 6)
             })

    assert errors_on(changeset) == %{
             completion_date: [
               "Termin oddania ustawisz tylko dla obiektu w budowie lub planowanego"
             ]
           }

    assert Properties.get_property!(property.id).completion_date == nil
  end

  test "a completion date in the past, missing or malformed is refused" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner, status: :planned})
    yesterday = Date.shift(Date.utc_today(), day: -1)

    for {completion_date, message} <- [
          {yesterday, "Termin oddania nie może być w przeszłości"},
          {"", "Uzupełnij to pole"},
          {"2027-13-40", "Nieprawidłowa wartość"}
        ] do
      assert {:error, changeset} =
               Properties.set_completion_date(scope, property.id, %{
                 "completion_date" => completion_date
               })

      assert errors_on(changeset) == %{completion_date: [message]}
    end

    assert Properties.get_property!(property.id).completion_date == nil
  end

  test "setting another Owner's completion date is not found and changes nothing" do
    scope = AccountsFixtures.scope_fixture()
    foreign = PropertiesFixtures.property_fixture(%{status: :planned})

    assert_raise Ecto.NoResultsError, fn ->
      Properties.set_completion_date(scope, foreign.id, %{
        "completion_date" => Date.shift(Date.utc_today(), month: 6)
      })
    end

    assert Properties.get_property!(foreign.id).completion_date == nil
  end

  test "availability confirmed 14 days ago is not stale and 15 days ago is" do
    assert Properties.availability_staleness(
             %Property{availability_confirmed_on: ~D[2026-11-21]},
             @today
           ) == %{stale?: false, days: 14}

    assert Properties.availability_staleness(
             %Property{availability_confirmed_on: ~D[2026-11-20]},
             @today
           ) == %{stale?: true, days: 15}

    assert Properties.availability_staleness(%Property{availability_confirmed_on: @today}, @today) ==
             %{stale?: false, days: 0}
  end

  test "availability never confirmed is stale without a number of days" do
    assert Properties.availability_staleness(%Property{availability_confirmed_on: nil}, @today) ==
             %{stale?: true, days: nil}
  end

  test "recording a view raises the Property's view count by one each time" do
    property = PropertiesFixtures.property_fixture()
    other = PropertiesFixtures.property_fixture()

    assert Properties.record_view(property) == :ok
    Properties.record_view(property)

    assert Repo.reload!(property).views_count == 2
    assert Repo.reload!(other).views_count == 0
  end

  test "a Unit is added to the Owner's Property with its area, status, tenant and lease end month" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    assert {:ok, unit} =
             Properties.create_unit(scope, property.id, %{
               "label" => " A1 ",
               "area_m2" => "18900",
               "status" => "leased",
               "tenant_name" => " Najemca A, logistyka ",
               "lease_end" => "2029-03"
             })

    assert %Unit{
             label: "A1",
             area_m2: 18_900,
             status: :leased,
             tenant_name: "Najemca A, logistyka",
             lease_end: ~D[2029-03-01],
             position: 0
           } = Repo.reload!(unit)

    assert unit.property_id == property.id
  end

  test "a Unit's position is not taken from the attributes" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    unit = PropertiesFixtures.unit_fixture(%{property: property})

    assert {:ok, created} =
             Properties.create_unit(scope, property.id, %{
               "area_m2" => "1000",
               "status" => "available",
               "position" => "99999999999"
             })

    assert {:ok, _updated} =
             Properties.update_unit(scope, unit.id, %{"position" => "99999999999"})

    assert Repo.reload!(created).position == 0
    assert Repo.reload!(unit).position == 0
  end

  test "a Unit's lease end given as a day is stored as the first day of that month" do
    unit = PropertiesFixtures.unit_fixture(%{lease_end: ~D[2028-09-17]})

    assert Repo.reload!(unit).lease_end == ~D[2028-09-01]
  end

  test "a Unit without an area or status, or with an area out of range, is refused" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    assert {:error, changeset} = Properties.create_unit(scope, property.id, %{})

    assert errors_on(changeset) == %{
             area_m2: ["Uzupełnij to pole"],
             status: ["Uzupełnij to pole"]
           }

    for {area, message} <- [
          {"0", "Podaj powierzchnię większą od zera"},
          {"-5", "Podaj powierzchnię większą od zera"},
          {"10000001", "Ta powierzchnia jest zbyt duża"},
          {"dużo", "Nieprawidłowa wartość"}
        ] do
      assert {:error, changeset} =
               Properties.create_unit(scope, property.id, %{
                 "area_m2" => area,
                 "status" => "available"
               })

      assert errors_on(changeset) == %{area_m2: [message]}
    end

    assert Repo.aggregate(Unit, :count) == 0
  end

  test "a Unit with an unknown status, a malformed lease end or overlong or control-character text is refused" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    assert {:error, changeset} =
             Properties.create_unit(scope, property.id, %{
               "area_m2" => "1000",
               "status" => "sold",
               "lease_end" => "2029-13",
               "label" => String.duplicate("a", 41),
               "tenant_name" => "Najemca\r\nBcc: x@y.z"
             })

    assert errors_on(changeset) == %{
             status: ["Nieprawidłowa wartość"],
             lease_end: ["Nieprawidłowa wartość"],
             label: ["Najwyżej 40 znaków"],
             tenant_name: ["Usuń niedozwolone znaki"]
           }

    assert {:error, changeset} =
             Properties.create_unit(scope, property.id, %{
               "area_m2" => "1000",
               "status" => "leased",
               "tenant_name" => String.duplicate("a", 161),
               "lease_end" => "marzec"
             })

    assert errors_on(changeset) == %{
             tenant_name: ["Najwyżej 160 znaków"],
             lease_end: ["Nieprawidłowa wartość"]
           }
  end

  test "a Unit label is unique within its Property, while unlabelled Units and other Properties may repeat" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    other = PropertiesFixtures.property_fixture(%{owner: owner})
    PropertiesFixtures.unit_fixture(%{property: property, label: "A1"})
    PropertiesFixtures.unit_fixture(%{property: property})

    assert {:error, changeset} =
             Properties.create_unit(scope, property.id, %{
               "label" => "A1",
               "area_m2" => "1000",
               "status" => "available"
             })

    assert errors_on(changeset) == %{
             label: ["Ten moduł ma już takie oznaczenie w tej nieruchomości"]
           }

    assert {:ok, _unit} =
             Properties.create_unit(scope, property.id, %{
               "area_m2" => "1000",
               "status" => "available"
             })

    assert {:ok, _unit} =
             Properties.create_unit(scope, other.id, %{
               "label" => "A1",
               "area_m2" => "1000",
               "status" => "available"
             })
  end

  test "adding a Unit to another Owner's Property is not found and adds nothing" do
    scope = AccountsFixtures.scope_fixture()
    foreign = PropertiesFixtures.property_fixture()

    for property_id <- [foreign.id, "abc"] do
      assert_raise Ecto.NoResultsError, fn ->
        Properties.create_unit(scope, property_id, %{"area_m2" => "1000", "status" => "available"})
      end
    end

    assert Repo.aggregate(Unit, :count) == 0
    assert Repo.reload!(foreign).available_area_m2 == 3_000
  end

  test "the Owner's Unit is updated" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    unit = PropertiesFixtures.unit_fixture(%{property: property, area_m2: 2_000})

    assert {:ok, %Unit{}} =
             Properties.update_unit(scope, Integer.to_string(unit.id), %{
               "area_m2" => "2500",
               "status" => "negotiating",
               "tenant_name" => "Rozmowy z jednym najemcą",
               "lease_end" => ""
             })

    assert %Unit{
             area_m2: 2_500,
             status: :negotiating,
             tenant_name: "Rozmowy z jednym najemcą",
             lease_end: nil
           } = Repo.reload!(unit)
  end

  test "an invalid Unit update is refused and changes nothing" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    unit = PropertiesFixtures.unit_fixture(%{property: property, area_m2: 2_000})

    assert {:error, changeset} = Properties.update_unit(scope, unit.id, %{"area_m2" => "0"})

    assert errors_on(changeset) == %{area_m2: ["Podaj powierzchnię większą od zera"]}
    assert Repo.reload!(unit).area_m2 == 2_000
    assert Repo.reload!(property).available_area_m2 == 2_000
  end

  test "updating or deleting another Owner's Unit is not found and changes nothing" do
    scope = AccountsFixtures.scope_fixture()
    foreign = PropertiesFixtures.property_fixture()
    unit = PropertiesFixtures.unit_fixture(%{property: foreign, area_m2: 2_000})

    assert_raise Ecto.NoResultsError, fn ->
      Properties.update_unit(scope, unit.id, %{"area_m2" => "1"})
    end

    assert_raise Ecto.NoResultsError, fn -> Properties.delete_unit(scope, unit.id) end
    assert_raise Ecto.NoResultsError, fn -> Properties.get_owner_unit!(scope, unit.id) end
    assert_raise Ecto.NoResultsError, fn -> Properties.delete_unit(scope, "1; DROP TABLE") end

    assert Repo.reload!(unit).area_m2 == 2_000
    assert Repo.reload!(foreign).available_area_m2 == 2_000
  end

  test "the Owner's Unit is deleted" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    unit = PropertiesFixtures.unit_fixture(%{property: property})
    kept = PropertiesFixtures.unit_fixture(%{property: property})

    assert {:ok, %Unit{}} = Properties.delete_unit(scope, unit.id)

    assert Repo.all(Unit) |> Enum.map(& &1.id) == [kept.id]
  end

  test "after a Unit change the Property's available area is the sum of available Units and its smallest Unit the smallest available one" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})

    property =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        total_area_m2: 120_000,
        available_area_m2: 99_999,
        smallest_unit_m2: 99_999
      })

    PropertiesFixtures.unit_fixture(%{property: property, area_m2: 18_900, status: :leased})
    PropertiesFixtures.unit_fixture(%{property: property, area_m2: 2_380, status: :available})

    third =
      PropertiesFixtures.unit_fixture(%{property: property, area_m2: 4_000, status: :available})

    PropertiesFixtures.unit_fixture(%{property: property, area_m2: 1_000, status: :negotiating})
    PropertiesFixtures.unit_fixture(%{property: property, area_m2: 500, status: :in_preparation})

    assert %Property{available_area_m2: 6_380, smallest_unit_m2: 2_380} = Repo.reload!(property)

    {:ok, _unit} = Properties.update_unit(scope, third.id, %{"area_m2" => "1500"})

    assert %Property{available_area_m2: 3_880, smallest_unit_m2: 1_500} = Repo.reload!(property)
  end

  test "a Property whose Units are none available has no available area and no smallest Unit" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner, smallest_unit_m2: 1_000})
    PropertiesFixtures.unit_fixture(%{property: property, area_m2: 18_900, status: :leased})
    available = PropertiesFixtures.unit_fixture(%{property: property, area_m2: 2_380})

    {:ok, _unit} = Properties.update_unit(scope, available.id, %{"status" => "leased"})

    assert %Property{available_area_m2: 0, smallest_unit_m2: nil} = Repo.reload!(property)
  end

  test "deleting an available Unit takes its area off the Property" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    PropertiesFixtures.unit_fixture(%{property: property, area_m2: 7_275})
    smaller = PropertiesFixtures.unit_fixture(%{property: property, area_m2: 2_000})

    {:ok, _unit} = Properties.delete_unit(scope, smaller.id)

    assert %Property{available_area_m2: 7_275, smallest_unit_m2: 7_275} = Repo.reload!(property)
  end

  test "a Property left without Units has no available area and no smallest Unit, and Properties without Units keep their own" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    untouched = PropertiesFixtures.property_fixture(%{owner: owner, smallest_unit_m2: 800})
    only = PropertiesFixtures.unit_fixture(%{property: property, area_m2: 2_380})

    {:ok, _unit} = Properties.delete_unit(scope, only.id)

    assert %Property{available_area_m2: 0, smallest_unit_m2: nil} = Repo.reload!(property)
    assert %Property{available_area_m2: 3_000, smallest_unit_m2: 800} = Repo.reload!(untouched)
  end

  test "replacing a Property's Units stores the new list in order and recalculates its figures" do
    property = PropertiesFixtures.property_fixture()
    other = PropertiesFixtures.property_fixture()
    old = PropertiesFixtures.unit_fixture(%{property: property, area_m2: 50})
    kept = PropertiesFixtures.unit_fixture(%{property: other, area_m2: 900})

    assert {:ok, [first, second]} =
             Properties.replace_property_units(property, [
               %{area_m2: 10_695, status: :leased},
               %{area_m2: 7_275, status: :available}
             ])

    assert property.id |> unit_rows() == [
             %{id: first.id, area_m2: 10_695, position: 0},
             %{id: second.id, area_m2: 7_275, position: 1}
           ]

    refute Repo.get(Unit, old.id)
    assert Repo.reload!(kept).property_id == other.id
    assert %Property{available_area_m2: 7_275, smallest_unit_m2: 7_275} = Repo.reload!(property)
    assert %Property{available_area_m2: 900, smallest_unit_m2: 900} = Repo.reload!(other)
  end

  test "replacing a Property's Units with none leaves it without available area or smallest Unit" do
    property = PropertiesFixtures.property_fixture()
    PropertiesFixtures.unit_fixture(%{property: property, area_m2: 2_000})

    assert Properties.replace_property_units(property, []) == {:ok, []}

    assert Repo.aggregate(Unit, :count) == 0
    assert %Property{available_area_m2: 0, smallest_unit_m2: nil} = Repo.reload!(property)
  end

  test "replacing Units with an invalid one changes nothing" do
    property = PropertiesFixtures.property_fixture()
    old = PropertiesFixtures.unit_fixture(%{property: property, area_m2: 2_000})

    assert {:error, changeset} =
             Properties.replace_property_units(property, [
               %{area_m2: 7_275, status: :available},
               %{area_m2: 0, status: :available}
             ])

    assert errors_on(changeset) == %{area_m2: ["Podaj powierzchnię większą od zera"]}
    assert Repo.all(Unit) |> Enum.map(& &1.id) == [old.id]
    assert Repo.reload!(property).available_area_m2 == 2_000
  end

  test "an Owner's Properties without a base rent are listed by name, and no other Owner's" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Lublin"})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Kraków", status: :planned})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Gdańsk", base_rent_eur_m2: 4})
    PropertiesFixtures.property_fixture(%{name: "Park Innego Właściciela"})

    assert scope |> Properties.list_owner_properties_without_rent() |> Enum.map(& &1.name) ==
             ["Park Kraków", "Park Lublin"]
  end

  test "a base rent is stored for the Owner's Property, with a decimal comma or point" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})

    for {text, rent} <- [{"4,50", "4.50"}, {" 3.9 ", "3.9"}, {"1000", "1000"}, {"0,01", "0.01"}] do
      property = PropertiesFixtures.property_fixture(%{owner: owner})

      assert {:ok, %Property{}} =
               Properties.set_base_rent(scope, Integer.to_string(property.id), %{
                 "base_rent_eur_m2" => text
               })

      assert Decimal.equal?(Repo.reload!(property).base_rent_eur_m2, rent)
    end
  end

  test "a blank, zero, negative, too high, too precise or malformed base rent is refused and changes nothing" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    for {value, message} <- [
          {"", "Podaj stawkę"},
          {"   ", "Podaj stawkę"},
          {nil, "Podaj stawkę"},
          {"0", "Podaj stawkę większą od zera"},
          {"0,00", "Podaj stawkę większą od zera"},
          {"-4", "Podaj stawkę liczbą, np. 4,50"},
          {"1000,01", "Najwyżej 1000 €/m²"},
          {"4,505", "Najwyżej dwa miejsca po przecinku"},
          {"1e3", "Podaj stawkę liczbą, np. 4,50"},
          {"NaN", "Podaj stawkę liczbą, np. 4,50"},
          {"4,5 €", "Podaj stawkę liczbą, np. 4,50"},
          {"=1+1", "Podaj stawkę liczbą, np. 4,50"},
          {String.duplicate("1", 33), "Podaj stawkę liczbą, np. 4,50"},
          {["4"], "Podaj stawkę liczbą, np. 4,50"},
          {%{"x" => "4"}, "Podaj stawkę liczbą, np. 4,50"}
        ] do
      assert {:error, changeset} =
               Properties.set_base_rent(scope, property.id, %{"base_rent_eur_m2" => value})

      assert errors_on(changeset) == %{base_rent_eur_m2: [message]}
    end

    assert {:error, changeset} = Properties.set_base_rent(scope, property.id, %{})
    assert errors_on(changeset) == %{base_rent_eur_m2: ["Podaj stawkę"]}
    assert Repo.reload!(property).base_rent_eur_m2 == nil
  end

  test "a base rent change casts nothing but the rent" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Lublin"})

    {:ok, _property} =
      Properties.set_base_rent(scope, property.id, %{
        "base_rent_eur_m2" => "4",
        "name" => "Inna nazwa",
        "owner_id" => PropertiesFixtures.owner_fixture().id,
        "status" => "planned"
      })

    assert %Property{name: "Park Lublin", status: :available} = updated = Repo.reload!(property)
    assert updated.owner_id == owner.id
  end

  test "setting another Owner's base rent, or by an unknown or malformed id, is not found and changes nothing" do
    scope = AccountsFixtures.scope_fixture()
    foreign = PropertiesFixtures.property_fixture()

    for property_id <- [foreign.id, "abc", "99999999999999999999", nil] do
      assert_raise Ecto.NoResultsError, fn ->
        Properties.set_base_rent(scope, property_id, %{"base_rent_eur_m2" => "4"})
      end
    end

    assert Repo.reload!(foreign).base_rent_eur_m2 == nil
  end

  test "an Owner's offers are all their Properties by name, and no other Owner's" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "C", status: :planned})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "A", status: :available})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "B", status: :under_construction})
    PropertiesFixtures.property_fixture(%{name: "Obcy", status: :available})

    assert scope |> Properties.list_owner_offers() |> Enum.map(& &1.name) == ["A", "B", "C"]
  end

  test "an Owner's offers are filtered by a status, and no status filters nothing" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "C", status: :planned})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "A", status: :available})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "B", status: :under_construction})
    PropertiesFixtures.property_fixture(%{name: "Obcy", status: :planned})

    assert offer_names(scope, :planned) == ["C"]
    assert offer_names(scope, :under_construction) == ["B"]
    assert offer_names(scope, nil) == ["A", "B", "C"]
  end

  test "an Owner's offers come a page at a time by name, and their count follows the status but leaves out drafts and other Owners'" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "C", status: :planned})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "A", status: :available})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "B", status: :available})
    PropertiesFixtures.draft_property_fixture(%{owner: owner, name: "Szkic"})
    PropertiesFixtures.property_fixture(%{name: "Obcy", status: :available})

    page = fn status, except_ids ->
      scope
      |> Properties.list_owner_offers(status, %{limit: 2, except_ids: except_ids})
      |> Enum.map(& &1.name)
    end

    shown_ids =
      scope |> Properties.list_owner_offers(nil, %{limit: 2, except_ids: []}) |> Enum.map(& &1.id)

    assert page.(nil, []) == ["A", "B"]
    assert page.(nil, shown_ids) == ["C"]
    assert page.(:available, []) == ["A", "B"]
    assert Properties.count_owner_offers(scope, nil) == 3
    assert Properties.count_owner_offers(scope, :available) == 2
  end

  test "a status parameter is read as a known status only" do
    assert Property.status_from_param("under_construction") == :under_construction
    assert Property.status_from_param("planned") == :planned

    for param <- ["sold", "", nil, ["planned"], :planned] do
      assert Property.status_from_param(param) == nil
    end
  end

  defp offer_names(scope, status) do
    scope
    |> Properties.list_owner_offers(status)
    |> Enum.map(& &1.name)
  end

  defp unit_rows(property_id) do
    Unit
    |> from(as: :unit)
    |> where([unit: unit], unit.property_id == ^property_id)
    |> order_by([unit: unit], asc: unit.position)
    |> select([unit: unit], %{id: unit.id, area_m2: unit.area_m2, position: unit.position})
    |> Repo.all()
  end

  defp listed_names(filter) do
    filter
    |> Properties.list_properties(%{limit: 100, offset: 0, today: @today})
    |> Enum.map(& &1.name)
  end

  defp timeline_properties_fixture do
    PropertiesFixtures.property_fixture(%{
      name: "Planned",
      status: :planned,
      completion_date: nil
    })

    PropertiesFixtures.property_fixture(%{
      name: "In 10 months",
      status: :under_construction,
      completion_date: ~D[2027-10-05]
    })

    PropertiesFixtures.property_fixture(%{
      name: "In 4 months",
      status: :under_construction,
      completion_date: ~D[2027-04-05]
    })

    PropertiesFixtures.property_fixture(%{name: "Ready", status: :available})
  end

  defp create_published_property(overrides) do
    owner = PropertiesFixtures.owner_fixture()

    attrs =
      Map.merge(
        %{
          name: "Park Poznań",
          town: "Poznań",
          voivodeship: :wielkopolskie,
          status: :available,
          total_area_m2: 10_000,
          available_area_m2: 2_000,
          latitude: 52.4,
          longitude: 16.9
        },
        overrides
      )

    Properties.create_published_property(owner, attrs)
  end

  test "a draft with only a name is stored unpublished for the Owner" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})

    assert {:ok, %Property{} = draft} = Properties.save_draft(scope, %{"name" => " Park Szkic "})

    assert %Property{name: "Park Szkic", published_at: nil, town: nil, total_area_m2: nil} =
             Repo.reload!(draft)

    assert draft.owner_id == owner.id
  end

  test "a draft needs a name" do
    scope = AccountsFixtures.scope_fixture()

    assert {:error, changeset} = Properties.save_draft(scope, %{"name" => "  "})
    assert errors_on(changeset) == %{name: ["Uzupełnij to pole"]}
    assert Repo.aggregate(Property, :count) == 0
  end

  test "a draft is stored for the signed-in Owner whatever Owner the attributes name" do
    owner = PropertiesFixtures.owner_fixture()
    other_owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})

    {:ok, draft} =
      Properties.save_draft(scope, %{
        "name" => "Park",
        "owner_id" => other_owner.id,
        "published_at" => "2026-01-01T00:00:00Z",
        "views_count" => "99",
        "availability_confirmed_on" => "2026-12-01"
      })

    assert %Property{published_at: nil, views_count: 0, availability_confirmed_on: nil} =
             Repo.reload!(draft)

    assert draft.owner_id == owner.id
  end

  test "a draft still checks the values it is given" do
    scope = AccountsFixtures.scope_fixture()

    assert {:error, changeset} =
             Properties.save_draft(scope, %{
               "name" => "Park",
               "total_area_m2" => "0",
               "latitude" => "91",
               "status" => "sold",
               "base_rent_eur_m2" => "4,505"
             })

    assert errors_on(changeset) == %{
             total_area_m2: ["Podaj powierzchnię większą od zera"],
             latitude: ["Wskaż miejsce w Polsce."],
             status: ["Nieprawidłowa wartość"],
             base_rent_eur_m2: ["Najwyżej dwa miejsca po przecinku"]
           }
  end

  test "rates are read with a decimal comma in a draft" do
    scope = AccountsFixtures.scope_fixture()

    {:ok, draft} =
      Properties.save_draft(scope, %{
        "name" => "Park",
        "base_rent_eur_m2" => "4,50",
        "service_charge_pln_m2" => "6,2"
      })

    assert Decimal.equal?(draft.base_rent_eur_m2, "4.50")
    assert Decimal.equal?(draft.service_charge_pln_m2, "6.2")
  end

  test "each text field refuses control characters" do
    scope = AccountsFixtures.scope_fixture()

    for field <- [
          "name",
          "town",
          "address",
          "summary",
          "column_grid",
          "fire_protection",
          "loading",
          "lighting",
          "certificate",
          "description"
        ] do
      attrs = Map.merge(%{"name" => "Park"}, %{field => "Park\u0000Bcc"})

      assert {:error, changeset} = Properties.save_draft(scope, attrs)

      assert errors_on(changeset) == %{
               String.to_existing_atom(field) => ["Usuń niedozwolone znaki"]
             }
    end

    assert {:error, changeset} = Properties.save_draft(scope, %{"name" => "Park\r\nBcc: x@y.z"})
    assert errors_on(changeset) == %{name: ["Usuń niedozwolone znaki"]}
    assert Repo.aggregate(Property, :count) == 0
  end

  test "a description keeps its line breaks" do
    scope = AccountsFixtures.scope_fixture()

    {:ok, draft} =
      Properties.save_draft(scope, %{"name" => "Park", "description" => "Hala A.\r\nHala B."})

    assert draft.description == "Hala A.\r\nHala B."
  end

  test "text fields have a maximum length" do
    scope = AccountsFixtures.scope_fixture()

    assert Property.max_length(:name) == 160
    assert Property.max_length(:description) == 5000

    assert {:error, changeset} =
             Properties.save_draft(scope, %{
               "name" => String.duplicate("a", 161),
               "town" => String.duplicate("a", Property.max_length(:town) + 1)
             })

    assert errors_on(changeset) == %{
             name: ["Najwyżej 160 znaków"],
             town: ["Najwyżej 80 znaków"]
           }
  end

  test "a draft is absent from the search and the public page" do
    scope = AccountsFixtures.scope_fixture()

    {:ok, draft} =
      Properties.save_draft(scope, complete_property_attrs(%{"voivodeship" => "opolskie"}))

    assert Properties.list_properties(%Filter{}, %{limit: 100, offset: 0, today: @today}) == []

    assert_raise Ecto.NoResultsError, fn -> Properties.get_property!(draft.id) end
  end

  test "a draft is listed among the Owner's Properties but not in the offers, missing rents or summary" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})

    published =
      PropertiesFixtures.property_fixture(%{owner: owner, name: "B", available_area_m2: 1_000})

    {:ok, draft} = Properties.save_draft(scope, complete_property_attrs(%{"name" => "A"}))

    assert scope |> Properties.list_owner_properties() |> Enum.map(&{&1.id, &1.published_at}) ==
             [{draft.id, nil}, {published.id, published.published_at}]

    assert scope |> Properties.list_owner_offers() |> Enum.map(& &1.id) == [published.id]

    assert scope |> Properties.list_owner_offers(:available) |> Enum.map(& &1.id) == [
             published.id
           ]

    assert scope |> Properties.list_owner_properties_without_rent() |> Enum.map(& &1.id) == [
             published.id
           ]

    assert Properties.owner_summary(scope) == %{
             properties: 1,
             available_m2: 1_000,
             views: 0,
             without_rent: 1
           }
  end

  test "publishing a complete available draft publishes it with availability confirmed that day" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    {:ok, draft} = Properties.save_draft(scope, complete_property_attrs(%{}))

    assert {:ok, %Property{} = published} =
             Properties.publish_property(scope, Integer.to_string(draft.id), @today)

    assert %Property{availability_confirmed_on: @today, published_at: %DateTime{}} =
             Repo.reload!(published)

    assert [%Property{id: listed_id}] =
             Properties.list_properties(%Filter{}, %{limit: 100, offset: 0, today: @today})

    assert listed_id == draft.id
  end

  test "publishing a draft under construction leaves availability unconfirmed" do
    scope = AccountsFixtures.scope_fixture()

    {:ok, draft} =
      Properties.save_draft(scope, complete_property_attrs(%{"status" => "under_construction"}))

    assert {:ok, _published} = Properties.publish_property(scope, draft.id, @today)

    assert %Property{availability_confirmed_on: nil, published_at: %DateTime{}} =
             Repo.reload!(draft)
  end

  test "publishing without a basic lists what is missing and keeps the draft" do
    scope = AccountsFixtures.scope_fixture()

    for {field, message} <- [
          {"town", "Uzupełnij to pole"},
          {"voivodeship", "Uzupełnij to pole"},
          {"status", "Uzupełnij to pole"},
          {"total_area_m2", "Uzupełnij to pole"},
          {"latitude", "Wskaż położenie na mapie"},
          {"longitude", "Wskaż położenie na mapie"}
        ] do
      {:ok, draft} = Properties.save_draft(scope, Map.delete(complete_property_attrs(%{}), field))

      assert {:error, changeset} = Properties.publish_property(scope, draft.id, @today)
      assert errors_on(changeset) == %{String.to_existing_atom(field) => [message]}
      assert %Property{published_at: nil, availability_confirmed_on: nil} = Repo.reload!(draft)
    end
  end

  test "publishing a draft with only a name lists every missing basic" do
    scope = AccountsFixtures.scope_fixture()
    {:ok, draft} = Properties.save_draft(scope, %{"name" => "Park"})

    assert {:error, changeset} = Properties.publish_property(scope, draft.id, @today)

    assert errors_on(changeset) == %{
             town: ["Uzupełnij to pole"],
             voivodeship: ["Uzupełnij to pole"],
             status: ["Uzupełnij to pole"],
             total_area_m2: ["Uzupełnij to pole"],
             latitude: ["Wskaż położenie na mapie"],
             longitude: ["Wskaż położenie na mapie"]
           }
  end

  test "publishing an already published Property changes nothing" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    assert {:ok, %Property{availability_confirmed_on: nil} = returned} =
             Properties.publish_property(scope, property.id, @today)

    assert returned.published_at == property.published_at

    assert %Property{availability_confirmed_on: nil, published_at: published_at} =
             Repo.reload!(property)

    assert published_at == property.published_at
  end

  test "a draft is updated by its Owner and stays a draft, even with basics cleared" do
    scope = AccountsFixtures.scope_fixture()
    {:ok, draft} = Properties.save_draft(scope, complete_property_attrs(%{}))

    assert {:ok, %Property{town: nil, name: "Park Nowy"}} =
             Properties.update_property(scope, draft.id, %{"name" => "Park Nowy", "town" => ""})

    assert %Property{published_at: nil, town: nil, name: "Park Nowy"} = Repo.reload!(draft)
  end

  test "a published Property cannot lose a basic on update" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner, town: "Warszawa"})

    assert {:error, changeset} =
             Properties.update_property(scope, property.id, %{"town" => "", "latitude" => ""})

    assert errors_on(changeset) == %{
             town: ["Uzupełnij to pole"],
             latitude: ["Wskaż położenie na mapie"]
           }

    assert %Property{town: "Warszawa", latitude: 52.23} = Repo.reload!(property)

    assert {:ok, %Property{town: "Pruszków"}} =
             Properties.update_property(scope, property.id, %{"town" => "Pruszków"})
  end

  test "another Owner's Property, or an unknown or malformed id, cannot be updated, published or deleted" do
    scope = AccountsFixtures.scope_fixture()
    foreign_draft = PropertiesFixtures.draft_property_fixture(complete_atom_attrs())

    for property_id <- [foreign_draft.id, "abc", "99999999999999999999", nil] do
      assert_raise Ecto.NoResultsError, fn ->
        Properties.update_property(scope, property_id, %{"name" => "Przejęty"})
      end

      assert_raise Ecto.NoResultsError, fn ->
        Properties.publish_property(scope, property_id, @today)
      end

      assert_raise Ecto.NoResultsError, fn -> Properties.delete_draft(scope, property_id) end
    end

    assert %Property{published_at: nil, name: name} = Repo.reload!(foreign_draft)
    assert name == foreign_draft.name
  end

  test "a draft is deleted by its Owner, and a published Property is not" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    draft = PropertiesFixtures.draft_property_fixture(%{owner: owner})
    published = PropertiesFixtures.property_fixture(%{owner: owner})

    assert {:ok, %Property{}} = Properties.delete_draft(scope, draft.id)
    assert Repo.reload(draft) == nil

    assert Properties.delete_draft(scope, published.id) == {:error, :published}
    assert Repo.reload(published).id == published.id
  end

  test "the database refuses a published Property without its basics" do
    owner = PropertiesFixtures.owner_fixture()

    error =
      assert_raise Ecto.ConstraintError, fn ->
        Repo.insert(%Property{
          name: "Park",
          owner_id: owner.id,
          published_at: DateTime.utc_now(:second)
        })
      end

    assert error.constraint == "properties_published_complete"
  end

  test "the form changeset is lenient for a draft and strict for a published Property" do
    draft_changeset = Properties.change_property(%Property{}, %{"name" => "Park"})
    assert draft_changeset.valid?

    published_changeset =
      Properties.change_property(%Property{published_at: DateTime.utc_now(:second)}, %{
        "name" => "Park"
      })

    assert errors_on(published_changeset) == %{
             town: ["Uzupełnij to pole"],
             voivodeship: ["Uzupełnij to pole"],
             status: ["Uzupełnij to pole"],
             total_area_m2: ["Uzupełnij to pole"],
             latitude: ["Wskaż położenie na mapie"],
             longitude: ["Wskaż położenie na mapie"]
           }
  end

  test "a draft is saved with its Units in order and its figures follow the available Units" do
    scope = AccountsFixtures.scope_fixture()

    {:ok, draft} =
      Properties.save_draft(scope, %{
        "name" => "Park",
        "units" => %{
          "0" => %{"label" => "A", "area_m2" => "2000", "status" => "available"},
          "1" => %{"label" => "B", "area_m2" => "5000", "status" => "leased"},
          "2" => %{"label" => "C", "area_m2" => "1500", "status" => "available"}
        }
      })

    assert %Property{available_area_m2: 3_500, smallest_unit_m2: 1_500} = draft
    assert %Property{available_area_m2: 3_500, smallest_unit_m2: 1_500} = Repo.reload!(draft)

    assert unit_labels(draft.id) == [{"A", 0}, {"B", 1}, {"C", 2}]
  end

  test "Units are added, removed and reordered through the form, and the figures follow" do
    scope = AccountsFixtures.scope_fixture()

    {:ok, draft} =
      Properties.save_draft(scope, %{
        "name" => "Park",
        "units" => %{
          "0" => %{"label" => "A", "area_m2" => "2000", "status" => "available"},
          "1" => %{"label" => "B", "area_m2" => "5000", "status" => "available"}
        }
      })

    [unit_a, unit_b] = draft.units

    assert {:ok, updated} =
             Properties.update_property(scope, draft.id, %{
               "units" => %{
                 "0" => %{"id" => unit_a.id, "label" => "A", "area_m2" => "2000"},
                 "1" => %{"id" => unit_b.id},
                 "2" => %{"label" => "C", "area_m2" => "800", "status" => "available"}
               },
               "units_sort" => ["2", "0", "1"],
               "units_drop" => ["1"]
             })

    assert %Property{available_area_m2: 2_800, smallest_unit_m2: 800} = updated
    assert %Property{available_area_m2: 2_800, smallest_unit_m2: 800} = Repo.reload!(draft)
    assert unit_labels(draft.id) == [{"C", 0}, {"A", 1}]
  end

  test "an invalid Unit in the form stores nothing" do
    scope = AccountsFixtures.scope_fixture()

    assert {:error, changeset} =
             Properties.save_draft(scope, %{
               "name" => "Park",
               "units" => %{"0" => %{"area_m2" => "0", "status" => "available"}}
             })

    assert errors_on(changeset) == %{units: [%{area_m2: ["Podaj powierzchnię większą od zera"]}]}
    assert Repo.aggregate(Property, :count) == 0
  end

  test "updating a Property without Units in the attributes keeps its Units and figures" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    unit = PropertiesFixtures.unit_fixture(%{property: property, area_m2: 1_200})

    {:ok, _updated} = Properties.update_property(scope, property.id, %{"name" => "Park Nowy"})

    assert Repo.reload!(unit).area_m2 == 1_200
    assert Repo.reload!(property).available_area_m2 == 1_200
  end

  test "importing Units into another Owner's Property, or updating another Property's Unit, changes nothing" do
    scope = AccountsFixtures.scope_fixture()
    own = PropertiesFixtures.property_fixture(%{owner: scope.owner})
    foreign = PropertiesFixtures.property_fixture()
    foreign_unit = PropertiesFixtures.unit_fixture(%{property: foreign, area_m2: 700})
    changes = %{additions: [%{area_m2: 100, status: :available}], updates: [], base_rent: nil}

    assert_raise Ecto.NoResultsError, fn ->
      Properties.import_units(scope, foreign.id, changes)
    end

    assert Properties.import_units(scope, own.id, %{
             additions: [%{area_m2: 100, status: :available}],
             updates: [%{unit_id: foreign_unit.id, attrs: %{area_m2: 1}}],
             base_rent: nil
           }) == {:error, :unit_not_found}

    assert Repo.reload!(foreign_unit).area_m2 == 700
    assert unit_labels(own.id) == []
    assert unit_labels(foreign.id) == [{nil, 0}]
  end

  test "a Property without Units keeps the available area and smallest Unit it is given" do
    scope = AccountsFixtures.scope_fixture()

    {:ok, draft} =
      Properties.save_draft(scope, %{
        "name" => "Park",
        "total_area_m2" => "10000",
        "available_area_m2" => "4000",
        "smallest_unit_m2" => "1500"
      })

    assert %Property{available_area_m2: 4_000, smallest_unit_m2: 1_500} = Repo.reload!(draft)

    {:ok, _updated} =
      Properties.update_property(scope, draft.id, %{
        "available_area_m2" => "0",
        "smallest_unit_m2" => "2000"
      })

    assert %Property{available_area_m2: 0, smallest_unit_m2: 2_000} = Repo.reload!(draft)
  end

  test "an available area or smallest Unit above the total area is refused" do
    scope = AccountsFixtures.scope_fixture()

    assert {:error, changeset} =
             Properties.save_draft(scope, %{
               "name" => "Park",
               "total_area_m2" => "10000",
               "available_area_m2" => "10001",
               "smallest_unit_m2" => "12000"
             })

    assert errors_on(changeset) == %{
             available_area_m2: ["Nie więcej niż powierzchnia całkowita"],
             smallest_unit_m2: ["Nie więcej niż powierzchnia całkowita"]
           }

    {:ok, draft} =
      Properties.save_draft(scope, %{
        "name" => "Park",
        "total_area_m2" => "10000",
        "available_area_m2" => "10000"
      })

    assert {:error, lowered} =
             Properties.update_property(scope, draft.id, %{"total_area_m2" => "9000"})

    assert errors_on(lowered) == %{available_area_m2: ["Nie więcej niż powierzchnia całkowita"]}
    assert %Property{total_area_m2: 10_000} = Repo.reload!(draft)
  end

  test "with Units, the available area and smallest Unit given are ignored and follow the Units" do
    scope = AccountsFixtures.scope_fixture()

    {:ok, draft} =
      Properties.save_draft(scope, %{
        "name" => "Park",
        "total_area_m2" => "1000",
        "available_area_m2" => "900",
        "smallest_unit_m2" => "900",
        "units" => %{
          "0" => %{"label" => "A", "area_m2" => "2000", "status" => "available"},
          "1" => %{"label" => "B", "area_m2" => "3000", "status" => "available"}
        }
      })

    assert %Property{available_area_m2: 5_000, smallest_unit_m2: 2_000} = Repo.reload!(draft)

    {:ok, _updated} =
      Properties.update_property(scope, draft.id, %{
        "available_area_m2" => "1",
        "smallest_unit_m2" => "1"
      })

    assert %Property{available_area_m2: 5_000, smallest_unit_m2: 2_000} = Repo.reload!(draft)
  end

  test "dropping the last Unit in the form keeps the available area and smallest Unit given with it" do
    scope = AccountsFixtures.scope_fixture()

    {:ok, draft} =
      Properties.save_draft(scope, %{
        "name" => "Park",
        "total_area_m2" => "10000",
        "units" => %{"0" => %{"label" => "A", "area_m2" => "2000", "status" => "available"}}
      })

    [unit] = draft.units

    {:ok, updated} =
      Properties.update_property(scope, draft.id, %{
        "available_area_m2" => "6000",
        "smallest_unit_m2" => "3000",
        "units" => %{"0" => %{"id" => unit.id}},
        "units_drop" => ["0"]
      })

    assert %Property{available_area_m2: 6_000, smallest_unit_m2: 3_000} = updated
    assert %Property{available_area_m2: 6_000, smallest_unit_m2: 3_000} = Repo.reload!(draft)
    assert unit_labels(draft.id) == []
  end

  @tag :tmp_dir
  test "a photo is stored under a random key for the Property and appended after the others",
       %{tmp_dir: tmp_dir} do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.draft_property_fixture(%{owner: owner})
    jpeg_path = PhotoFixtures.jpeg_file_fixture(tmp_dir, "zdjęcie.JPG")
    png_path = PhotoFixtures.png_file_fixture(tmp_dir)

    assert {:ok, %Photo{} = jpeg} = Properties.add_photo(scope, property.id, %{path: jpeg_path})
    assert {:ok, %Photo{} = png} = Properties.add_photo(scope, property.id, %{path: png_path})

    assert jpeg.storage_key =~ ~r"\Aproperties/#{property.id}/[0-9a-f]{32}\.jpg\z"
    assert png.storage_key =~ ~r"\Aproperties/#{property.id}/[0-9a-f]{32}\.png\z"
    assert %Photo{content_type: "image/jpeg", position: 0} = Repo.reload!(jpeg)
    assert %Photo{content_type: "image/png", position: 1} = Repo.reload!(png)
    assert File.read!(stored_path(jpeg)) == File.read!(jpeg_path)
    assert File.read!(stored_path(png)) == File.read!(png_path)
    assert Storage.url(jpeg.storage_key) == "/uploads/" <> jpeg.storage_key
  end

  @tag :tmp_dir
  test "a file that is not a JPEG or PNG is refused whatever its name", %{tmp_dir: tmp_dir} do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    for path <- [
          PhotoFixtures.text_file_fixture(tmp_dir, "photo.jpg"),
          PhotoFixtures.text_file_fixture(tmp_dir, "photo.png"),
          Path.join(tmp_dir, "missing.jpg")
        ] do
      assert Properties.add_photo(scope, property.id, %{path: path}) == {:error, :not_an_image}
    end

    assert Repo.aggregate(Photo, :count) == 0
    refute File.exists?(property_uploads_dir(property))
  end

  @tag :tmp_dir
  test "a photo over the size limit is refused, and one at the limit is stored", %{
    tmp_dir: tmp_dir
  } do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    assert Properties.max_photo_bytes() == 8_388_608

    too_large =
      PhotoFixtures.jpeg_file_of_size_fixture(tmp_dir, Properties.max_photo_bytes() + 1)

    assert Properties.add_photo(scope, property.id, %{path: too_large}) == {:error, :too_large}
    assert Repo.aggregate(Photo, :count) == 0

    at_limit = PhotoFixtures.jpeg_file_of_size_fixture(tmp_dir, Properties.max_photo_bytes())

    assert {:ok, %Photo{}} = Properties.add_photo(scope, property.id, %{path: at_limit})
  end

  @tag :tmp_dir
  test "a Property takes at most 20 photos", %{tmp_dir: tmp_dir} do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    path = PhotoFixtures.jpeg_file_fixture(tmp_dir)

    assert Properties.max_photos() == 20

    for _photo <- 1..20 do
      assert {:ok, %Photo{}} = Properties.add_photo(scope, property.id, %{path: path})
    end

    assert Properties.add_photo(scope, property.id, %{path: path}) == {:error, :too_many}
    assert Repo.aggregate(Photo, :count) == 20
    assert property |> property_uploads_dir() |> File.ls!() |> length() == 20
  end

  @tag :tmp_dir
  test "a deleted photo loses its row and its file", %{tmp_dir: tmp_dir} do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    path = PhotoFixtures.jpeg_file_fixture(tmp_dir)
    {:ok, deleted} = Properties.add_photo(scope, property.id, %{path: path})
    {:ok, kept} = Properties.add_photo(scope, property.id, %{path: path})

    assert {:ok, %Photo{}} = Properties.delete_photo(scope, Integer.to_string(deleted.id))

    assert Repo.reload(deleted) == nil
    refute File.exists?(stored_path(deleted))
    assert File.exists?(stored_path(kept))
  end

  @tag :tmp_dir
  test "a photo moves up or down one place, and stays put at either end", %{tmp_dir: tmp_dir} do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    path = PhotoFixtures.jpeg_file_fixture(tmp_dir)

    [first, second, third] =
      for _photo <- 1..3 do
        {:ok, photo} = Properties.add_photo(scope, property.id, %{path: path})
        photo
      end

    assert {:ok, moved} = Properties.move_photo(scope, third.id, :up)
    assert Enum.map(moved, & &1.id) == [first.id, third.id, second.id]
    assert photo_order(property.id) == [{first.id, 0}, {third.id, 1}, {second.id, 2}]

    assert {:ok, _moved} = Properties.move_photo(scope, first.id, :down)
    assert photo_order(property.id) == [{third.id, 0}, {first.id, 1}, {second.id, 2}]

    assert {:ok, _moved} = Properties.move_photo(scope, third.id, :up)
    assert {:ok, _moved} = Properties.move_photo(scope, second.id, :down)
    assert photo_order(property.id) == [{third.id, 0}, {first.id, 1}, {second.id, 2}]
  end

  @tag :tmp_dir
  test "the public page and the panel get a Property's photos in order", %{
    tmp_dir: tmp_dir
  } do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    path = PhotoFixtures.jpeg_file_fixture(tmp_dir)
    {:ok, first} = Properties.add_photo(scope, property.id, %{path: path})
    {:ok, second} = Properties.add_photo(scope, property.id, %{path: path})
    {:ok, _moved} = Properties.move_photo(scope, second.id, :up)

    expected = [second.id, first.id]

    assert Enum.map(Properties.get_property!(property.id).photos, & &1.id) == expected

    assert [%Property{photos: owned}] = Properties.list_owner_properties(scope)
    assert Enum.map(owned, & &1.id) == expected
  end

  @tag :tmp_dir
  test "another Owner's photos cannot be added, deleted or moved", %{tmp_dir: tmp_dir} do
    foreign_owner = PropertiesFixtures.owner_fixture()
    foreign_scope = AccountsFixtures.scope_fixture(%{owner: foreign_owner})
    foreign_property = PropertiesFixtures.property_fixture(%{owner: foreign_owner})
    path = PhotoFixtures.jpeg_file_fixture(tmp_dir)
    {:ok, foreign_photo} = Properties.add_photo(foreign_scope, foreign_property.id, %{path: path})
    scope = AccountsFixtures.scope_fixture()

    for id <- [foreign_property.id, "abc", "99999999999999999999", nil] do
      assert_raise Ecto.NoResultsError, fn ->
        Properties.add_photo(scope, id, %{path: path})
      end
    end

    for id <- [foreign_photo.id, "abc", "99999999999999999999", nil] do
      assert_raise Ecto.NoResultsError, fn -> Properties.delete_photo(scope, id) end
      assert_raise Ecto.NoResultsError, fn -> Properties.move_photo(scope, id, :up) end
    end

    assert Repo.aggregate(Photo, :count) == 1
    assert File.exists?(stored_path(foreign_photo))
  end

  @tag :tmp_dir
  test "deleting a draft deletes its photos and their files", %{tmp_dir: tmp_dir} do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    draft = PropertiesFixtures.draft_property_fixture(%{owner: owner})
    path = PhotoFixtures.jpeg_file_fixture(tmp_dir)
    {:ok, first} = Properties.add_photo(scope, draft.id, %{path: path})
    {:ok, second} = Properties.add_photo(scope, draft.id, %{path: path})

    assert {:ok, _draft} = Properties.delete_draft(scope, draft.id)

    assert Repo.aggregate(Photo, :count) == 0
    refute File.exists?(stored_path(first))
    refute File.exists?(stored_path(second))
  end

  test "a clear height, floor load or service charge above its limit is refused, and the limit is stored" do
    scope = AccountsFixtures.scope_fixture()

    assert {:error, changeset} =
             Properties.save_draft(scope, %{
               "name" => "Park",
               "clear_height_m" => "100.1",
               "floor_load_t_m2" => "1e30",
               "service_charge_pln_m2" => "1000,01"
             })

    assert errors_on(changeset) == %{
             clear_height_m: ["Najwyżej 100 m"],
             floor_load_t_m2: ["Najwyżej 100 t/m²"],
             service_charge_pln_m2: ["Najwyżej 1000 zł/m²"]
           }

    assert {:ok, draft} =
             Properties.save_draft(scope, %{
               "name" => "Park",
               "clear_height_m" => "100",
               "floor_load_t_m2" => "100",
               "service_charge_pln_m2" => "1000"
             })

    assert %Property{service_charge_pln_m2: service_charge} = Repo.reload!(draft)
    assert Decimal.equal?(service_charge, 1000)
  end

  @tag :tmp_dir
  test "a photo whose file cannot be removed still loses its row, and the failure is logged", %{
    tmp_dir: tmp_dir
  } do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    path = PhotoFixtures.jpeg_file_fixture(tmp_dir)
    {:ok, photo} = Properties.add_photo(scope, property.id, %{path: path})
    directory = property_uploads_dir(property)
    File.chmod!(directory, 0o555)

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assert {:ok, %Photo{}} = Properties.delete_photo(scope, photo.id)
      end)

    File.chmod!(directory, 0o755)

    assert log =~ "Photo file #{photo.storage_key} was not deleted: :eacces"
    assert Repo.reload(photo) == nil
    assert File.exists?(stored_path(photo))
  end

  test "Units of another Owner's Property named in the form are neither changed nor deleted" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    foreign_unit = PropertiesFixtures.unit_fixture(%{area_m2: 1_500})

    assert {:ok, _updated} =
             Properties.update_property(scope, property.id, %{
               "units" => %{
                 "0" => %{"id" => foreign_unit.id, "area_m2" => "900", "status" => "leased"}
               }
             })

    assert {:ok, _updated} =
             Properties.update_property(scope, property.id, %{
               "units" => %{"0" => %{"id" => foreign_unit.id}},
               "units_drop" => ["0", Integer.to_string(foreign_unit.id)]
             })

    assert {:ok, _updated} =
             Properties.update_property(scope, property.id, %{
               "units_drop" => [Integer.to_string(foreign_unit.id)]
             })

    assert %Unit{area_m2: 1_500, status: :available} = reloaded = Repo.reload!(foreign_unit)
    assert reloaded.property_id == foreign_unit.property_id
  end

  defp complete_property_attrs(overrides) do
    Map.merge(
      %{
        "name" => "Park Opole",
        "town" => "Opole",
        "voivodeship" => "opolskie",
        "status" => "available",
        "total_area_m2" => "10000",
        "available_area_m2" => "2000",
        "latitude" => "50.67",
        "longitude" => "17.92"
      },
      overrides
    )
  end

  defp complete_atom_attrs do
    %{
      town: "Opole",
      voivodeship: :opolskie,
      status: :available,
      total_area_m2: 10_000,
      latitude: 50.67,
      longitude: 17.92
    }
  end

  defp unit_labels(property_id) do
    Unit
    |> from(as: :unit)
    |> where([unit: unit], unit.property_id == ^property_id)
    |> order_by([unit: unit], asc: unit.position)
    |> select([unit: unit], {unit.label, unit.position})
    |> Repo.all()
  end

  defp photo_order(property_id) do
    Photo
    |> from(as: :photo)
    |> where([photo: photo], photo.property_id == ^property_id)
    |> order_by([photo: photo], asc: photo.position)
    |> select([photo: photo], {photo.id, photo.position})
    |> Repo.all()
  end

  defp stored_path(%Photo{storage_key: storage_key}),
    do: Path.join(Application.fetch_env!(:aware_rental, :uploads_dir), storage_key)

  defp property_uploads_dir(%Property{id: property_id}) do
    Path.join([
      Application.fetch_env!(:aware_rental, :uploads_dir),
      "properties",
      "#{property_id}"
    ])
  end

  test "paging through the Search list in pages gives every match exactly once, in the same order as one long page, for every sort order" do
    owner = PropertiesFixtures.owner_fixture()

    for rent <- [nil, "4.50", "4.50", nil, "3.90", "4.50", nil] do
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        name: "Park",
        base_rent_eur_m2: rent && Decimal.new(rent),
        available_area_m2: 3_000
      })
    end

    for sort <- [:match, :rent, :area, :date] do
      filter = %Filter{sort: sort}

      all_ids =
        filter |> Properties.list_properties(%{limit: 100, offset: 0}) |> Enum.map(& &1.id)

      paged_ids =
        for offset <- [0, 3, 6],
            property <- Properties.list_properties(filter, %{limit: 3, offset: offset}),
            do: property.id

      assert paged_ids == all_ids
      assert length(Enum.uniq(paged_ids)) == 7
    end
  end

  test "a Property's position is its index in the full ordered list for every Property, every sort order, with and without a map area" do
    owner = PropertiesFixtures.owner_fixture()
    area = MapArea.new(%{west: 16.0, south: 50.0, east: 22.0, north: 53.0})

    for %{voivodeship: voivodeship, latitude: latitude, longitude: longitude} <- [
          %{voivodeship: :mazowieckie, latitude: 52.23, longitude: 21.01},
          %{voivodeship: :dolnoslaskie, latitude: 51.11, longitude: 17.03},
          %{voivodeship: :pomorskie, latitude: 54.35, longitude: 18.65}
        ],
        %{status: status, completion_date: completion_date} <- [
          %{status: :available, completion_date: nil},
          %{status: :under_construction, completion_date: ~D[2027-03-01]},
          %{status: :planned, completion_date: nil},
          %{status: :planned, completion_date: ~D[2027-03-01]}
        ],
        %{name: name, rent: rent, available_area_m2: available_area_m2} <- [
          %{name: "Park B", rent: "4.50", available_area_m2: 3_000},
          %{name: "Park A", rent: nil, available_area_m2: nil},
          %{name: "Park B", rent: "3.90", available_area_m2: 3_000}
        ] do
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        name: name,
        voivodeship: voivodeship,
        latitude: latitude,
        longitude: longitude,
        status: status,
        completion_date: completion_date,
        base_rent_eur_m2: rent && Decimal.new(rent),
        total_area_m2: 10_000,
        available_area_m2: available_area_m2
      })
    end

    for sort <- [:match, :rent, :area, :date], bounds <- [nil, area] do
      filter = %Filter{sort: sort}

      all_ids =
        filter
        |> Properties.list_properties(%{limit: 100, offset: 0, bounds: bounds})
        |> Enum.map(& &1.id)

      positions = Enum.map(all_ids, &Properties.position_of(filter, %{bounds: bounds}, &1))

      assert length(all_ids) == if(bounds, do: 24, else: 36)
      assert positions == Enum.to_list(0..(length(all_ids) - 1))
    end
  end

  test "a filter matches a published Property that meets it, and not one filtered out, a draft or an unknown id" do
    owner = PropertiesFixtures.owner_fixture()
    match = PropertiesFixtures.property_fixture(%{owner: owner, voivodeship: :mazowieckie})
    elsewhere = PropertiesFixtures.property_fixture(%{owner: owner, voivodeship: :slaskie})
    draft = PropertiesFixtures.draft_property_fixture(%{owner: owner})
    filter = %Filter{voivodeship: :mazowieckie}

    assert Properties.matches?(filter, %{}, match.id)
    refute Properties.matches?(filter, %{}, elsewhere.id)
    refute Properties.matches?(%Filter{}, %{}, draft.id)
    refute Properties.matches?(%Filter{}, %{}, match.id + elsewhere.id + draft.id + 1000)
  end

  test "a Property's position within a map area counts only the Properties inside it" do
    owner = PropertiesFixtures.owner_fixture()
    area = MapArea.new(%{west: 20.5, south: 52.0, east: 21.5, north: 52.5})

    PropertiesFixtures.property_fixture(%{
      owner: owner,
      name: "A Wrocław",
      latitude: 51.11,
      longitude: 17.03
    })

    first_inside =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        name: "B Warszawa",
        latitude: 52.23,
        longitude: 21.01
      })

    second_inside =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        name: "C Warszawa",
        latitude: 52.25,
        longitude: 21.05
      })

    assert Properties.position_of(%Filter{}, %{bounds: area}, first_inside.id) == 0
    assert Properties.position_of(%Filter{}, %{bounds: area}, second_inside.id) == 1
    assert Properties.position_of(%Filter{}, %{}, second_inside.id) == 2
  end

  test "a Property filtered out, outside the map area, a draft or an unknown id has no position" do
    owner = PropertiesFixtures.owner_fixture()
    area = MapArea.new(%{west: 20.5, south: 52.0, east: 21.5, north: 52.5})

    elsewhere =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        voivodeship: :slaskie,
        latitude: 50.26,
        longitude: 19.02
      })

    draft = PropertiesFixtures.draft_property_fixture(%{owner: owner})

    assert Properties.position_of(%Filter{voivodeship: :mazowieckie}, %{}, elsewhere.id) == nil
    assert Properties.position_of(%Filter{}, %{bounds: area}, elsewhere.id) == nil
    assert Properties.position_of(%Filter{}, %{}, draft.id) == nil
    assert Properties.position_of(%Filter{}, %{}, elsewhere.id + draft.id + 1000) == nil
  end

  @tag :tmp_dir
  test "each listed Property carries its first photo by position as its cover photo, fetched for the whole page in one query, and no photos list",
       %{tmp_dir: tmp_dir} do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    path = PhotoFixtures.jpeg_file_fixture(tmp_dir)

    [with_photos, without_photos, other_with_photos] =
      for name <- ["A", "B", "C"],
          do: PropertiesFixtures.property_fixture(%{owner: owner, name: name})

    [_first, second] =
      for _photo <- 1..2 do
        {:ok, photo} = Properties.add_photo(scope, with_photos.id, %{path: path})
        photo
      end

    {:ok, _moved} = Properties.move_photo(scope, second.id, :up)
    {:ok, other_photo} = Properties.add_photo(scope, other_with_photos.id, %{path: path})

    query_count =
      count_repo_queries(fn -> Properties.list_properties(%Filter{}, %{limit: 1, offset: 0}) end)

    page_query_count =
      count_repo_queries(fn -> Properties.list_properties(%Filter{}, %{limit: 3, offset: 0}) end)

    listed = Properties.list_properties(%Filter{}, %{limit: 3, offset: 0})

    assert Enum.map(listed, &{&1.id, &1.cover_photo && &1.cover_photo.id}) == [
             {with_photos.id, second.id},
             {without_photos.id, nil},
             {other_with_photos.id, other_photo.id}
           ]

    assert Enum.all?(listed, &match?(%Ecto.Association.NotLoaded{}, &1.photos))

    assert query_count == 2
    assert page_query_count == 2
  end

  @tag :tmp_dir
  test "a published Property looked up by id carries its first photo as its cover photo and no photos list",
       %{tmp_dir: tmp_dir} do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    path = PhotoFixtures.jpeg_file_fixture(tmp_dir)
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    {:ok, first} = Properties.add_photo(scope, property.id, %{path: path})
    {:ok, _second} = Properties.add_photo(scope, property.id, %{path: path})

    found = Properties.get_published_property(property.id)

    assert found.cover_photo.id == first.id
    assert %Ecto.Association.NotLoaded{} = found.photos
  end

  test "a map area lists and counts only the Properties inside it" do
    owner = PropertiesFixtures.owner_fixture()

    warsaw =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        name: "Warszawa",
        latitude: 52.23,
        longitude: 21.01
      })

    PropertiesFixtures.property_fixture(%{
      owner: owner,
      name: "Wrocław",
      latitude: 51.11,
      longitude: 17.03
    })

    area = MapArea.new(%{west: 20.5, south: 52.0, east: 21.5, north: 52.5})

    assert %Filter{}
           |> Properties.list_properties(%{limit: 10, offset: 0, bounds: area})
           |> Enum.map(& &1.id) == [warsaw.id]

    assert Properties.count_properties(%Filter{}, %{bounds: area}) == 1
    assert Properties.count_properties(%Filter{}, %{bounds: nil}) == 2
  end

  test "the count honours the filters and leaves out drafts" do
    PropertiesFixtures.property_fixture(%{voivodeship: :mazowieckie, heating: true})
    PropertiesFixtures.property_fixture(%{voivodeship: :mazowieckie, heating: false})
    PropertiesFixtures.property_fixture(%{voivodeship: :slaskie, heating: true})
    PropertiesFixtures.draft_property_fixture()

    assert Properties.count_properties(%Filter{}, %{}) == 3
    assert Properties.count_properties(%Filter{heating: true}, %{today: @today}) == 2

    assert Properties.count_properties(%Filter{voivodeship: :mazowieckie, heating: true}, %{}) ==
             1
  end

  test "the map points are every matching published Property's id, name, status and coordinates" do
    first =
      PropertiesFixtures.property_fixture(%{
        name: "Alfa",
        status: :under_construction,
        latitude: 51.11,
        longitude: 17.03,
        heating: true
      })

    second =
      PropertiesFixtures.property_fixture(%{
        name: "Beta",
        status: :planned,
        latitude: 50.26,
        longitude: 19.02,
        heating: true
      })

    PropertiesFixtures.property_fixture(%{name: "Zimna", heating: false})
    PropertiesFixtures.draft_property_fixture()

    assert Properties.list_map_points(%Filter{heating: true}, @today) == [
             %{
               id: first.id,
               name: "Alfa",
               status: :under_construction,
               latitude: 51.11,
               longitude: 17.03
             },
             %{id: second.id, name: "Beta", status: :planned, latitude: 50.26, longitude: 19.02}
           ]
  end

  test "the bounding box spans every matching Property, and there is none without a match" do
    PropertiesFixtures.property_fixture(%{latitude: 51.11, longitude: 17.03})
    PropertiesFixtures.property_fixture(%{latitude: 54.35, longitude: 18.65})
    PropertiesFixtures.property_fixture(%{latitude: 50.06, longitude: 19.94})

    assert Properties.bounding_box(%Filter{}, @today) == %{
             west: 17.03,
             south: 50.06,
             east: 19.94,
             north: 54.35
           }

    assert Properties.bounding_box(%Filter{voivodeship: :opolskie}, @today) == nil
  end

  test "a published Property is found by integer or string id; a draft, an unknown, malformed or unstorable id is not" do
    property = PropertiesFixtures.property_fixture(%{name: "Park Pruszków"})
    draft = PropertiesFixtures.draft_property_fixture()

    assert %Property{name: "Park Pruszków"} = Properties.get_published_property(property.id)

    assert %Property{name: "Park Pruszków"} =
             Properties.get_published_property(Integer.to_string(property.id))

    for id <- [
          draft.id,
          property.id + 1000,
          "12abc",
          1.5,
          nil,
          "99999999999999999999",
          99_999_999_999_999_999_999
        ] do
      assert Properties.get_published_property(id) == nil
    end
  end

  test "a Property stores up to four distances, each a place and a distance, trimmed, and drops blank pairs" do
    scope = AccountsFixtures.scope_fixture()

    assert {:ok, draft} =
             Properties.save_draft(scope, %{
               "name" => "Park",
               "distances" => %{
                 "0" => %{"place" => " Autostrada A2, węzeł Pruszków ", "distance" => "1,5 km"},
                 "1" => %{"place" => "", "distance" => " "},
                 "2" => %{"place" => "Centrum Warszawy", "distance" => "22 km"},
                 "3" => %{"place" => "", "distance" => ""}
               }
             })

    assert [
             %Distance{place: "Autostrada A2, węzeł Pruszków", distance: "1,5 km"},
             %Distance{place: "Centrum Warszawy", distance: "22 km"}
           ] = Repo.reload!(draft).distances
  end

  test "a Property without distances has an empty list of them" do
    property = PropertiesFixtures.property_fixture()

    assert Repo.reload!(property).distances == []
  end

  test "changing a Property's distances replaces them, and clearing every pair removes them all" do
    scope = AccountsFixtures.scope_fixture()

    {:ok, draft} =
      Properties.save_draft(scope, %{
        "name" => "Park",
        "distances" => %{"0" => %{"place" => "Lotnisko Chopina", "distance" => "19 km"}}
      })

    assert {:ok, _changed} =
             Properties.update_property(scope, draft.id, %{
               "distances" => %{"0" => %{"place" => "Kolej", "distance" => "Stacja w pobliżu"}}
             })

    assert [%Distance{place: "Kolej", distance: "Stacja w pobliżu"}] =
             Repo.reload!(draft).distances

    assert {:ok, _cleared} =
             Properties.update_property(scope, draft.id, %{
               "distances" => %{"0" => %{"place" => "", "distance" => ""}}
             })

    assert Repo.reload!(draft).distances == []
  end

  test "a distance needs both its place and its distance once either is given" do
    scope = AccountsFixtures.scope_fixture()

    assert {:error, changeset} =
             Properties.save_draft(scope, %{
               "name" => "Park",
               "distances" => %{
                 "0" => %{"place" => "Centrum Warszawy", "distance" => ""},
                 "1" => %{"place" => "", "distance" => "19 km"}
               }
             })

    assert errors_on(changeset) == %{
             distances: [%{distance: ["Uzupełnij to pole"]}, %{place: ["Uzupełnij to pole"]}]
           }

    assert Repo.aggregate(Property, :count) == 0
  end

  test "a distance's place is limited to 80 characters and its distance to 20, without control characters" do
    scope = AccountsFixtures.scope_fixture()

    assert {:error, changeset} =
             Properties.save_draft(scope, %{
               "name" => "Park",
               "distances" => %{
                 "0" => %{
                   "place" => String.duplicate("a", 81),
                   "distance" => String.duplicate("1", 21)
                 },
                 "1" => %{"place" => "Centrum\nWarszawy", "distance" => "22\u0007 km"}
               }
             })

    assert errors_on(changeset) == %{
             distances: [
               %{place: ["Najwyżej 80 znaków"], distance: ["Najwyżej 20 znaków"]},
               %{place: ["Usuń niedozwolone znaki"], distance: ["Usuń niedozwolone znaki"]}
             ]
           }
  end

  test "a Property takes at most four distances" do
    scope = AccountsFixtures.scope_fixture()

    distances =
      Map.new(0..4, fn index ->
        {Integer.to_string(index), %{"place" => "Miejsce #{index}", "distance" => "#{index} km"}}
      end)

    assert {:error, changeset} =
             Properties.save_draft(scope, %{"name" => "Park", "distances" => distances})

    assert %{distances: ["Najwyżej 4 odległości"]} = errors_on(changeset)
  end

  test "a crafted list of many blank distance pairs is refused without casting them" do
    scope = AccountsFixtures.scope_fixture()

    distances =
      Map.new(0..999, fn index ->
        {Integer.to_string(index), %{"place" => "", "distance" => ""}}
      end)

    assert {:error, changeset} =
             Properties.save_draft(scope, %{"name" => "Park", "distances" => distances})

    assert errors_on(changeset) == %{distances: ["Najwyżej 4 odległości"]}
  end

  test "a Property stores its headline, office fit-out and intended use, trimmed" do
    scope = AccountsFixtures.scope_fixture()

    {:ok, draft} =
      Properties.save_draft(scope, %{
        "name" => "Park",
        "headline" => " Blisko Warszawy, przy drodze do reszty kraju ",
        "office_fit_out" => "Aranżacja pod najemcę",
        "intended_use" => "Magazyn, lekka produkcja"
      })

    assert %Property{
             headline: "Blisko Warszawy, przy drodze do reszty kraju",
             office_fit_out: "Aranżacja pod najemcę",
             intended_use: "Magazyn, lekka produkcja"
           } = Repo.reload!(draft)
  end

  test "the headline is limited to 90 characters, office fit-out and intended use to 80, without control characters" do
    scope = AccountsFixtures.scope_fixture()

    assert {:error, changeset} =
             Properties.save_draft(scope, %{
               "name" => "Park",
               "headline" => String.duplicate("a", 91),
               "office_fit_out" => String.duplicate("a", 81),
               "intended_use" => "Magazyn\nprodukcja"
             })

    assert errors_on(changeset) == %{
             headline: ["Najwyżej 90 znaków"],
             office_fit_out: ["Najwyżej 80 znaków"],
             intended_use: ["Usuń niedozwolone znaki"]
           }
  end

  test "a Property stores up to eight buildings, each a name and an area, and drops blank pairs" do
    scope = AccountsFixtures.scope_fixture()

    {:ok, draft} =
      Properties.save_draft(scope, %{
        "name" => "Park",
        "buildings" => %{
          "0" => %{"name" => " Budynek A ", "area_m2" => "33700"},
          "1" => %{"name" => "", "area_m2" => ""},
          "2" => %{"name" => "Budynek B", "area_m2" => "13051"}
        }
      })

    assert [
             %Building{name: "Budynek A", area_m2: 33_700},
             %Building{name: "Budynek B", area_m2: 13_051}
           ] = Repo.reload!(draft).buildings

    assert {:ok, _cleared} =
             Properties.update_property(scope, draft.id, %{
               "buildings" => %{"0" => %{"name" => "", "area_m2" => ""}}
             })

    assert Repo.reload!(draft).buildings == []
  end

  test "a building needs both its name and a positive whole area, and a name of at most 40 characters" do
    scope = AccountsFixtures.scope_fixture()

    assert {:error, changeset} =
             Properties.save_draft(scope, %{
               "name" => "Park",
               "buildings" => %{
                 "0" => %{"name" => "Budynek A", "area_m2" => ""},
                 "1" => %{"name" => "", "area_m2" => "1000"},
                 "2" => %{"name" => "Budynek C", "area_m2" => "0"},
                 "3" => %{"name" => "Budynek D", "area_m2" => "-5"},
                 "4" => %{"name" => "Budynek E", "area_m2" => "dużo"},
                 "5" => %{"name" => String.duplicate("a", 41), "area_m2" => "100"},
                 "6" => %{"name" => "Budynek\u0007G", "area_m2" => "100"}
               }
             })

    assert errors_on(changeset) == %{
             buildings: [
               %{area_m2: ["Uzupełnij to pole"]},
               %{name: ["Uzupełnij to pole"]},
               %{area_m2: ["Podaj powierzchnię większą od zera"]},
               %{area_m2: ["Podaj powierzchnię większą od zera"]},
               %{area_m2: ["Nieprawidłowa wartość"]},
               %{name: ["Najwyżej 40 znaków"]},
               %{name: ["Usuń niedozwolone znaki"]}
             ]
           }
  end

  test "a Property takes at most eight buildings, and a crafted list of many pairs is refused" do
    scope = AccountsFixtures.scope_fixture()

    buildings = fn count ->
      Map.new(1..count, fn index ->
        {Integer.to_string(index), %{"name" => "Budynek #{index}", "area_m2" => "1000"}}
      end)
    end

    assert {:error, nine} =
             Properties.save_draft(scope, %{"name" => "Park", "buildings" => buildings.(9)})

    assert %{buildings: ["Najwyżej 8 budynków"]} = errors_on(nine)

    assert {:error, fifty} =
             Properties.save_draft(scope, %{"name" => "Park", "buildings" => buildings.(50)})

    assert errors_on(fifty) == %{buildings: ["Najwyżej 8 budynków"]}
  end

  defp count_repo_queries(run) do
    test_process = self()
    handler_id = {:repo_query_counter, make_ref()}

    :telemetry.attach(
      handler_id,
      [:aware_rental, :repo, :query],
      fn _event, _measurements, _metadata, _config ->
        if self() == test_process, do: send(test_process, :repo_query)
      end,
      nil
    )

    run.()
    :telemetry.detach(handler_id)
    drain_repo_queries(0)
  end

  defp drain_repo_queries(count) do
    receive do
      :repo_query -> drain_repo_queries(count + 1)
    after
      0 -> count
    end
  end
end
