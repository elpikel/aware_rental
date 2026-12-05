defmodule AwareRental.SeedsTest do
  use AwareRental.DataCase, async: false

  alias AwareRental.Accounts
  alias AwareRental.Accounts.User
  alias AwareRental.Owners.Owner
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit

  @seeds_path "priv/repo/seeds.exs"

  test "seeding refuses to run unless example seeding is switched on, and inserts nothing" do
    Application.put_env(:aware_rental, :seed_examples, false)
    on_exit(fn -> Application.put_env(:aware_rental, :seed_examples, true) end)

    assert_raise RuntimeError,
                 "Seeding example data is disabled here: set `config :aware_rental, :seed_examples, true` (only config/dev.exs and config/test.exs do). Never seed production.",
                 fn -> Code.eval_file(@seeds_path) end

    assert Repo.aggregate(Property, :count) == 0
    assert Repo.aggregate(Owner, :count) == 0
    assert Repo.aggregate(User, :count) == 0
  end

  test "seeding creates the 64 example Properties and their 13 distinct Owners" do
    Code.eval_file(@seeds_path)

    assert Repo.aggregate(Property, :count) == 64
    assert Repo.aggregate(Owner, :count) == 13
  end

  test "seeded Properties are published" do
    Code.eval_file(@seeds_path)

    unpublished =
      Property
      |> from(as: :property)
      |> where([property: property], is_nil(property.published_at))
      |> Repo.aggregate(:count)

    assert unpublished == 0
  end

  test "seeding a second time adds no Properties, Owners, Units or users" do
    Code.eval_file(@seeds_path)
    unit_ids = Unit |> Repo.all() |> Enum.map(& &1.id) |> Enum.sort()
    Code.eval_file(@seeds_path)

    assert Repo.aggregate(Property, :count) == 64
    assert Repo.aggregate(Owner, :count) == 13
    assert Unit |> Repo.all() |> Enum.map(& &1.id) |> Enum.sort() == unit_ids
    assert Repo.aggregate(User, :count) == 1
  end

  test "seeding creates the 11 example Units of four Panattoni Properties" do
    Code.eval_file(@seeds_path)

    units_by_property =
      Unit
      |> from(as: :unit)
      |> join(:inner, [unit: unit], property in assoc(unit, :property), as: :property)
      |> order_by([property: property, unit: unit], asc: property.name, asc: unit.id)
      |> select([property: property, unit: unit], %{
        property: property.name,
        area_m2: unit.area_m2,
        status: unit.status,
        tenant_name: unit.tenant_name,
        lease_end: unit.lease_end
      })
      |> Repo.all()
      |> Enum.group_by(& &1.property, &Map.delete(&1, :property))

    assert units_by_property == %{
             "Panattoni Park Katowice Airport" => [
               %{area_m2: 240_000, status: :in_preparation, tenant_name: nil, lease_end: nil}
             ],
             "Panattoni Park Kraków East IV" => [
               %{area_m2: 10_695, status: :leased, tenant_name: nil, lease_end: nil},
               %{area_m2: 7_275, status: :available, tenant_name: nil, lease_end: nil}
             ],
             "Panattoni Park Lublin IV" => [
               %{
                 area_m2: 14_200,
                 status: :leased,
                 tenant_name: "Najemca z motoryzacji",
                 lease_end: ~D[2029-12-01]
               },
               %{
                 area_m2: 9_400,
                 status: :leased,
                 tenant_name: "Producent suplementów",
                 lease_end: ~D[2028-03-01]
               },
               %{
                 area_m2: 15_789,
                 status: :leased,
                 tenant_name: "FMCG i opakowania",
                 lease_end: ~D[2029-06-01]
               },
               %{
                 area_m2: 12_913,
                 status: :negotiating,
                 tenant_name: "Rozmowy z jednym najemcą",
                 lease_end: nil
               }
             ],
             "Panattoni Park Pruszków VI" => [
               %{
                 area_m2: 18_900,
                 status: :leased,
                 tenant_name: "Najemca A, logistyka",
                 lease_end: ~D[2029-03-01]
               },
               %{
                 area_m2: 12_420,
                 status: :leased,
                 tenant_name: "Najemca B, e-commerce",
                 lease_end: ~D[2028-09-01]
               },
               %{area_m2: 2_380, status: :available, tenant_name: nil, lease_end: nil},
               %{
                 area_m2: 13_300,
                 status: :leased,
                 tenant_name: "Najemca C, produkcja",
                 lease_end: ~D[2030-06-01]
               }
             ]
           }
  end

  test "seeded Units set their Properties' available area and smallest Unit" do
    Code.eval_file(@seeds_path)

    figures =
      Property
      |> from(as: :property)
      |> where(
        [property: property],
        property.name in [
          "Panattoni Park Lublin IV",
          "Panattoni Park Kraków East IV",
          "Panattoni Park Katowice Airport"
        ]
      )
      |> order_by([property: property], property.name)
      |> select([property: property], %{
        available_area_m2: property.available_area_m2,
        smallest_unit_m2: property.smallest_unit_m2
      })
      |> Repo.all()

    assert figures == [
             %{available_area_m2: 0, smallest_unit_m2: nil},
             %{available_area_m2: 7_275, smallest_unit_m2: 7_275},
             %{available_area_m2: 0, smallest_unit_m2: nil}
           ]
  end

  test "seeding creates one approved demo sign-in for Panattoni" do
    Code.eval_file(@seeds_path)

    user =
      Accounts.get_user_by_email_and_password("panel@awarerental.example", "panel-demo-haslo-1")

    assert %User{name: "Konto demonstracyjne", phone: "+48 600 100 200"} = user
    assert Repo.preload(user, :owner).owner.name == "Panattoni"
    assert Repo.aggregate(User, :count) == 1
  end

  test "seeding stores each example Property with its Owner and details" do
    Code.eval_file(@seeds_path)

    property =
      Property
      |> from(as: :property)
      |> where([property: property], property.name == "Panattoni Park Pruszków VI")
      |> preload(:owner)
      |> Repo.one!()

    assert property.owner.name == "Panattoni"
    assert property.town == "Pruszków"
    assert property.voivodeship == :mazowieckie
    assert property.total_area_m2 == 46_751
    assert property.available_area_m2 == 2380
    assert property.status == :available
    assert property.summary == "1,5 km od A2, węzeł Pruszków"
    assert property.latitude == 52.17
    assert property.longitude == 20.81
    assert property.smallest_unit_m2 == 2380
    assert property.property_type == nil
    assert property.completion_date == nil
    assert Decimal.equal?(property.clear_height_m, "10")
    assert property.cold_storage == false
    assert property.heating == false
    assert property.base_rent_eur_m2 == nil
    assert property.address == "ul. Żytnia 67, Pruszków"
    assert property.office_area_m2 == 173
    assert property.column_grid == "12 × 22,5 m"
    assert Decimal.equal?(property.floor_load_t_m2, "5")
    assert property.fire_protection == "Tryskacze ESFR, klapy dymowe"
    assert property.loading == "Doki i bramy z poziomu zero"
    assert property.lighting == "LED, świetliki"
    assert property.certificate == "BREEAM Excellent"

    assert property.description ==
             "Dwa budynki klasy A przy węźle Pruszków na A2, na zachód od Warszawy. Park obsługuje stolicę, a autostradą A2 także Łódź i Poznań. Przygotowany pod magazynowanie i lekką produkcję, z pracownikami z aglomeracji warszawskiej."

    assert property.food_grade == false
    assert property.service_charge_pln_m2 == nil
    assert property.min_lease == nil
    assert property.availability_confirmed_on == nil
  end

  test "seeding marks the two small-Unit examples with their type" do
    Code.eval_file(@seeds_path)

    names =
      Property
      |> from(as: :property)
      |> where([property: property], property.property_type == :small_units)
      |> order_by([property: property], property.name)
      |> select([property: property], property.name)
      |> Repo.all()

    assert names == ["Multipark Gdańsk", "SPACEPLUS Warsaw"]
  end

  test "seeding gives example Properties without a named Owner the placeholder Owner" do
    Code.eval_file(@seeds_path)

    property =
      Property
      |> from(as: :property)
      |> where([property: property], property.name == "SPACEPLUS Warsaw")
      |> preload(:owner)
      |> Repo.one!()

    assert property.owner.name == "Właściciel przykładowy"
  end

  test "seeded Properties span 12 Voivodeships and are mostly available" do
    Code.eval_file(@seeds_path)

    properties = Repo.all(Property)

    assert properties |> Enum.uniq_by(& &1.voivodeship) |> length() == 12

    assert Enum.frequencies_by(properties, & &1.status) == %{
             available: 61,
             under_construction: 1,
             planned: 2
           }
  end
end
