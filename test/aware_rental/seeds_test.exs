defmodule AwareRental.SeedsTest do
  use AwareRental.DataCase, async: false

  alias AwareRental.Accounts
  alias AwareRental.Accounts.Scope
  alias AwareRental.Accounts.User
  alias AwareRental.Inquiries
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Inquiries.Message
  alias AwareRental.Owners.Owner
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.SpaceRequests
  alias AwareRental.SpaceRequests.SpaceRequest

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
    assert Repo.aggregate(Inquiry, :count) == 0
    assert Repo.aggregate(SpaceRequest, :count) == 0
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

  test "seeding a second time changes no Inquiry, message, Space Request, job or Property date" do
    Code.eval_file(@seeds_path)
    before = example_data_snapshot()
    Code.eval_file(@seeds_path)

    assert example_data_snapshot() == before
  end

  test "seeding a database that already has the example Properties adds the example conversations and dates" do
    Code.eval_file(@seeds_path)
    seeded = example_data_counts()
    Repo.delete_all(Message)
    Repo.delete_all(Inquiry)
    Repo.delete_all(SpaceRequest)
    Repo.update_all(Property, set: [availability_confirmed_on: nil, completion_date: nil])

    Code.eval_file(@seeds_path)

    assert example_data_counts() == seeded
    assert seeded.space_requests == 10
    assert seeded.inquiries > 0
  end

  test "seeding creates 10 example Space Requests from the last 30 days, enough for Demand shares" do
    Code.eval_file(@seeds_path)

    created_on =
      SpaceRequest |> Repo.all() |> Enum.map(&DateTime.to_date(&1.inserted_at)) |> Enum.uniq()

    assert length(created_on) == 10
    assert Enum.all?(created_on, &(Date.diff(Date.utc_today(), &1) in 1..29))

    assert %{total: 10, enough?: true} =
             SpaceRequests.demand_summary(%{voivodeship: nil, period: :days_30})
  end

  test "seeded Space Requests spread over Voivodeships, area bands, move-in bands and requirements" do
    Code.eval_file(@seeds_path)

    space_requests = Repo.all(SpaceRequest)

    assert space_requests |> Enum.uniq_by(& &1.voivodeship) |> length() == 10

    assert Enum.frequencies_by(space_requests, & &1.move_in) == %{
             now: 3,
             within_6_months: 3,
             within_12_months: 2,
             later: 2
           }

    assert Enum.frequencies_by(space_requests, &area_band/1) == %{
             under_2000: 1,
             from_2000_to_4999: 3,
             from_5000_to_9999: 2,
             from_10000: 4
           }

    assert space_requests
           |> Enum.flat_map(&SpaceRequest.requirement_keys/1)
           |> Enum.uniq()
           |> Enum.sort() ==
             Enum.sort(SpaceRequest.demand_requirements())
  end

  test "seeding gives the demo Owner the design's Inquiries of every kind and status" do
    Code.eval_file(@seeds_path)

    design_inquiries =
      demo_scope()
      |> demo_owner_inquiries()
      |> Enum.filter(&(&1.email in design_inquiry_emails()))
      |> Enum.map(&{&1.property.name, &1.kind, &1.status, &1.area_needed_m2, &1.move_in})
      |> Enum.sort()

    assert design_inquiries == [
             {"Panattoni Park Konotopa II", :message, :closed, 5000, :within_6_months},
             {"Panattoni Park Kraków East IV", :visit_request, :visit, 7000, :now},
             {"Panattoni Park Lublin IV", :message, :new, 12_000, :within_12_months},
             {"Panattoni Park Pruszków VI", :message, :taken_up, 2380, :now},
             {"Panattoni Park Pruszków VI", :space_request, :new, 2000, :now},
             {"Panattoni Park Łódź West I", :space_request, :qualified, 10_000, :within_6_months}
           ]
  end

  test "seeding gives the demo Owner one Inquiry with an Owner reply and one with a visit proposal" do
    Code.eval_file(@seeds_path)

    histories =
      demo_scope()
      |> demo_owner_inquiries()
      |> Enum.filter(fn inquiry -> Enum.any?(inquiry.messages, &(&1.author == :owner)) end)
      |> Enum.map(fn inquiry -> {inquiry.kind, Enum.map(inquiry.messages, & &1.author)} end)
      |> Enum.sort()

    assert histories == [message: [:tenant, :owner], visit_request: [:tenant, :owner]]
  end

  test "seeding gives the demo Owner one Inquiry with a Tenant Advisor and one with a hidden company" do
    Code.eval_file(@seeds_path)

    inquiries = demo_owner_inquiries(demo_scope())

    assert inquiries |> Enum.filter(&Inquiry.advisor_in_conversation?/1) |> Enum.map(& &1.email) ==
             ["j.michalak@dystrybutor-zywnosci.example"]

    assert inquiries
           |> Enum.filter(&(Inquiry.tenant_label(&1) == "Firma ukryta"))
           |> Enum.map(& &1.email) ==
             ["p.kaczmarczyk@kurier-miejski.example"]
  end

  test "seeding gives the demo Owner open Space Request Inquiries matched to its Properties" do
    Code.eval_file(@seeds_path)

    assert Inquiries.count_owner_matched_requests(demo_scope(), %{}) == 9
  end

  test "seeded example Inquiries use example email addresses only" do
    Code.eval_file(@seeds_path)

    emails =
      Inquiry
      |> Repo.all()
      |> Enum.flat_map(&[&1.email, &1.advisor_email])
      |> Enum.reject(&is_nil/1)

    assert emails != []
    assert Enum.all?(emails, &String.ends_with?(&1, ".example"))
  end

  test "seeded Inquiries and their messages are spread over the last weeks" do
    Code.eval_file(@seeds_path)

    inquiry_days =
      Inquiry
      |> Repo.all()
      |> Enum.map(&Date.diff(Date.utc_today(), DateTime.to_date(&1.inserted_at)))
      |> Enum.uniq()
      |> Enum.sort()

    assert inquiry_days == [0, 1, 2, 4, 6, 9, 12, 15, 18, 20, 22, 26]

    later_messages =
      Message
      |> from(as: :message)
      |> join(:inner, [message: message], inquiry in assoc(message, :inquiry), as: :inquiry)
      |> where([message: message, inquiry: inquiry], message.inserted_at < inquiry.inserted_at)
      |> Repo.aggregate(:count)

    assert later_messages == 0
  end

  test "seeding confirms the availability of every example Property available now, some more than 14 days ago" do
    Code.eval_file(@seeds_path)

    confirmed_days_ago =
      Property
      |> from(as: :property)
      |> where([property: property], property.status == :available)
      |> select([property: property], {property.name, property.availability_confirmed_on})
      |> Repo.all()
      |> Map.new(fn {name, confirmed_on} -> {name, Date.diff(Date.utc_today(), confirmed_on)} end)

    assert map_size(confirmed_days_ago) == 61
    assert confirmed_days_ago["Panattoni Park Pruszków VI"] == 7
    assert confirmed_days_ago["Panattoni Park Kraków East IV"] == 10
    assert confirmed_days_ago["Panattoni Park Lublin IV"] == 17
    assert Enum.count(confirmed_days_ago, fn {_name, days} -> days > 14 end) in 10..25
    assert Enum.count(confirmed_days_ago, fn {_name, days} -> days <= 14 end) >= 30
  end

  test "seeding gives the examples under construction or planned a completion date" do
    Code.eval_file(@seeds_path)

    completion_dates =
      Property
      |> from(as: :property)
      |> where([property: property], property.status in [:under_construction, :planned])
      |> order_by([property: property], property.name)
      |> select([property: property], {property.name, property.completion_date})
      |> Repo.all()

    today = Date.utc_today()

    assert completion_dates == [
             {"Panattoni Park Katowice Airport", Date.shift(today, month: 10)},
             {"Panattoni Park Rzeszów West II", Date.shift(today, month: 14)},
             {"Panattoni Park Skwierzyna", Date.shift(today, month: 18)}
           ]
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
    assert property.availability_confirmed_on == Date.add(Date.utc_today(), -7)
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

  test "seeding gives five example Properties their distances, Pruszków VI the four of the design" do
    Code.eval_file(@seeds_path)

    pruszkow =
      Property
      |> from(as: :property)
      |> where([property: property], property.name == "Panattoni Park Pruszków VI")
      |> Repo.one!()

    assert Enum.map(pruszkow.distances, &{&1.place, &1.distance}) == [
             {"Autostrada A2, węzeł Pruszków", "1,5 km"},
             {"Centrum Warszawy", "22 km"},
             {"Lotnisko Chopina", "19 km"},
             {"Kolej", "Stacja w pobliżu"}
           ]

    assert Property |> Repo.all() |> Enum.count(&(&1.distances != [])) == 5
  end

  test "seeding gives Pruszków VI the design's headline, buildings adding up to its total, fit-out and intended use" do
    Code.eval_file(@seeds_path)

    property =
      Property
      |> from(as: :property)
      |> where([property: property], property.name == "Panattoni Park Pruszków VI")
      |> Repo.one!()

    assert property.headline == "Blisko Warszawy, przy drodze do reszty kraju"

    assert Enum.map(property.buildings, &{&1.name, &1.area_m2}) == [
             {"Budynek A", 33_700},
             {"Budynek B", 13_051}
           ]

    assert property.buildings |> Enum.map(& &1.area_m2) |> Enum.sum() == property.total_area_m2
    assert property.office_fit_out == "Aranżacja pod najemcę"
    assert property.intended_use == "Magazyn, lekka produkcja"
  end

  defp demo_scope do
    "panel@awarerental.example"
    |> Accounts.get_user_by_email()
    |> Repo.preload(:owner)
    |> Scope.for_user()
  end

  defp demo_owner_inquiries(%Scope{owner: owner}) do
    Inquiry
    |> from(as: :inquiry)
    |> join(:inner, [inquiry: inquiry], property in assoc(inquiry, :property), as: :property)
    |> where([property: property], property.owner_id == ^owner.id)
    |> preload([:property, :messages])
    |> Repo.all()
  end

  defp design_inquiry_emails do
    [
      "k.zielinska@sklep-internetowy.example",
      "p.nowicki@lekka-produkcja.example",
      "a.wroblewska@chemia-dystrybucja.example",
      "m.sadowski@hurtownia-budowlana.example",
      "j.michalak@dystrybutor-zywnosci.example",
      "p.kaczmarczyk@kurier-miejski.example"
    ]
  end

  defp area_band(%SpaceRequest{area_min_m2: area}) when area < 2000, do: :under_2000
  defp area_band(%SpaceRequest{area_min_m2: area}) when area < 5000, do: :from_2000_to_4999
  defp area_band(%SpaceRequest{area_min_m2: area}) when area < 10_000, do: :from_5000_to_9999
  defp area_band(%SpaceRequest{}), do: :from_10000

  defp example_data_counts do
    %{
      inquiries: Repo.aggregate(Inquiry, :count),
      messages: Repo.aggregate(Message, :count),
      space_requests: Repo.aggregate(SpaceRequest, :count),
      confirmed:
        Property
        |> from(as: :property)
        |> where([property: property], not is_nil(property.availability_confirmed_on))
        |> Repo.aggregate(:count),
      with_completion_date:
        Property
        |> from(as: :property)
        |> where([property: property], not is_nil(property.completion_date))
        |> Repo.aggregate(:count)
    }
  end

  defp example_data_snapshot do
    %{
      inquiries:
        Inquiry |> Repo.all() |> Enum.map(&{&1.id, &1.status, &1.inserted_at}) |> Enum.sort(),
      messages: Message |> Repo.all() |> Enum.map(&{&1.id, &1.inserted_at}) |> Enum.sort(),
      space_requests:
        SpaceRequest |> Repo.all() |> Enum.map(&{&1.id, &1.inserted_at}) |> Enum.sort(),
      jobs: Repo.aggregate(Oban.Job, :count),
      property_dates:
        Property
        |> Repo.all()
        |> Enum.map(&{&1.id, &1.availability_confirmed_on, &1.completion_date})
        |> Enum.sort()
    }
  end
end
