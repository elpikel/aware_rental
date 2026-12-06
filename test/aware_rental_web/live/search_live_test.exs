defmodule AwareRentalWeb.SearchLiveTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.PropertiesFixtures
  import Phoenix.LiveViewTest

  alias AwareRental.Accounts.Scope
  alias AwareRental.PhotoFixtures
  alias AwareRental.Properties
  alias AwareRental.Properties.Property
  alias AwareRental.Storage
  alias AwareRentalWeb.HeadTags

  @nbsp "\u00A0"

  test "a visitor opening the home page sees the Search screen with the Properties list and the map area",
       %{conn: conn} do
    property = property_fixture(%{name: "Panattoni Park Łódź"})

    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(view, "#properties")
    assert has_element?(view, "#properties-#{property.id}", "Panattoni Park Łódź")
    assert has_element?(view, "section#map-panel[aria-label='Mapa']")
  end

  test "a Property row shows the thumbnail beside name, town and Voivodeship, and status, with areas, smallest Unit and base rent below",
       %{conn: conn} do
    property =
      property_fixture(%{
        name: "Panattoni Park Wrocław",
        town: "Wrocław",
        voivodeship: :dolnoslaskie,
        status: :under_construction,
        total_area_m2: 46_751,
        available_area_m2: 2_380,
        smallest_unit_m2: 1_000,
        base_rent_eur_m2: Decimal.new("4.2")
      })

    {:ok, view, _html} = live(conn, ~p"/")

    row = "#properties-#{property.id}"
    assert has_element?(view, "#{row} [data-role='name']", "Panattoni Park Wrocław")
    assert has_element?(view, "#{row} [data-role='location']", "Wrocław · dolnośląskie")
    assert has_element?(view, "#{row} [data-role='status']", "W budowie")

    assert has_element?(
             view,
             "#select-properties-#{property.id} > [data-role='heading'] [data-role='name']"
           )

    assert has_element?(
             view,
             "#select-properties-#{property.id} > [data-role='heading'] [data-role='thumbnail-placeholder']"
           )

    assert has_element?(view, "#select-properties-#{property.id} > [data-role='facts']")

    assert row_facts(view, property) == [
             "Całkowita: 46#{@nbsp}751#{@nbsp}m²",
             "Dostępne: 2#{@nbsp}380#{@nbsp}m²",
             "Moduły od 1#{@nbsp}000#{@nbsp}m²",
             "Czynsz: 4,20#{@nbsp}€/m²"
           ]
  end

  test "a Property row without a base rent or smallest Unit shows only the areas",
       %{conn: conn} do
    property =
      property_fixture(%{
        total_area_m2: 12_000,
        available_area_m2: 3_000,
        smallest_unit_m2: nil,
        base_rent_eur_m2: nil
      })

    {:ok, view, _html} = live(conn, ~p"/")

    assert row_facts(view, property) == [
             "Całkowita: 12#{@nbsp}000#{@nbsp}m²",
             "Dostępne: 3#{@nbsp}000#{@nbsp}m²"
           ]
  end

  test "a Property row with a base rent but no smallest Unit shows the rent after the areas",
       %{conn: conn} do
    property =
      property_fixture(%{
        total_area_m2: 12_000,
        available_area_m2: 3_000,
        base_rent_eur_m2: Decimal.new("3.95")
      })

    {:ok, view, _html} = live(conn, ~p"/")

    assert row_facts(view, property) == [
             "Całkowita: 12#{@nbsp}000#{@nbsp}m²",
             "Dostępne: 3#{@nbsp}000#{@nbsp}m²",
             "Czynsz: 3,95#{@nbsp}€/m²"
           ]
  end

  test "a Property with no available area shows Na zapytanie instead", %{conn: conn} do
    property = property_fixture(%{available_area_m2: nil})

    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(
             view,
             "#properties-#{property.id} [data-role='available-area']",
             "Dostępne: Na zapytanie"
           )
  end

  test "Wyniki shows the number of Properties", %{conn: conn} do
    property_fixture()
    property_fixture()
    property_fixture()

    {:ok, view, _html} = live(conn, ~p"/")

    assert view
           |> element("#results-count")
           |> render()
           |> LazyHTML.from_fragment()
           |> LazyHTML.text()
           |> String.trim() == "Wyniki: 3"
  end

  test "with no Properties the list says there are none and has no rows", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(view, "#properties-empty", "Brak nieruchomości.")
    assert has_element?(view, "#results-count", "Wyniki: 0")
    refute has_element?(view, "#properties > div")
  end

  test "on arrival no Property is selected and the map is told there is no selection",
       %{conn: conn} do
    first = property_fixture(%{name: "Alfa Park", voivodeship: :dolnoslaskie})
    second = property_fixture(%{name: "Beta Park", voivodeship: :slaskie})

    {:ok, view, _html} = live(conn, ~p"/")

    refute has_element?(view, "#properties > [data-selected]")
    assert has_element?(view, "#select-properties-#{first.id}[aria-pressed='false']")
    assert has_element?(view, "#select-properties-#{second.id}[aria-pressed='false']")
    assert_push_event(view, "points_changed", %{selected: nil})
  end

  test "clicking another row selects it, unselects the previous one and highlights its row",
       %{conn: conn} do
    first = property_fixture(%{name: "Alfa Park", voivodeship: :dolnoslaskie})

    second =
      property_fixture(%{
        name: "Beta Park",
        voivodeship: :slaskie,
        status: :planned,
        available_area_m2: nil
      })

    {:ok, view, _html} = live(conn, ~p"/")

    view |> element("#select-properties-#{second.id}") |> render_click()

    assert has_element?(
             view,
             "#properties-#{second.id}[data-selected] #select-properties-#{second.id}[aria-pressed='true']"
           )

    assert has_element?(view, "#select-properties-#{first.id}[aria-pressed='false']")
    refute has_element?(view, "#properties-#{first.id}[data-selected]")
    assert has_element?(view, "#properties > [data-selected] [data-role='name']", "Beta Park")
    assert has_element?(view, "#properties > [data-selected] [data-role='status']", "Planowane")

    assert has_element?(
             view,
             "#properties > [data-selected] [data-role='available-area']",
             "Dostępne: Na zapytanie"
           )
  end

  test "selecting an unknown or malformed id changes nothing", %{conn: conn} do
    first = property_fixture(%{name: "Alfa Park", voivodeship: :dolnoslaskie})
    other = property_fixture(%{name: "Beta Park", voivodeship: :slaskie})

    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#select-properties-#{first.id}") |> render_click()

    render_click(view, "select_property", %{"id" => "#{first.id + other.id + 1000}"})
    render_click(view, "select_property", %{"id" => "not-an-id"})

    assert has_element?(
             view,
             "#properties-#{first.id}[data-selected] #select-properties-#{first.id}[aria-pressed='true']"
           )

    assert has_element?(view, "#select-properties-#{other.id}[aria-pressed='false']")
    assert has_element?(view, "#properties > [data-selected] [data-role='name']", "Alfa Park")
  end

  test "the map is told the address of the matching points, their bounding box and the selection",
       %{conn: conn} do
    property_fixture(%{
      name: "Alfa Park",
      voivodeship: :dolnoslaskie,
      latitude: 51.11,
      longitude: 17.03
    })

    property_fixture(%{
      name: "Beta Park",
      voivodeship: :slaskie,
      latitude: 50.26,
      longitude: 19.02
    })

    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(
             view,
             "#map-panel #property-map[phx-hook='PropertyMap'][phx-update='ignore'][data-selectable][data-reports-moves]"
           )

    assert_push_event(view, "points_changed", payload)

    assert payload == %{
             url: "/mapa/punkty.json",
             points: nil,
             bbox: [17.03, 50.26, 19.02, 51.11],
             selected: nil,
             refit: false
           }
  end

  test "the map element carries no points or selection of its own", %{conn: conn} do
    property_fixture(%{name: "Alfa Park"})

    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(view, "#property-map")
    refute has_element?(view, "#property-map[data-points]")
    refute has_element?(view, "#property-map[data-selected]")
  end

  test "when the Search screen connects with no Properties the map is told there is no bounding box and no selection",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert_push_event(view, "points_changed", payload)

    assert payload == %{
             url: "/mapa/punkty.json",
             points: nil,
             bbox: nil,
             selected: nil,
             refit: false
           }

    refute_push_event(view, "property_selected", %{})
  end

  test "the legend names the three statuses and the bubble of several Properties", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    labels =
      view
      |> element("#map-panel #map-legend")
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("li")
      |> Enum.map(&(&1 |> LazyHTML.text() |> String.split() |> Enum.join(" ")))

    assert labels == ["Dostępne od zaraz", "W budowie", "Planowane", "12 Kilka nieruchomości"]
  end

  test "clicking a Property's point on the map selects and highlights its row",
       %{conn: conn} do
    first = property_fixture(%{name: "Alfa Park", voivodeship: :dolnoslaskie})
    second = property_fixture(%{name: "Beta Park", voivodeship: :slaskie})

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => second.id, "from" => "map"})

    assert has_element?(
             view,
             "#properties-#{second.id}[data-selected] #select-properties-#{second.id}[aria-pressed='true']"
           )

    assert has_element?(view, "#select-properties-#{first.id}[aria-pressed='false']")
    assert has_element?(view, "#properties > [data-selected] [data-role='name']", "Beta Park")
  end

  test "a map selection with the id as a string also selects the Property", %{conn: conn} do
    property_fixture(%{name: "Alfa Park", voivodeship: :dolnoslaskie})
    second = property_fixture(%{name: "Beta Park", voivodeship: :slaskie})

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => Integer.to_string(second.id), "from" => "map"})

    assert has_element?(
             view,
             "#properties-#{second.id}[data-selected] #select-properties-#{second.id}[aria-pressed='true']"
           )

    assert has_element?(view, "#properties > [data-selected] [data-role='name']", "Beta Park")
  end

  test "clicking a row tells the map which Property is selected", %{conn: conn} do
    property_fixture(%{name: "Alfa Park", voivodeship: :dolnoslaskie})
    second = property_fixture(%{name: "Beta Park", voivodeship: :slaskie})
    second_id = second.id

    {:ok, view, _html} = live(conn, ~p"/")

    view |> element("#select-properties-#{second.id}") |> render_click()

    assert_push_event(view, "property_selected", %{id: ^second_id})
  end

  test "clicking a point on the map tells the map which Property is selected", %{conn: conn} do
    property_fixture(%{name: "Alfa Park", voivodeship: :dolnoslaskie})
    second = property_fixture(%{name: "Beta Park", voivodeship: :slaskie})
    second_id = second.id

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => second.id, "from" => "map"})

    assert_push_event(view, "property_selected", %{id: ^second_id, card: card})

    assert card == %{
             photo: nil,
             status: "Dostępne od zaraz",
             location: "#{second.town} · śląskie",
             total_area:
               "Całkowita: #{AwareRentalWeb.PropertyComponents.format_area(second.total_area_m2)}",
             available_area:
               "Dostępne: #{AwareRentalWeb.PropertyComponents.format_area(second.available_area_m2)}",
             path: "/nieruchomosci/#{second.id}-beta-park"
           }
  end

  test "selecting a row sends the map the same card as a point clicked on the map", %{conn: conn} do
    property = property_fixture(%{name: "Alfa Park", voivodeship: :dolnoslaskie})

    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#select-properties-#{property.id}") |> render_click()

    assert_push_event(view, "property_selected", %{card: card})
    assert card.path == "/nieruchomosci/#{property.id}-alfa-park"
    assert card.status == "Dostępne od zaraz"
  end

  test "the sort select heading the list orders the list and keeps the filters", %{conn: conn} do
    property_fixture(%{name: "Mały Park", voivodeship: :mazowieckie, total_area_m2: 5_000})
    property_fixture(%{name: "Duży Park", voivodeship: :mazowieckie, total_area_m2: 90_000})

    {:ok, view, _html} = live(conn, ~p"/?woj=mazowieckie")

    assert has_element?(view, "#list-header #list-results-count")
    refute has_element?(view, "#list-results-count[aria-live]")

    view |> form("#list-sort", list_sort: %{sort: "area"}) |> render_change()

    assert_patch(view, "/?sort=area&woj=mazowieckie")
    assert has_element?(view, "#list_sort_sort option[value='area'][selected]")
    assert has_element?(view, "#filter_sort option[value='area'][selected]")
  end

  test "selecting on the map or in the list puts the Property in the address, keeping the filters",
       %{conn: conn} do
    first = property_fixture(%{name: "Alfa Park", voivodeship: :mazowieckie})
    second = property_fixture(%{name: "Beta Park", voivodeship: :mazowieckie})

    {:ok, view, _html} = live(conn, ~p"/?woj=mazowieckie&sort=area")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => first.id, "from" => "map"})

    assert_patch(view, "/?nieruchomosc=#{first.id}&sort=area&woj=mazowieckie")

    view |> element("#select-properties-#{second.id}") |> render_click()

    assert_patch(view, "/?nieruchomosc=#{second.id}&sort=area&woj=mazowieckie")
    assert ids(view, "#properties > [data-selected]") == ["properties-#{second.id}"]
  end

  test "on a Voivodeship landing page the selection is added to the landing address", %{
    conn: conn
  } do
    property = property_fixture(%{name: "Alfa Park", voivodeship: :pomorskie})

    {:ok, view, _html} = live(conn, ~p"/magazyny/pomorskie")
    view |> element("#select-properties-#{property.id}") |> render_click()

    assert_patch(view, "/magazyny/pomorskie?nieruchomosc=#{property.id}")
  end

  test "an address with a selected Property sends the map that Property's card", %{conn: conn} do
    property = property_fixture(%{name: "Alfa Park", voivodeship: :pomorskie})
    property_id = property.id

    {:ok, view, _html} = live(conn, ~p"/?nieruchomosc=#{property.id}")

    assert_push_event(view, "points_changed", %{selected: %{id: ^property_id, card: card}})
    assert card.path == "/nieruchomosci/#{property.id}-alfa-park"
  end

  test "a map selection without an id, or with a malformed or unknown id, changes nothing and tells the map nothing",
       %{conn: conn} do
    first = property_fixture(%{name: "Alfa Park", voivodeship: :dolnoslaskie})
    other = property_fixture(%{name: "Beta Park", voivodeship: :slaskie})
    draft = draft_property_fixture()
    first_id = first.id
    draft_id = draft.id

    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#select-properties-#{first.id}") |> render_click()
    assert_push_event(view, "property_selected", %{id: ^first_id})

    map = element(view, "#property-map")
    render_hook(map, "select_property", %{"from" => "map"})
    render_hook(map, "select_property", %{"id" => draft.id, "from" => "map"})
    render_hook(map, "select_property", %{"id" => "12abc", "from" => "map"})
    render_hook(map, "select_property", %{"id" => 1.5, "from" => "map"})
    render_hook(map, "select_property", %{"id" => first.id + other.id + 1000, "from" => "map"})

    refute_push_event(view, "property_selected", %{id: ^draft_id})
    assert ids(view, "#properties > [data-selected]") == ["properties-#{first.id}"]

    assert has_element?(
             view,
             "#properties-#{first.id}[data-selected] #select-properties-#{first.id}[aria-pressed='true']"
           )

    assert has_element?(view, "#select-properties-#{other.id}[aria-pressed='false']")
    assert has_element?(view, "#properties > [data-selected] [data-role='name']", "Alfa Park")
    refute_push_event(view, "property_selected", %{})
  end

  test "picking a Voivodeship alone lists only its Properties, updates Wyniki and opens its landing page",
       %{conn: conn} do
    warsaw = property_fixture(%{name: "Park Warszawa", voivodeship: :mazowieckie})
    wroclaw = property_fixture(%{name: "Park Wrocław", voivodeship: :dolnoslaskie})

    {:ok, view, _html} = live(conn, ~p"/")

    view |> form("#filters", filter: %{voivodeship: "mazowieckie"}) |> render_change()

    assert_patch(view, "/magazyny/mazowieckie")
    assert listed_names(view) == ["Park Warszawa"]
    assert has_element?(view, "#properties-#{warsaw.id}")
    refute has_element?(view, "#properties-#{wroclaw.id}")
    assert results_count(view) == "Wyniki: 1"
  end

  test "ticking Chłodnia lists only Properties with cold storage and puts it in the address",
       %{conn: conn} do
    property_fixture(%{name: "Mroźnia", cold_storage: true})
    property_fixture(%{name: "Sucha hala", cold_storage: false})

    {:ok, view, _html} = live(conn, ~p"/")

    view |> form("#filters", filter: %{cold_storage: "true"}) |> render_change()

    assert_patch(view, "/?chlodnia=true")
    assert listed_names(view) == ["Mroźnia"]
    assert results_count(view) == "Wyniki: 1"
  end

  test "sorting by rent lists the lowest rent first and Properties without a rent last",
       %{conn: conn} do
    property_fixture(%{name: "Alfa bez czynszu", base_rent_eur_m2: nil})
    property_fixture(%{name: "Beta 4.50", base_rent_eur_m2: Decimal.new("4.50")})
    property_fixture(%{name: "Gamma 3.90", base_rent_eur_m2: Decimal.new("3.90")})

    {:ok, view, _html} = live(conn, ~p"/")

    view |> form("#filters", filter: %{sort: "rent"}) |> render_change()

    assert_patch(view, "/?sort=rent")
    assert listed_names(view) == ["Gamma 3.90", "Beta 4.50", "Alfa bez czynszu"]
  end

  test "the advanced filters are hidden on a plain load and the toggle button shows them",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(view, "#advanced-filters.hidden")
    assert has_element?(view, "#toggle-advanced[aria-expanded='false'][phx-click]")
    assert has_element?(view, "#toggle-advanced-show-label:not(.hidden)", "Filtry zaawansowane")
    assert has_element?(view, "#toggle-advanced-hide-label.hidden", "Ukryj zaawansowane")

    [click_command] =
      view
      |> element("#toggle-advanced")
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.attribute("phx-click")

    assert click_command =~ "#advanced-filters"
  end

  test "the advanced filters are shown when the address has an advanced filter",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/?ogrzewanie=true")

    assert has_element?(view, "#advanced-filters")
    refute has_element?(view, "#advanced-filters.hidden")
    assert has_element?(view, "#toggle-advanced[aria-expanded='true']")
    assert has_element?(view, "#toggle-advanced-show-label.hidden")
    assert has_element?(view, "#toggle-advanced-hide-label:not(.hidden)", "Ukryj zaawansowane")
    assert has_element?(view, "#filter_heating[checked]")
  end

  test "two filters combine so the list, Wyniki and the map points show only Properties meeting both",
       %{conn: conn} do
    property_fixture(%{
      name: "Ciepła Warszawa",
      voivodeship: :mazowieckie,
      heating: true,
      status: :available,
      latitude: 52.2,
      longitude: 21.0
    })

    property_fixture(%{name: "Zimna Warszawa", voivodeship: :mazowieckie, heating: false})
    property_fixture(%{name: "Ciepły Wrocław", voivodeship: :dolnoslaskie, heating: true})

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> form("#filters", filter: %{voivodeship: "mazowieckie", heating: "true"})
    |> render_change()

    assert_patch(view, "/?ogrzewanie=true&woj=mazowieckie")
    assert listed_names(view) == ["Ciepła Warszawa"]
    assert results_count(view) == "Wyniki: 1"

    assert_push_event(view, "points_changed", %{url: "/mapa/punkty.json"})
    assert_push_event(view, "points_changed", payload)

    assert payload == %{
             url: "/mapa/punkty.json?ogrzewanie=true&woj=mazowieckie",
             points: nil,
             bbox: [21.0, 52.2, 21.0, 52.2],
             selected: nil,
             refit: false
           }
  end

  test "Wyczyść returns every filter and the sort order to their defaults", %{conn: conn} do
    property_fixture(%{name: "Park Warszawa", voivodeship: :mazowieckie})
    property_fixture(%{name: "Park Wrocław", voivodeship: :dolnoslaskie})

    {:ok, view, _html} =
      live(
        conn,
        "/?woj=mazowieckie&pow=from_2000&termin=now&typ=big_box&wys=from_8&chlodnia=true&ogrzewanie=true&czynsz=true&sort=area"
      )

    view |> element("#clear-filters") |> render_click()

    assert_patch(view, "/")
    assert selected_option(view, "#filter_voivodeship") == ""
    assert selected_option(view, "#filter_area") == ""
    assert selected_option(view, "#filter_availability") == ""
    assert selected_option(view, "#filter_property_type") == ""
    assert selected_option(view, "#filter_clear_height") == ""
    assert selected_option(view, "#filter_sort") == "match"
    refute has_element?(view, "#filter_cold_storage[checked]")
    refute has_element?(view, "#filter_heating[checked]")
    refute has_element?(view, "#filter_with_rent[checked]")
    assert listed_names(view) == ["Park Wrocław", "Park Warszawa"]
  end

  test "opening an address with filters and a sort order shows them in the form and the filtered, sorted list",
       %{conn: conn} do
    property_fixture(%{
      name: "Mała Warszawa",
      voivodeship: :mazowieckie,
      available_area_m2: 6_000
    })

    property_fixture(%{
      name: "Duża Warszawa",
      voivodeship: :mazowieckie,
      total_area_m2: 20_000,
      available_area_m2: 20_000
    })

    property_fixture(%{name: "Za mała", voivodeship: :mazowieckie, available_area_m2: 1_000})

    property_fixture(%{
      name: "Wrocław",
      voivodeship: :dolnoslaskie,
      total_area_m2: 30_000,
      available_area_m2: 30_000
    })

    {:ok, view, _html} = live(conn, "/?woj=mazowieckie&pow=from_5000&sort=area")

    assert selected_option(view, "#filter_voivodeship") == "mazowieckie"
    assert selected_option(view, "#filter_area") == "from_5000"
    assert selected_option(view, "#filter_sort") == "area"
    assert listed_names(view) == ["Duża Warszawa", "Mała Warszawa"]
    assert results_count(view) == "Wyniki: 2"
  end

  test "an address with unknown filter values opens with the defaults", %{conn: conn} do
    property_fixture(%{name: "Park Warszawa", voivodeship: :mazowieckie})
    property_fixture(%{name: "Park Wrocław", voivodeship: :dolnoslaskie})

    {:ok, view, _html} = live(conn, "/?woj=nope&sort=bogus&pow[]=x")

    assert selected_option(view, "#filter_voivodeship") == ""
    assert selected_option(view, "#filter_area") == ""
    assert selected_option(view, "#filter_sort") == "match"
    assert listed_names(view) == ["Park Wrocław", "Park Warszawa"]
  end

  test "a selected Property that still matches stays selected after a filter change, without moving the list to it",
       %{conn: conn} do
    property_fixture(%{name: "Alfa Park", voivodeship: :mazowieckie})
    selected = property_fixture(%{name: "Beta Park", voivodeship: :mazowieckie})
    property_fixture(%{name: "Gamma Park", voivodeship: :dolnoslaskie})
    selected_id = selected.id

    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#select-properties-#{selected.id}") |> render_click()

    view |> form("#filters", filter: %{voivodeship: "mazowieckie"}) |> render_change()

    assert has_element?(view, "#properties-#{selected.id}[data-selected]")
    assert listed_names(view) == ["Alfa Park", "Beta Park"]

    assert_push_event(view, "points_changed", %{
      url: "/mapa/punkty.json?woj=mazowieckie",
      selected: %{id: ^selected_id}
    })

    refute_push_event(view, "reveal_row", %{})
  end

  test "when the selected Property drops out after a filter change the selection is cleared on the list and the map",
       %{conn: conn} do
    property_fixture(%{name: "Alfa Park", voivodeship: :mazowieckie})
    property_fixture(%{name: "Beta Park", voivodeship: :mazowieckie})
    selected = property_fixture(%{name: "Gamma Park", voivodeship: :dolnoslaskie})

    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#select-properties-#{selected.id}") |> render_click()

    view |> form("#filters", filter: %{voivodeship: "mazowieckie"}) |> render_change()

    refute has_element?(view, "#properties > [data-selected]")
    assert listed_names(view) == ["Alfa Park", "Beta Park"]

    assert_push_event(view, "points_changed", %{
      url: "/mapa/punkty.json?woj=mazowieckie",
      selected: nil
    })
  end

  test "when no Property matches the filters the list says so, Wyniki is 0, no row is selected and the map gets no points",
       %{conn: conn} do
    property_fixture(%{name: "Park Warszawa", voivodeship: :mazowieckie})

    {:ok, view, _html} = live(conn, ~p"/")

    view |> form("#filters", filter: %{voivodeship: "pomorskie"}) |> render_change()

    assert has_element?(view, "#properties-empty", "Żadna nieruchomość nie spełnia tych filtrów")
    assert results_count(view) == "Wyniki: 0"
    assert listed_names(view) == []
    refute has_element?(view, "#properties > [data-selected]")
    assert_push_event(view, "points_changed", %{url: "/mapa/punkty.json"})
    assert_push_event(view, "points_changed", payload)

    assert payload == %{
             url: "/mapa/punkty.json?woj=pomorskie",
             points: nil,
             bbox: nil,
             selected: nil,
             refit: false
           }
  end

  test "a filter event with nil values or without the form behaves as the default filter",
       %{conn: conn} do
    property_fixture(%{name: "Park Warszawa", voivodeship: :mazowieckie})

    {:ok, view, _html} = live(conn, ~p"/?woj=mazowieckie")

    render_change(view, "filter", %{"filter" => %{"sort" => nil, "cold_storage" => nil}})
    assert_patch(view, "/")

    {:ok, view, _html} = live(conn, ~p"/?woj=mazowieckie")

    render_change(view, "filter", %{})
    assert_patch(view, "/")
    assert listed_names(view) == ["Park Warszawa"]
    assert selected_option(view, "#filter_sort") == "match"
  end

  test "a filter event whose form is not a map behaves as the default filter", %{conn: conn} do
    property_fixture(%{name: "Park Warszawa", voivodeship: :mazowieckie})

    {:ok, view, _html} = live(conn, ~p"/?woj=mazowieckie")

    render_change(view, "filter", %{"filter" => "x"})

    assert_patch(view, "/")
  end

  test "after a filter change clicking another row selects it and tells the map", %{conn: conn} do
    first = property_fixture(%{name: "Alfa Park", voivodeship: :mazowieckie})

    second =
      property_fixture(%{name: "Beta Park", voivodeship: :mazowieckie, status: :planned})

    property_fixture(%{name: "Gamma Park", voivodeship: :dolnoslaskie})
    second_id = second.id

    {:ok, view, _html} = live(conn, ~p"/")
    view |> form("#filters", filter: %{voivodeship: "mazowieckie"}) |> render_change()

    view |> element("#select-properties-#{second.id}") |> render_click()

    assert has_element?(
             view,
             "#properties-#{second.id}[data-selected] #select-properties-#{second.id}[aria-pressed='true']"
           )

    assert has_element?(view, "#select-properties-#{first.id}[aria-pressed='false']")
    refute has_element?(view, "#properties-#{first.id}[data-selected]")
    assert has_element?(view, "#properties > [data-selected] [data-role='name']", "Beta Park")
    assert has_element?(view, "#properties > [data-selected] [data-role='status']", "Planowane")
    assert_push_event(view, "property_selected", %{id: ^second_id})
  end

  test "every row links to its Property's page without a search when no filter is set",
       %{conn: conn} do
    first = property_fixture(%{name: "Alfa Park", voivodeship: :dolnoslaskie})
    second = property_fixture(%{name: "Beta Park", voivodeship: :slaskie})

    {:ok, view, _html} = live(conn, ~p"/")

    assert ids(view, "#properties a[id^='view-properties-']") == [
             "view-properties-#{first.id}",
             "view-properties-#{second.id}"
           ]

    assert attribute(view, "#view-properties-#{first.id}", "href") ==
             "/nieruchomosci/#{Property.slug(first)}"

    assert attribute(view, "#view-properties-#{second.id}", "href") ==
             "/nieruchomosci/#{Property.slug(second)}"

    assert attribute(view, "#view-properties-#{second.id}", "aria-label") ==
             "Zobacz nieruchomość: Beta Park"

    assert has_element?(view, "#properties-#{second.id} > #view-properties-#{second.id}")
  end

  test "every row links to its Property's page carrying the current search", %{conn: conn} do
    first = property_fixture(%{name: "Alfa Park", voivodeship: :mazowieckie, heating: true})
    second = property_fixture(%{name: "Beta Park", voivodeship: :mazowieckie, heating: true})

    {:ok, view, _html} = live(conn, ~p"/?woj=mazowieckie&ogrzewanie=true&sort=area")

    for property <- [first, second] do
      assert attribute(view, "#view-properties-#{property.id}", "href") ==
               "/nieruchomosci/#{Property.slug(property)}?szukaj=ogrzewanie%3Dtrue%26sort%3Darea%26woj%3Dmazowieckie"
    end
  end

  test "a row's link follows a filter change", %{conn: conn} do
    property = property_fixture(%{name: "Alfa Park", voivodeship: :mazowieckie})

    {:ok, view, _html} = live(conn, ~p"/")

    view |> form("#filters", filter: %{voivodeship: "mazowieckie"}) |> render_change()

    assert attribute(view, "#view-properties-#{property.id}", "href") ==
             "/nieruchomosci/#{Property.slug(property)}?szukaj=woj%3Dmazowieckie"
  end

  test "clicking a row's link opens that Property's page, selected or not", %{conn: conn} do
    property_fixture(%{name: "Alfa Park", voivodeship: :dolnoslaskie})
    second = property_fixture(%{name: "Beta Park", voivodeship: :slaskie})

    {:ok, view, _html} = live(conn, ~p"/")

    {:ok, property_view, _html} =
      view
      |> element("#view-properties-#{second.id}")
      |> render_click()
      |> follow_redirect(conn)

    assert has_element?(property_view, "h1", "Beta Park")
  end

  test "an address naming a listed Property selects it without reordering the list", %{conn: conn} do
    first = property_fixture(%{name: "Alfa Park", voivodeship: :dolnoslaskie})

    named =
      property_fixture(%{
        name: "Beta Park",
        voivodeship: :slaskie,
        status: :planned,
        latitude: 50.26,
        longitude: 19.02
      })

    named_id = named.id

    {:ok, view, _html} = live(conn, ~p"/?nieruchomosc=#{named.id}")

    assert has_element?(
             view,
             "#properties-#{named.id}[data-selected] #select-properties-#{named.id}[aria-pressed='true']"
           )

    assert has_element?(view, "#select-properties-#{first.id}[aria-pressed='false']")
    assert listed_names(view) == ["Alfa Park", "Beta Park"]

    assert_push_event(view, "points_changed", %{
      selected: %{id: ^named_id, name: "Beta Park", status: :planned, lat: 50.26, lng: 19.02}
    })
  end

  test "an address with filters and a Property opens with those filters and that Property selected",
       %{conn: conn} do
    property_fixture(%{name: "Alfa Park", voivodeship: :mazowieckie})
    named = property_fixture(%{name: "Beta Park", voivodeship: :mazowieckie})
    property_fixture(%{name: "Gamma Park", voivodeship: :dolnoslaskie})

    {:ok, view, _html} = live(conn, ~p"/?woj=mazowieckie&nieruchomosc=#{named.id}")

    assert selected_option(view, "#filter_voivodeship") == "mazowieckie"
    assert listed_names(view) == ["Alfa Park", "Beta Park"]

    assert has_element?(
             view,
             "#properties-#{named.id}[data-selected] #select-properties-#{named.id}[aria-pressed='true']"
           )

    assert has_element?(view, "#properties > [data-selected] [data-role='name']", "Beta Park")
  end

  test "an address naming an unknown, filtered-out, draft or malformed Property selects nothing",
       %{conn: conn} do
    first = property_fixture(%{name: "Alfa Park", voivodeship: :mazowieckie})
    filtered_out = property_fixture(%{name: "Beta Park", voivodeship: :dolnoslaskie})
    draft = draft_property_fixture()

    for nieruchomosc <- [
          "#{first.id + filtered_out.id + draft.id + 1000}",
          "#{filtered_out.id}",
          "#{draft.id}",
          "12abc"
        ] do
      {:ok, view, _html} =
        live(conn, ~p"/?woj=mazowieckie&nieruchomosc=#{nieruchomosc}")

      refute has_element?(view, "#properties > [data-selected]")
      assert listed_names(view) == ["Alfa Park"]
      assert_push_event(view, "points_changed", %{selected: nil})
    end
  end

  test "the header on the Search screen links to the Space Request form and marks Szukaj powierzchni as current",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert attribute(view, "header #nav-space-request", "href") == "/zapotrzebowanie"
    assert attribute(view, "header #nav-search", "aria-current") == "page"
    assert attribute(view, "header #nav-space-request", "aria-current") == nil
  end

  test "a banner under the listed Properties links to the Space Request form", %{conn: conn} do
    property_fixture()

    {:ok, view, _html} = live(conn, ~p"/")

    assert text(view, "#space-request-banner") ==
             "Nie ma tu tego, czego szukasz? Zgłoś zapotrzebowanie"

    assert attribute(view, "#space-request-banner #space-request-link", "href") ==
             "/zapotrzebowanie"
  end

  test "the banner stays when no Property matches the filters", %{conn: conn} do
    property_fixture(%{voivodeship: :mazowieckie})

    {:ok, view, _html} = live(conn, ~p"/?woj=slaskie")

    assert has_element?(view, "#properties-empty")
    assert has_element?(view, "#space-request-banner #space-request-link")
  end

  test "the banner link carries the current filters but not the sort order", %{conn: conn} do
    {:ok, view, _html} =
      live(
        conn,
        ~p"/?woj=mazowieckie&pow=from_5000&termin=within_6_months&typ=big_box&wys=from_10&chlodnia=true&ogrzewanie=true&czynsz=true&sort=rent"
      )

    assert attribute(view, "#space-request-link", "href") ==
             "/zapotrzebowanie?chlodnia=true&czynsz=true&ogrzewanie=true&pow=from_5000&termin=within_6_months&typ=big_box&woj=mazowieckie&wys=from_10"
  end

  test "the area and clear height filters write their numbers with non-breaking spaces",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert option_labels(view, "#filter_area") == [
             "Dowolna",
             "Moduły do 2#{@nbsp}000#{@nbsp}m²",
             "od 2#{@nbsp}000#{@nbsp}m²",
             "od 5#{@nbsp}000#{@nbsp}m²",
             "od 10#{@nbsp}000#{@nbsp}m²"
           ]

    assert option_labels(view, "#filter_clear_height") == [
             "Dowolna",
             "od 8#{@nbsp}m",
             "od 10#{@nbsp}m",
             "od 12#{@nbsp}m"
           ]
  end

  test "signed out, the page renders with the Owner sign-in link in the header", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(view, "#owner-login-link[href='/logowanie']")
    refute has_element?(view, "#panel-link")
    refute has_element?(view, "#logout-link")
  end

  test "signed in, the page renders with Panel and Wyloguj in the header", %{conn: conn} do
    user = AwareRental.AccountsFixtures.user_fixture()

    {:ok, view, _html} = conn |> log_in_user(user) |> live(~p"/")

    assert has_element?(view, "#panel-link[href='/panel']")
    assert has_element?(view, "#logout-link[href='/wyloguj'][data-method='delete']")
    refute has_element?(view, "#owner-login-link")
  end

  test "the unfiltered Search is indexable, canonical on the home page and has its own title, description and social tags",
       %{conn: conn} do
    html = conn |> get(~p"/") |> html_response(200)

    assert HeadTags.read(html) == %{
             title: "Magazyny i hale do wynajęcia w Polsce · AwareRental",
             description:
               "Powierzchnie magazynowe i produkcyjne na mapie. Sprawdź dostępność i napisz bezpośrednio do właściciela, bez pośrednika.",
             canonical: base_url() <> "/",
             robots: nil,
             open_graph: %{
               "og:title" => "Magazyny i hale do wynajęcia w Polsce",
               "og:description" =>
                 "Powierzchnie magazynowe i produkcyjne na mapie. Sprawdź dostępność i napisz bezpośrednio do właściciela, bez pośrednika.",
               "og:url" => base_url() <> "/",
               "og:site_name" => "AwareRental",
               "og:type" => "website",
               "og:locale" => "pl_PL"
             },
             twitter_card: "summary"
           }

    assert HeadTags.json_ld(html) == []
  end

  test "Search addresses with filters, a sort order or a selected Property are noindex and point to the home page or the Voivodeship's landing page",
       %{conn: conn} do
    property = property_fixture(%{voivodeship: :mazowieckie})

    head_for = fn path ->
      tags = conn |> get(path) |> html_response(200) |> HeadTags.read()
      %{canonical: tags.canonical, robots: tags.robots}
    end

    landing = base_url() <> "/magazyny/mazowieckie"
    home = base_url() <> "/"

    assert head_for.("/?woj=mazowieckie") == %{canonical: landing, robots: "noindex, nofollow"}

    assert head_for.("/?woj=mazowieckie&pow=from_2000") ==
             %{canonical: landing, robots: "noindex, nofollow"}

    assert head_for.("/?pow=from_2000") == %{canonical: home, robots: "noindex, nofollow"}
    assert head_for.("/?sort=rent") == %{canonical: home, robots: "noindex, nofollow"}

    assert head_for.("/?nieruchomosc=#{property.id}") ==
             %{canonical: home, robots: "noindex, nofollow"}

    assert head_for.("/magazyny/mazowieckie?sort=area") ==
             %{canonical: landing, robots: "noindex, nofollow"}

    assert head_for.("/magazyny/mazowieckie?nieruchomosc=#{property.id}") ==
             %{canonical: landing, robots: "noindex, nofollow"}
  end

  test "a Voivodeship's landing page lists its Properties under its own heading, title and description, and is its own indexable canonical address",
       %{conn: conn} do
    property_fixture(%{name: "Park Kraków", voivodeship: :malopolskie})
    property_fixture(%{name: "Park Wieliczka", voivodeship: :malopolskie})
    property_fixture(%{name: "Park Warszawa", voivodeship: :mazowieckie})

    html = conn |> get(~p"/magazyny/malopolskie") |> html_response(200)

    assert HeadTags.read(html) == %{
             title: "Magazyny do wynajęcia – woj. małopolskie · AwareRental",
             description:
               "Powierzchnie magazynowe i produkcyjne w woj. małopolskie: 2 oferty. Sprawdź dostępność i napisz bezpośrednio do właściciela.",
             canonical: base_url() <> "/magazyny/malopolskie",
             robots: nil,
             open_graph: %{
               "og:title" => "Magazyny do wynajęcia – woj. małopolskie",
               "og:description" =>
                 "Powierzchnie magazynowe i produkcyjne w woj. małopolskie: 2 oferty. Sprawdź dostępność i napisz bezpośrednio do właściciela.",
               "og:url" => base_url() <> "/magazyny/malopolskie",
               "og:site_name" => "AwareRental",
               "og:type" => "website",
               "og:locale" => "pl_PL"
             },
             twitter_card: "summary"
           }

    {:ok, view, _html} = live(conn, ~p"/magazyny/malopolskie")

    assert text(view, "#search-heading") == "Magazyny do wynajęcia: małopolskie"
    assert listed_names(view) == ["Park Kraków", "Park Wieliczka"]
    assert selected_option(view, "#filter_voivodeship") == "malopolskie"
  end

  test "the plain Search keeps its heading", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert text(view, "#search-heading") == "Powierzchnie magazynowe i produkcyjne w Polsce"
  end

  test "each of the 16 Voivodeship landing pages opens with hyphens in its address and lists only its Properties",
       %{conn: conn} do
    for voivodeship <- AwareRental.Voivodeships.all() do
      property_fixture(%{name: "Park #{voivodeship.name}", voivodeship: voivodeship.slug})
    end

    for voivodeship <- AwareRental.Voivodeships.all() do
      path = "/magazyny/" <> String.replace(Atom.to_string(voivodeship.slug), "_", "-")

      {:ok, view, _html} = live(conn, path)

      assert listed_names(view) == ["Park #{voivodeship.name}"]
    end
  end

  test "an unknown Voivodeship, or one written with underscores, is not found", %{conn: conn} do
    assert_error_sent 404, fn -> get(conn, "/magazyny/mazowsze") end
    assert_error_sent 404, fn -> get(conn, "/magazyny/kujawsko_pomorskie") end
  end

  test "on a landing page another filter or a sort order opens the regular Search address, another Voivodeship its landing page and Cała Polska the home page",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/magazyny/kujawsko-pomorskie")

    view
    |> form("#filters", filter: %{voivodeship: "kujawsko_pomorskie", area: "from_2000"})
    |> render_change()

    assert_patch(view, "/?pow=from_2000&woj=kujawsko_pomorskie")

    view
    |> form("#filters", filter: %{voivodeship: "kujawsko_pomorskie", area: "", sort: "rent"})
    |> render_change()

    assert_patch(view, "/?sort=rent&woj=kujawsko_pomorskie")

    view
    |> form("#filters", filter: %{voivodeship: "slaskie", sort: "match"})
    |> render_change()

    assert_patch(view, "/magazyny/slaskie")
    assert text(view, "#search-heading") == "Magazyny do wynajęcia: śląskie"

    view |> form("#filters", filter: %{voivodeship: ""}) |> render_change()

    assert_patch(view, "/")
    assert text(view, "#search-heading") == "Powierzchnie magazynowe i produkcyjne w Polsce"
  end

  test "Wyczyść on a landing page goes to the home page", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/magazyny/slaskie")

    view |> element("#clear-filters") |> render_click()

    assert_patch(view, "/")
  end

  test "below the list the Search shows the Space Request banner and no Voivodeship links",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    refute has_element?(view, "a[href^='/magazyny/']")

    assert ids(view, "#list-scroll > #properties, #list-scroll > #space-request-banner") ==
             ["properties", "space-request-banner"]
  end

  test "the page loads its script as a module, preloads the basic Latin and Polish-letters fonts and connects early to the map tiles",
       %{conn: conn} do
    document = conn |> get(~p"/") |> html_response(200) |> LazyHTML.from_document()

    assert document
           |> LazyHTML.query("script[src^='/assets/js/app.js']")
           |> LazyHTML.attribute("type") ==
             ["module"]

    assert document
           |> LazyHTML.query("link[rel='preload'][as='font'][type='font/woff2'][crossorigin]")
           |> LazyHTML.attribute("href") == [
             "/fonts/PlusJakartaSans-latin-wght.woff2",
             "/fonts/PlusJakartaSans-latin-ext-wght.woff2"
           ]

    assert document
           |> LazyHTML.query("link[rel='preconnect'][crossorigin]")
           |> LazyHTML.attribute("href") == ["https://tiles.openfreemap.org"]
  end

  defp base_url, do: AwareRentalWeb.Endpoint.url()

  defp ids(view, selector) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(selector)
    |> LazyHTML.attribute("id")
  end

  defp listed_names(view) do
    view
    |> element("#properties")
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[data-role='name']")
    |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))
  end

  defp row_facts(view, property) do
    view
    |> element("#properties-#{property.id} [data-role='facts']")
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[data-role='facts'] > span")
    |> Enum.map(&(&1 |> LazyHTML.text() |> String.split() |> Enum.join(" ")))
  end

  defp results_count(view) do
    view
    |> element("#results-count")
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.text()
    |> String.trim()
  end

  defp selected_option(view, select_selector) do
    view
    |> element(select_selector)
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("option[selected]")
    |> LazyHTML.attribute("value")
    |> List.first()
  end

  defp attribute(view, selector, name) do
    view
    |> element(selector)
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.attribute(name)
    |> List.first()
  end

  defp text(view, selector) do
    view
    |> element(selector)
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.text()
    |> String.split()
    |> Enum.join(" ")
  end

  defp option_labels(view, select_selector) do
    view
    |> element(select_selector)
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("option")
    |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))
  end

  test "the list header is the filter bar, which follows the list's own scroll", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert attribute(view, "#filter-bar", "phx-hook") == "FilterBar"
    assert attribute(view, "#filter-bar", "data-scroller-id") == "list-scroll"
    assert has_element?(view, "#list-scroll > #filter-bar")
  end

  test "Wyniki and the sort order stay in the filter bar outside the collapsible filters",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert has_element?(view, "#filter-bar #results-count")
    assert has_element?(view, "#filter-bar #sort-field label[for='filter_sort']", "Sortowanie")
    assert has_element?(view, "#filter-bar #sort-field #filter_sort")
    assert has_element?(view, "#filter-bar #filters #filters-panel")
    refute has_element?(view, "#filters-panel #results-count")
    refute has_element?(view, "#filters-panel #filter_sort")
  end

  test "the filter section can be collapsed by the filter bar, and starts open", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert attribute(view, "#toggle-filters", "aria-controls") == "filters-panel"
    assert attribute(view, "#toggle-filters", "aria-expanded") == "true"
    assert attribute(view, "#toggle-filters", "phx-click") == nil
    assert has_element?(view, "#filter-bar #toggle-filters")
    assert has_element?(view, "#toggle-filters-hide-label", "Ukryj filtry")
    assert has_element?(view, "#toggle-filters-show-label.hidden", "Pokaż filtry")
    assert has_element?(view, "#toggle-filters-compact-label.hidden", "Filtry")
  end

  test "a filter change tells the list to go back to its top", %{conn: conn} do
    property_fixture(%{voivodeship: :mazowieckie})

    {:ok, view, _html} = live(conn, ~p"/")

    view |> form("#filters", filter: %{voivodeship: "mazowieckie"}) |> render_change()

    assert_push_event(view, "filters_changed", %{})
  end

  test "a sort order change tells the list to go back to its top", %{conn: conn} do
    property_fixture()

    {:ok, view, _html} = live(conn, ~p"/")

    view |> form("#filters", filter: %{sort: "area"}) |> render_change()

    assert_push_event(view, "filters_changed", %{})
  end

  test "opening the Search does not move the list", %{conn: conn} do
    property_fixture()

    {:ok, view, _html} = live(conn, ~p"/?woj=mazowieckie")

    refute_push_event(view, "filters_changed", %{})
  end

  test "selecting a Property, by a click or by the address, does not move the list to its top",
       %{conn: conn} do
    property_fixture(%{name: "Alfa Park"})
    second = property_fixture(%{name: "Beta Park"})
    third = property_fixture(%{name: "Gamma Park"})

    {:ok, view, _html} = live(conn, ~p"/")

    view |> element("#select-properties-#{second.id}") |> render_click()
    render_patch(view, ~p"/?nieruchomosc=#{third.id}")

    assert has_element?(view, "#properties-#{third.id}[data-selected]")
    refute_push_event(view, "filters_changed", %{})
  end

  test "the collapse button counts the filters that are set, leaving out the sort order", %{
    conn: conn
  } do
    {:ok, view, _html} = live(conn, ~p"/?woj=mazowieckie&chlodnia=true&sort=area")

    assert text(view, "#active-filter-count") == "2"
  end

  test "with no filter set the collapse button shows no count", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/?sort=area")

    refute has_element?(view, "#active-filter-count")
  end

  test "the Search map reports the visitor's moves and lets points be selected, the Property page's map does neither",
       %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/")
    assert has_element?(view, "#property-map[data-selectable][data-reports-moves]")

    {:ok, property_view, _html} =
      live(conn, AwareRentalWeb.PropertyComponents.property_path(property))

    refute has_element?(property_view, "#property-location-map[data-reports-moves]")
  end

  test "the list shows the first 50 of 120 Properties, Pokaż kolejne adds 50 and then the last 20, and then disappears",
       %{conn: conn} do
    properties = numbered_properties_fixture(120, %{})

    {:ok, view, _html} = live(conn, ~p"/")

    assert row_ids(view) == properties |> Enum.take(50) |> Enum.map(&row_id/1)
    assert results_count(view) == "Wyniki: 120"
    assert text(view, "#load-more") == "Pokaż kolejne 50"

    view |> element("#load-more") |> render_click()
    assert row_ids(view) == properties |> Enum.take(100) |> Enum.map(&row_id/1)

    view |> element("#load-more") |> render_click()
    assert row_ids(view) == Enum.map(properties, &row_id/1)
    refute has_element?(view, "#load-more")
  end

  test "reaching the end of the list loads the next page, and nothing more once everything is loaded",
       %{conn: conn} do
    properties = numbered_properties_fixture(60, %{})

    {:ok, view, _html} = live(conn, ~p"/")

    assert attribute(view, "#properties", "phx-viewport-bottom") == "load_more"

    view |> element("#properties") |> render_hook("load_more", %{})
    # a request already on its way when the list stopped asking
    render_hook(view, "load_more", %{})

    assert row_ids(view) == Enum.map(properties, &row_id/1)
    refute has_element?(view, "#load-more")
  end

  test "a list that fits on the first page never asks for more at its end", %{conn: conn} do
    numbered_properties_fixture(40, %{})

    {:ok, view, _html} = live(conn, ~p"/")

    assert attribute(view, "#properties", "phx-viewport-bottom") == nil
  end

  test "once every row is loaded, reaching the end of the list asks for nothing", %{conn: conn} do
    numbered_properties_fixture(60, %{})
    {:ok, view, _html} = live(conn, ~p"/")

    view |> element("#properties") |> render_hook("load_more", %{})

    assert attribute(view, "#properties", "phx-viewport-bottom") == nil
  end

  test "past the automatic limit, reaching the end or the top of the list asks for nothing until the list changes",
       %{conn: conn} do
    properties = numbered_properties_fixture(310, %{})
    {:ok, view, _html} = live(conn, ~p"/")

    for _request <- 1..3, do: view |> element("#properties") |> render_hook("load_more", %{})

    assert attribute(view, "#properties", "phx-viewport-bottom") == nil
    assert has_element?(view, "#load-more")

    render_hook(view, "select_property", %{"id" => Enum.at(properties, 299).id, "from" => "map"})

    assert attribute(view, "#properties", "phx-viewport-top") == "load_previous"

    for _request <- 1..4, do: view |> element("#properties") |> render_hook("load_previous", %{})

    assert attribute(view, "#properties", "phx-viewport-top") == nil
    assert has_element?(view, "#load-previous")
  end

  test "three load requests in a row append each page exactly once", %{conn: conn} do
    properties = numbered_properties_fixture(170, %{})

    {:ok, view, _html} = live(conn, ~p"/")

    for _request <- 1..3, do: view |> element("#properties") |> render_hook("load_more", %{})

    assert row_ids(view) == Enum.map(properties, &row_id/1)
  end

  test "loading more does not tell the map anything", %{conn: conn} do
    numbered_properties_fixture(60, %{})

    {:ok, view, _html} = live(conn, ~p"/")
    assert_push_event(view, "points_changed", %{})

    view |> element("#load-more") |> render_click()

    refute_push_event(view, "points_changed", %{})
  end

  test "a filter change shows the first page of the new result again", %{conn: conn} do
    properties = numbered_properties_fixture(120, %{heating: true})

    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#load-more") |> render_click()

    view |> form("#filters", filter: %{heating: "true"}) |> render_change()

    assert_patch(view, "/?ogrzewanie=true")
    assert row_ids(view) == properties |> Enum.take(50) |> Enum.map(&row_id/1)
    assert has_element?(view, "#load-more")
  end

  test "moving the map lists only the Properties in view and says how many of all match are there",
       %{conn: conn} do
    warsaw = property_fixture(%{name: "Alfa Warszawa", latitude: 52.23, longitude: 21.01})
    praga = property_fixture(%{name: "Beta Praga", latitude: 52.25, longitude: 21.05})
    property_fixture(%{name: "Gamma Wrocław", latitude: 51.11, longitude: 17.03})

    {:ok, view, _html} = live(conn, ~p"/")
    assert_push_event(view, "points_changed", %{})

    view |> element("#property-map") |> render_hook("map_moved", warsaw_area())

    assert row_ids(view) == [row_id(warsaw), row_id(praga)]
    assert results_count(view) == "Wyniki: 2"
    assert_push_event(view, "list_reset", %{})
    refute_push_event(view, "points_changed", %{})
  end

  test "a filter change forgets the map area, so the list shows every match again", %{conn: conn} do
    property_fixture(%{voivodeship: :mazowieckie, latitude: 52.23, longitude: 21.01})
    property_fixture(%{voivodeship: :mazowieckie, latitude: 52.95, longitude: 21.9})
    property_fixture(%{voivodeship: :dolnoslaskie, latitude: 51.11, longitude: 17.03})

    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#property-map") |> render_hook("map_moved", warsaw_area())
    assert results_count(view) == "Wyniki: 1"

    view |> form("#filters", filter: %{voivodeship: "mazowieckie"}) |> render_change()

    assert results_count(view) == "Wyniki: 2"
    assert length(row_ids(view)) == 2
  end

  test "a map moved where no Property is says so and offers to move the map", %{conn: conn} do
    property_fixture(%{latitude: 51.11, longitude: 17.03})

    {:ok, view, _html} = live(conn, ~p"/")

    view |> element("#property-map") |> render_hook("map_moved", warsaw_area())

    assert results_count(view) == "Wyniki: 0"

    assert text(view, "#properties-empty") ==
             "Na tym obszarze mapy nie ma nieruchomości. Przesuń lub oddal mapę."

    assert row_ids(view) == []
  end

  test "after the map moves, loading more appends the next page of the Properties in view only",
       %{conn: conn} do
    numbered_properties_fixture(60, %{
      voivodeship: :dolnoslaskie,
      latitude: 51.11,
      longitude: 17.03
    })

    in_view =
      numbered_properties_fixture(60, %{
        voivodeship: :mazowieckie,
        latitude: 52.23,
        longitude: 21.01
      })

    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#load-more") |> render_click()

    view |> element("#property-map") |> render_hook("map_moved", warsaw_area())
    assert row_ids(view) == in_view |> Enum.take(50) |> Enum.map(&row_id/1)

    view |> element("#load-more") |> render_click()

    assert row_ids(view) == Enum.map(in_view, &row_id/1)
    refute has_element?(view, "#load-more")
  end

  test "a map move with a missing, malformed or impossible area is ignored", %{conn: conn} do
    property_fixture(%{latitude: 52.23, longitude: 21.01})
    property_fixture(%{latitude: 51.11, longitude: 17.03})

    {:ok, view, _html} = live(conn, ~p"/")
    map = element(view, "#property-map")

    for area <- [
          %{},
          Map.delete(warsaw_area(), "north"),
          %{"west" => "20.5", "south" => "52.0", "east" => "21.5", "north" => "52.5"},
          %{"west" => "NaN", "south" => nil, "east" => "Infinity", "north" => 52.5},
          %{"west" => 21.5, "south" => 52.0, "east" => 20.5, "north" => 52.5},
          %{"west" => 1.0e308, "south" => 52.0, "east" => 2.0e300, "north" => 52.5},
          %{"west" => [20.5], "south" => %{}, "east" => true, "north" => 52.5}
        ] do
      render_hook(map, "map_moved", area)
    end

    assert results_count(view) == "Wyniki: 2"
    assert length(row_ids(view)) == 2
    refute_push_event(view, "list_reset", %{})
  end

  test "clicking a point of a Property not yet loaded jumps the list to its place, keeps the order and reveals its row",
       %{conn: conn} do
    properties = numbered_properties_fixture(120, %{})
    clicked = Enum.at(properties, 80)
    clicked_id = clicked.id
    clicked_row_id = row_id(clicked)

    {:ok, view, _html} = live(conn, ~p"/")
    refute has_element?(view, "#properties-#{clicked.id}")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => clicked.id, "from" => "map"})

    assert row_ids(view) == properties |> Enum.slice(70..119) |> Enum.map(&row_id/1)
    assert ids(view, "#properties > [data-selected]") == [row_id(clicked)]
    assert has_element?(view, "#load-previous", "Pokaż wcześniejsze")
    refute has_element?(view, "#load-more")
    assert_push_event(view, "reveal_row", %{id: ^clicked_row_id})
    assert_push_event(view, "property_selected", %{id: ^clicked_id})
  end

  test "after a jump, Pokaż wcześniejsze prepends the rows before the window in order until the top is reached",
       %{conn: conn} do
    properties = numbered_properties_fixture(120, %{})
    clicked = Enum.at(properties, 80)

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => clicked.id, "from" => "map"})

    view |> element("#load-previous") |> render_click()

    assert row_ids(view) == properties |> Enum.slice(20..119) |> Enum.map(&row_id/1)
    assert has_element?(view, "#load-previous")

    view |> element("#load-previous") |> render_click()

    assert row_ids(view) == Enum.map(properties, &row_id/1)
    refute has_element?(view, "#load-previous")
  end

  test "reaching the top of a jumped list loads the earlier rows, three requests in a row prepend each row exactly once and one more does nothing",
       %{conn: conn} do
    properties = numbered_properties_fixture(170, %{})
    clicked = Enum.at(properties, 160)

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => clicked.id, "from" => "map"})

    assert row_ids(view) == properties |> Enum.slice(150..169) |> Enum.map(&row_id/1)
    assert attribute(view, "#properties", "phx-viewport-top") == "load_previous"

    for _request <- 1..3, do: view |> element("#properties") |> render_hook("load_previous", %{})

    assert row_ids(view) == Enum.map(properties, &row_id/1)
    refute has_element?(view, "#load-previous")

    # a request already on its way when the list stopped asking
    render_hook(view, "load_previous", %{})

    assert row_ids(view) == Enum.map(properties, &row_id/1)
  end

  test "loading more from a jumped window appends the rows after it", %{conn: conn} do
    properties = numbered_properties_fixture(170, %{})
    clicked = Enum.at(properties, 80)

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => clicked.id, "from" => "map"})

    assert row_ids(view) == properties |> Enum.slice(70..119) |> Enum.map(&row_id/1)

    view |> element("#load-more") |> render_click()

    assert row_ids(view) == properties |> Enum.slice(70..169) |> Enum.map(&row_id/1)
    refute has_element?(view, "#load-more")
  end

  test "clicking the point of a row already loaded marks it and reveals it without changing the rows",
       %{conn: conn} do
    properties = numbered_properties_fixture(60, %{})
    clicked = Enum.at(properties, 30)
    clicked_row_id = row_id(clicked)

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => clicked.id, "from" => "map"})

    assert row_ids(view) == properties |> Enum.take(50) |> Enum.map(&row_id/1)
    assert ids(view, "#properties > [data-selected]") == [row_id(clicked)]
    refute has_element?(view, "#load-previous")
    assert_push_event(view, "reveal_row", %{id: ^clicked_row_id})
    refute_push_event(view, "list_reset", %{})
  end

  test "clicking the point of a Property outside the map area selects it without touching the list",
       %{conn: conn} do
    in_view = property_fixture(%{name: "Alfa Warszawa", latitude: 52.23, longitude: 21.01})
    outside = property_fixture(%{name: "Beta Wrocław", latitude: 51.11, longitude: 17.03})
    outside_id = outside.id

    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#select-properties-#{in_view.id}") |> render_click()
    view |> element("#property-map") |> render_hook("map_moved", warsaw_area())

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => outside.id, "from" => "map"})

    assert row_ids(view) == [row_id(in_view)]
    refute has_element?(view, "#properties > [data-selected]")
    assert_push_event(view, "property_selected", %{id: ^outside_id})
    refute_push_event(view, "reveal_row", %{})
  end

  test "moving the map after a jump shows the top of the new in-view result", %{conn: conn} do
    properties = numbered_properties_fixture(120, %{latitude: 52.23, longitude: 21.01})
    clicked = Enum.at(properties, 80)

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => clicked.id, "from" => "map"})

    view |> element("#property-map") |> render_hook("map_moved", warsaw_area())

    assert row_ids(view) == properties |> Enum.take(50) |> Enum.map(&row_id/1)
    refute has_element?(view, "#load-previous")
    assert has_element?(view, "#load-more")
  end

  test "a filter change after a jump starts the list from the top", %{conn: conn} do
    properties = numbered_properties_fixture(120, %{heating: true})
    clicked = Enum.at(properties, 80)

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => clicked.id, "from" => "map"})

    view |> form("#filters", filter: %{heating: "true"}) |> render_change()

    assert row_ids(view) == properties |> Enum.take(50) |> Enum.map(&row_id/1)
    refute has_element?(view, "#load-previous")
    assert attribute(view, "#properties", "phx-viewport-top") == nil
    refute has_element?(view, "#properties-#{clicked.id}")
  end

  test "an address naming a Property far down the list opens the list at its place, in the first and the live render",
       %{conn: conn} do
    properties = numbered_properties_fixture(120, %{})
    named = Enum.at(properties, 80)
    named_row_id = row_id(named)
    window_ids = properties |> Enum.slice(70..119) |> Enum.map(&row_id/1)

    dead_html = conn |> get(~p"/?nieruchomosc=#{named.id}") |> html_response(200)

    dead_document = LazyHTML.from_document(dead_html)

    assert dead_document |> LazyHTML.query("#properties > div") |> LazyHTML.attribute("id") ==
             window_ids

    assert dead_document
           |> LazyHTML.query("#properties > [data-selected]")
           |> LazyHTML.attribute("id") == [named_row_id]

    {:ok, view, _html} = live(conn, ~p"/?nieruchomosc=#{named.id}")

    assert row_ids(view) == window_ids
    assert ids(view, "#properties > [data-selected]") == [named_row_id]
    assert has_element?(view, "#load-previous")
    assert_push_event(view, "reveal_row", %{id: ^named_row_id})
  end

  test "clicking a row selects it without reordering the list", %{conn: conn} do
    properties = numbered_properties_fixture(5, %{})
    clicked = Enum.at(properties, 3)

    {:ok, view, _html} = live(conn, ~p"/")

    view |> element("#select-properties-#{clicked.id}") |> render_click()

    assert row_ids(view) == Enum.map(properties, &row_id/1)
    assert has_element?(view, "#properties-#{clicked.id}[data-selected]")
    refute_push_event(view, "list_reset", %{})
  end

  test "a Property never loaded into the list can still be selected, as it is looked up by id",
       %{conn: conn} do
    properties = numbered_properties_fixture(60, %{})
    never_loaded = List.last(properties)
    never_loaded_id = never_loaded.id

    {:ok, view, _html} = live(conn, ~p"/")

    render_click(view, "select_property", %{"id" => Integer.to_string(never_loaded.id)})

    assert_push_event(view, "property_selected", %{id: ^never_loaded_id})
    refute has_element?(view, "#properties-#{never_loaded.id}")
    assert length(row_ids(view)) == 50
  end

  test "a selection that drops out of the list after the map moves is not added back as a row",
       %{conn: conn} do
    in_view = property_fixture(%{name: "Alfa Warszawa", latitude: 52.23, longitude: 21.01})
    left = property_fixture(%{name: "Beta Wrocław", latitude: 51.11, longitude: 17.03})

    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#select-properties-#{left.id}") |> render_click()
    view |> element("#property-map") |> render_hook("map_moved", warsaw_area())

    view |> element("#select-properties-#{in_view.id}") |> render_click()

    assert row_ids(view) == [row_id(in_view)]
  end

  test "changing only the sort order keeps the map area and lists the Properties in view in the new order",
       %{conn: conn} do
    without_rent = property_fixture(%{name: "Alfa Warszawa", latitude: 52.23, longitude: 21.01})
    property_fixture(%{name: "Beta Wrocław", latitude: 51.11, longitude: 17.03})

    with_rent =
      property_fixture(%{
        name: "Gamma Warszawa",
        latitude: 52.25,
        longitude: 21.05,
        base_rent_eur_m2: Decimal.new("3.90")
      })

    {:ok, view, _html} = live(conn, ~p"/")
    assert_push_event(view, "points_changed", %{})
    view |> element("#property-map") |> render_hook("map_moved", warsaw_area())

    view |> form("#filters", filter: %{sort: "rent"}) |> render_change()

    assert_patch(view, "/?sort=rent")
    assert results_count(view) == "Wyniki: 2"
    assert row_ids(view) == [row_id(with_rent), row_id(without_rent)]
    assert_push_event(view, "filters_changed", %{})
    refute_push_event(view, "points_changed", %{})
  end

  test "Wyczyść clears the selection on the list and the map and refits the map to every match",
       %{conn: conn} do
    property_fixture(%{name: "Alfa Park", voivodeship: :mazowieckie})
    selected = property_fixture(%{name: "Beta Park", voivodeship: :mazowieckie})
    property_fixture(%{name: "Gamma Park", voivodeship: :dolnoslaskie})

    {:ok, view, _html} = live(conn, ~p"/?woj=mazowieckie")
    view |> element("#select-properties-#{selected.id}") |> render_click()

    view |> element("#clear-filters") |> render_click()

    assert_patch(view, "/")
    refute has_element?(view, "#properties > [data-selected]")
    assert length(row_ids(view)) == 3

    assert_push_event(view, "points_changed", %{
      url: "/mapa/punkty.json",
      selected: nil,
      refit: true
    })

    assert_push_event(view, "filters_changed", %{})
  end

  test "Wyczyść after a map move forgets the map area", %{conn: conn} do
    property_fixture(%{voivodeship: :mazowieckie, latitude: 52.23, longitude: 21.01})
    property_fixture(%{voivodeship: :dolnoslaskie, latitude: 51.11, longitude: 17.03})

    {:ok, view, _html} = live(conn, ~p"/?woj=mazowieckie")
    view |> element("#property-map") |> render_hook("map_moved", warsaw_area())

    view |> element("#clear-filters") |> render_click()

    assert results_count(view) == "Wyniki: 2"
    assert length(row_ids(view)) == 2
  end

  test "Wyczyść with the default filters after a map move and a jump still resets the list, the selection and the map",
       %{conn: conn} do
    properties = numbered_properties_fixture(120, %{latitude: 52.23, longitude: 21.01})
    property_fixture(%{name: "Zeta Wrocław", latitude: 51.11, longitude: 17.03})
    clicked = Enum.at(properties, 80)

    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#property-map") |> render_hook("map_moved", warsaw_area())

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => clicked.id, "from" => "map"})

    view |> element("#clear-filters") |> render_click()

    assert results_count(view) == "Wyniki: 121"
    assert row_ids(view) == properties |> Enum.take(50) |> Enum.map(&row_id/1)
    refute has_element?(view, "#properties > [data-selected]")
    refute has_element?(view, "#load-previous")

    assert_push_event(view, "points_changed", %{
      selected: nil,
      refit: true,
      bbox: [17.03, 51.11, 21.01, 52.23]
    })

    assert_push_event(view, "filters_changed", %{})
  end

  test "Wyniki is announced politely and as a whole when it changes", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert attribute(view, "#results-count", "aria-live") == "polite"
    assert attribute(view, "#results-count", "aria-atomic") == "true"
  end

  test "when Pokaż wcześniejsze reaches the start and disappears, focus moves to the first row",
       %{conn: conn} do
    properties = numbered_properties_fixture(120, %{})
    first_select_id = "select-" <> row_id(hd(properties))

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => Enum.at(properties, 80).id, "from" => "map"})

    view |> element("#load-previous") |> render_click()
    refute_push_event(view, "focus_element", %{})

    view |> element("#load-previous") |> render_click()

    refute has_element?(view, "#load-previous")
    assert_push_event(view, "focus_element", %{id: ^first_select_id})
  end

  test "reaching the start by scrolling moves no focus", %{conn: conn} do
    properties = numbered_properties_fixture(70, %{})

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => Enum.at(properties, 60).id, "from" => "map"})

    view |> element("#properties") |> render_hook("load_previous", %{})

    assert row_ids(view) == Enum.map(properties, &row_id/1)
    refute_push_event(view, "focus_element", %{})
  end

  test "reaching the end of the list loads automatically up to 200 rows, then only Pokaż kolejne loads more",
       %{conn: conn} do
    properties = numbered_properties_fixture(310, %{})
    {:ok, view, _html} = live(conn, ~p"/")

    for _request <- 1..3, do: view |> element("#properties") |> render_hook("load_more", %{})

    assert row_ids(view) == properties |> Enum.take(200) |> Enum.map(&row_id/1)
    assert text(view, "#loaded-count") == "Pokazano 200 z 310"

    # a request already on its way when the list stopped asking
    render_hook(view, "load_more", %{})

    assert length(row_ids(view)) == 200
    assert text(view, "#load-more") == "Pokaż kolejne 50"

    view |> element("#load-more") |> render_click()

    assert row_ids(view) == properties |> Enum.take(250) |> Enum.map(&row_id/1)
    assert text(view, "#loaded-count") == "Pokazano 250 z 310"

    view |> element("#load-more") |> render_click()

    assert text(view, "#load-more") == "Pokaż kolejne 10"

    view |> element("#load-more") |> render_click()

    assert row_ids(view) == Enum.map(properties, &row_id/1)
    refute has_element?(view, "#loaded-count")
    refute has_element?(view, "#load-more")
  end

  test "reaching the top of a jumped list loads automatically up to 200 rows, then only Pokaż wcześniejsze loads more",
       %{conn: conn} do
    properties = numbered_properties_fixture(310, %{})

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => Enum.at(properties, 300).id, "from" => "map"})

    assert row_ids(view) == properties |> Enum.slice(290..309) |> Enum.map(&row_id/1)

    for _request <- 1..4,
        do: view |> element("#properties") |> render_hook("load_previous", %{})

    assert row_ids(view) == properties |> Enum.slice(90..309) |> Enum.map(&row_id/1)

    # a request already on its way when the list stopped asking
    render_hook(view, "load_previous", %{})

    assert row_ids(view) == properties |> Enum.slice(90..309) |> Enum.map(&row_id/1)

    view |> element("#load-previous") |> render_click()

    assert row_ids(view) == properties |> Enum.slice(40..309) |> Enum.map(&row_id/1)
  end

  test "a window that does not start at the first row says which rows it shows", %{conn: conn} do
    properties = numbered_properties_fixture(310, %{})

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => Enum.at(properties, 100).id, "from" => "map"})

    assert text(view, "#loaded-count") == "Pokazano 91–140 z 310"
  end

  test "with a map area the loaded count is out of the Properties in view", %{conn: conn} do
    numbered_properties_fixture(60, %{latitude: 52.23, longitude: 21.01})
    numbered_properties_fixture(10, %{latitude: 51.11, longitude: 17.03})

    {:ok, view, _html} = live(conn, ~p"/")
    assert text(view, "#loaded-count") == "Pokazano 50 z 70"

    view |> element("#property-map") |> render_hook("map_moved", warsaw_area())

    assert text(view, "#loaded-count") == "Pokazano 50 z 60"
  end

  test "the loaded count is not shown when every row is loaded", %{conn: conn} do
    numbered_properties_fixture(30, %{})

    {:ok, view, _html} = live(conn, ~p"/")

    assert length(row_ids(view)) == 30
    refute has_element?(view, "#loaded-count")
  end

  test "with one row left the button offers to show that one", %{conn: conn} do
    numbered_properties_fixture(51, %{})

    {:ok, view, _html} = live(conn, ~p"/")

    assert text(view, "#loaded-count") == "Pokazano 50 z 51"
    assert text(view, "#load-more") == "Pokaż kolejne 1"
  end

  test "a map move, a filter change and a jump each give automatic loading a fresh allowance",
       %{conn: conn} do
    properties = numbered_properties_fixture(310, %{latitude: 52.23, longitude: 21.01})
    {:ok, view, _html} = live(conn, ~p"/")
    load_more = fn -> view |> element("#properties") |> render_hook("load_more", %{}) end

    for _request <- 1..3, do: load_more.()
    view |> element("#property-map") |> render_hook("map_moved", warsaw_area())
    load_more.()

    assert length(row_ids(view)) == 100

    for _request <- 1..2, do: load_more.()
    view |> form("#filters", filter: %{sort: "area"}) |> render_change()
    load_more.()

    assert length(row_ids(view)) == 100

    for _request <- 1..2, do: load_more.()

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => Enum.at(properties, 300).id, "from" => "map"})

    view |> element("#properties") |> render_hook("load_previous", %{})

    assert length(row_ids(view)) == 70
  end

  @tag :tmp_dir
  test "a row shows its Property's first photo as a thumbnail, and a row without photos a placeholder tile",
       %{conn: conn, tmp_dir: tmp_dir} do
    owner = owner_fixture()
    with_photos = property_fixture(%{owner: owner, name: "Alfa Park"})
    without_photos = property_fixture(%{owner: owner, name: "Beta Park"})
    [_first, second] = photos_fixture(with_photos, tmp_dir, 2)
    {:ok, _moved} = Properties.move_photo(Scope.for_owner(owner), second.id, :up)

    {:ok, view, _html} = live(conn, ~p"/")

    assert attribute(
             view,
             "#select-properties-#{with_photos.id} img[data-role='thumbnail']",
             "src"
           ) ==
             Storage.url(second.storage_key)

    assert attribute(view, "#select-properties-#{with_photos.id} img", "alt") == ""
    assert attribute(view, "#select-properties-#{with_photos.id} img", "loading") == "lazy"

    refute has_element?(
             view,
             "#select-properties-#{with_photos.id} [data-role='thumbnail-placeholder']"
           )

    assert attribute(
             view,
             "#select-properties-#{without_photos.id} [data-role='thumbnail-placeholder']",
             "aria-hidden"
           ) == "true"

    refute has_element?(view, "#select-properties-#{without_photos.id} img")
  end

  @tag :tmp_dir
  test "a selected row keeps its thumbnail", %{conn: conn, tmp_dir: tmp_dir} do
    property = property_fixture(%{name: "Alfa Park"})
    [photo] = photos_fixture(property, tmp_dir, 1)

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element("#property-map")
    |> render_hook("select_property", %{"id" => property.id, "from" => "map"})

    assert has_element?(view, "#properties-#{property.id}[data-selected]")

    assert attribute(view, "#select-properties-#{property.id} img[data-role='thumbnail']", "src") ==
             Storage.url(photo.storage_key)
  end

  @tag :tmp_dir
  test "rows loaded with Pokaż kolejne have thumbnails too", %{conn: conn, tmp_dir: tmp_dir} do
    properties = numbered_properties_fixture(51, %{})
    last = List.last(properties)
    [photo] = photos_fixture(last, tmp_dir, 1)

    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#load-more") |> render_click()

    assert attribute(view, "#select-properties-#{last.id} img[data-role='thumbnail']", "src") ==
             Storage.url(photo.storage_key)
  end

  defp numbered_properties_fixture(count, attrs) do
    owner = owner_fixture()

    for number <- 1..count do
      name = "Park " <> String.pad_leading(Integer.to_string(number), 3, "0")
      property_fixture(Map.merge(%{owner: owner, name: name}, attrs))
    end
  end

  defp warsaw_area, do: %{"west" => 20.5, "south" => 52.0, "east" => 21.5, "north" => 52.5}

  defp row_id(property), do: "properties-#{property.id}"

  defp row_ids(view), do: ids(view, "#properties > div")

  defp photos_fixture(%Property{} = property, tmp_dir, count) do
    property = AwareRental.Repo.preload(property, :owner)
    scope = Scope.for_owner(property.owner)
    path = PhotoFixtures.jpeg_file_fixture(tmp_dir)

    for _photo <- 1..count do
      {:ok, photo} = Properties.add_photo(scope, property.id, %{path: path})
      photo
    end
  end
end
