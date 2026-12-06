defmodule AwareRentalWeb.Panel.OverviewLiveTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import AwareRental.InquiriesFixtures
  import AwareRental.PropertiesFixtures
  import Phoenix.LiveViewTest

  alias AwareRental.Properties
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.Repo

  @nbsp " "

  test "a signed-in Owner sees their Owner's name, the heading and the intro", %{conn: conn} do
    owner = owner_fixture(%{name: "Panattoni"})
    user = user_fixture(%{owner: owner})

    {:ok, view, _html} = conn |> log_in_user(user) |> live(~p"/panel")

    assert text(view, "#owner-name") == "Panattoni"
    assert text(view, "h1") == "Twoja powierzchnia w jednym widoku"

    assert text(view, "#overview-intro") ==
             "Każdy pasek to jedna nieruchomość. Każdy blok to jeden moduł, w skali jego powierzchni."

    assert page_title(view) == "Panel właściciela · AwareRental"
  end

  test "the panel header has the Owner menu with the overview current, the Tenant view and Wyloguj",
       %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    assert has_element?(
             view,
             "nav[aria-label='Menu właściciela'] #panel-nav-overview[href='/panel'][aria-current='page']"
           )

    assert text(view, "#panel-nav-overview") == "Powierzchnia i najemcy"
    assert has_element?(view, "#tenant-view-link[href='/']")
    assert text(view, "#tenant-view-link") == "Widok najemcy"
    assert has_element?(view, "#logout-link[href='/wyloguj'][data-method='delete']")
    refute has_element?(view, "#owner-login-link")
    refute has_element?(view, "#panel-link")
  end

  test "Widok najemcy opens the search", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    assert {:error, {:redirect, %{to: "/"}}} =
             view |> element("#tenant-view-link") |> render_click()
  end

  test "a visitor who is not signed in is sent to the sign-in page", %{conn: conn} do
    conn = get(conn, ~p"/panel")

    assert redirected_to(conn) == "/logowanie"
    assert Phoenix.Flash.get(conn.assigns.flash, :error) == "Zaloguj się, żeby otworzyć panel."
  end

  test "a visitor connecting the panel live view is sent to the sign-in page", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/logowanie", flash: flash}}} = live(conn, ~p"/panel")

    assert flash == %{"error" => "Zaloguj się, żeby otworzyć panel."}
  end

  test "a visitor sent to sign in from a panel address lands back on it after signing in", %{
    conn: conn
  } do
    user = user_fixture()

    conn = get(conn, ~p"/panel?#{%{"widok" => "wszystkie"}}")
    assert redirected_to(conn) == "/logowanie"

    conn =
      conn
      |> recycle()
      |> post(~p"/logowanie", %{
        "user" => %{"email" => user.email, "password" => valid_user_password()}
      })

    assert redirected_to(conn) == "/panel?widok=wszystkie"
  end

  test "a user whose approval was withdrawn after signing in is sent to the sign-in page", %{
    conn: conn
  } do
    user = user_fixture()
    conn = log_in_user(conn, user)
    user |> Ecto.Changeset.change(approved_at: nil) |> Repo.update!()

    conn = get(conn, ~p"/panel")

    assert redirected_to(conn) == "/logowanie"
  end

  test "an unapproved user's session does not open the panel", %{conn: conn} do
    user = unapproved_user_fixture()

    conn = conn |> log_in_user(user) |> get(~p"/panel")

    assert redirected_to(conn) == "/logowanie"
  end

  test "an Owner sees only their own Properties, by name", %{conn: conn} do
    owner = owner_fixture()
    lublin = property_fixture(%{owner: owner, name: "Park Lublin"})
    krakow = property_fixture(%{owner: owner, name: "Park Kraków"})
    foreign = property_fixture(%{name: "Park Innego Właściciela"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert card_ids(view) == ["properties-#{krakow.id}", "properties-#{lublin.id}"]
    refute has_element?(view, "#properties-#{foreign.id}")
    refute render(view) =~ "Park Innego Właściciela"
  end

  test "an Owner without Properties is told they have none yet", %{conn: conn} do
    property_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    assert text(view, "#no-properties") == "Nie masz jeszcze żadnej nieruchomości."
    assert card_ids(view) == []
    refute has_element?(view, "#show-more-properties")
  end

  test "the summary counts the Owner's Properties, available area, views, Inquiries, qualified and site visits",
       %{conn: conn} do
    owner = owner_fixture()
    first = property_fixture(%{owner: owner, available_area_m2: 2_380})
    property_fixture(%{owner: owner, total_area_m2: 46_751, available_area_m2: 12_913})
    foreign = property_fixture(%{total_area_m2: 120_000, available_area_m2: 99_000})
    Enum.each(1..3, fn _view -> Properties.record_view(first) end)
    Properties.record_view(foreign)

    for status <- [:new, :qualified, :visit, :visit] do
      inquiry_fixture(first, status)
    end

    inquiry_fixture(foreign, :qualified)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert summary_tiles(view) == [
             %{role: "properties", label: "Nieruchomości", value: "2"},
             %{role: "available", label: "Dostępne", value: "15#{@nbsp}293#{@nbsp}m²"},
             %{role: "views", label: "Wyświetlenia ofert", value: "3"},
             %{role: "inquiries", label: "Zapytania", value: "4"},
             %{role: "qualified", label: "Zakwalifikowane", value: "3"},
             %{role: "visits", label: "Wizyty na miejscu", value: "2"}
           ]

    assert attribute(view, "#summary [data-role='available']", "data-highlighted") == "true"
    assert texts(view, "#summary > div[data-highlighted]") == ["Dostępne 15#{@nbsp}293#{@nbsp}m²"]
  end

  test "the summary is one labelled section holding a description list of six cells", %{
    conn: conn
  } do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    assert attribute(view, "section#summary-section", "aria-label") == "Podsumowanie"
    assert has_element?(view, "section#summary-section > dl#summary")
    assert attribute(view, "#summary", "role") == nil
    assert length(texts(view, "#summary > div")) == 6
  end

  test "the legend names the four Unit statuses", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    assert texts(view, "#occupancy-legend li") == [
             "Wynajęte",
             "W negocjacjach",
             "Dostępne",
             "W przygotowaniu"
           ]

    assert has_element?(view, "#legend-leased .bg-ink")
    assert has_element?(view, "#legend-negotiating .border-dashed.border-brand")
    assert has_element?(view, "#legend-available .bg-brand-soft.border-brand")
    assert has_element?(view, "#legend-in_preparation .bg-hatched")
  end

  test "a Property's Units are blocks sized by area with the tenant or the status, and the lease end",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})

    leased =
      unit_fixture(%{
        property: property,
        area_m2: 18_900,
        status: :leased,
        tenant_name: "Najemca A, logistyka",
        lease_end: ~D[2029-03-01]
      })

    available = unit_fixture(%{property: property, area_m2: 2_380, status: :available})

    negotiating =
      unit_fixture(%{
        property: property,
        area_m2: 12_913,
        status: :negotiating,
        tenant_name: "Rozmowy z jednym najemcą"
      })

    preparing = unit_fixture(%{property: property, area_m2: 500, status: :in_preparation})

    leased_without_tenant =
      unit_fixture(%{
        property: property,
        area_m2: 7_000,
        status: :leased,
        lease_end: ~D[2027-06-01]
      })

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert blocks(view, "#occupancy-#{property.id}") == [
             %{
               id: "unit-#{leased.id}",
               text: "18#{@nbsp}900#{@nbsp}m² Najemca A, logistyka do 03.2029",
               style: "flex-grow: 18900"
             },
             %{
               id: "unit-#{available.id}",
               text: "2#{@nbsp}380#{@nbsp}m² Wolne",
               style: "flex-grow: 2380"
             },
             %{
               id: "unit-#{negotiating.id}",
               text: "12#{@nbsp}913#{@nbsp}m² Rozmowy z jednym najemcą",
               style: "flex-grow: 12913"
             },
             %{
               id: "unit-#{preparing.id}",
               text: "500#{@nbsp}m² W przygotowaniu",
               style: "flex-grow: 500"
             },
             %{
               id: "unit-#{leased_without_tenant.id}",
               text: "7#{@nbsp}000#{@nbsp}m² Wynajęte do 06.2027",
               style: "flex-grow: 7000"
             }
           ]

    assert text(view, "#unit-#{leased.id} [data-role='tenant']") == "Najemca A, logistyka"
    refute has_element?(view, "#unit-#{leased.id} [data-role='caption']")
    assert text(view, "#unit-#{available.id} [data-role='caption']") == "Wolne"
    assert text(view, "#unit-#{leased.id} [data-role='lease-end']") == "do 03.2029"

    assert attribute(view, "#occupancy-#{property.id}", "role") == "group"

    assert attribute(view, "#occupancy-#{property.id}", "aria-label") ==
             "Moduły: #{property.name}"

    assert attribute(view, "#unit-#{leased.id}", "aria-label") ==
             "18#{@nbsp}900#{@nbsp}m², Wynajęte, Najemca A, logistyka, do 03.2029, Edytuj moduł"

    assert attribute(view, "#unit-#{available.id}", "aria-label") ==
             "2#{@nbsp}380#{@nbsp}m², Dostępne, Edytuj moduł"

    assert attribute(view, "#unit-#{negotiating.id}", "aria-label") ==
             "12#{@nbsp}913#{@nbsp}m², W negocjacjach, Rozmowy z jednym najemcą, Edytuj moduł"

    assert has_element?(view, "button#unit-#{leased.id}.bg-ink[phx-click='edit_unit']")
    assert has_element?(view, "#unit-#{available.id}.bg-brand-soft.border-brand")
    assert has_element?(view, "#unit-#{negotiating.id}.border-dashed.border-brand")
    assert has_element?(view, "#unit-#{preparing.id}.bg-hatched")
  end

  test "a Property without Units shows one block from its own totals and status", %{conn: conn} do
    owner = owner_fixture()
    available = property_fixture(%{owner: owner, name: "A", total_area_m2: 17_970})

    planned =
      property_fixture(%{owner: owner, name: "B", total_area_m2: 240_000, status: :planned})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert blocks(view, "#occupancy-#{available.id}") == [
             %{
               id: "property-block-#{available.id}",
               text: "17#{@nbsp}970#{@nbsp}m² Dostępne od zaraz",
               style: "flex-grow: 17970"
             }
           ]

    assert blocks(view, "#occupancy-#{planned.id}") == [
             %{
               id: "property-block-#{planned.id}",
               text: "240#{@nbsp}000#{@nbsp}m² Planowane",
               style: "flex-grow: 240000"
             }
           ]

    assert has_element?(view, "#property-block-#{available.id}.bg-brand-soft")
    assert has_element?(view, "#property-block-#{planned.id}.bg-hatched")
  end

  test "the first cards are the Properties with Units, then the rest by name", %{conn: conn} do
    owner = owner_fixture()
    plain_a = property_fixture(%{owner: owner, name: "A"})
    with_units_b = property_fixture(%{owner: owner, name: "B"})
    draft_c = draft_property_fixture(%{owner: owner, name: "C"})
    unit_fixture(%{property: with_units_b})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert card_ids(view) == [
             "properties-#{with_units_b.id}",
             "properties-#{plain_a.id}",
             "properties-#{draft_c.id}"
           ]
  end

  test "four Properties are shown first and each click on the button shows the next 20, focusing the first new card",
       %{conn: conn} do
    owner = owner_fixture()
    properties = for index <- 1..25, do: property_fixture(%{owner: owner, name: name_at(index)})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert card_ids(view) == properties |> Enum.take(4) |> Enum.map(&"properties-#{&1.id}")
    assert text(view, "button#show-more-properties") == "Pokaż kolejne 20"
    assert text(view, "#show-more-properties-count") == "Pokazano 4 z 25"
    assert attribute(view, "#show-more-properties", "type") == "button"
    assert attribute(view, "#show-more-properties", "href") == nil

    view |> element("#show-more-properties") |> render_click()

    assert card_ids(view) == properties |> Enum.take(24) |> Enum.map(&"properties-#{&1.id}")
    assert text(view, "#show-more-properties") == "Pokaż kolejne 1"
    assert text(view, "#show-more-properties-count") == "Pokazano 24 z 25"

    fifth = Enum.at(properties, 4)

    assert attribute(view, "#properties-#{fifth.id}", "phx-mounted") ==
             Phoenix.json_library().encode!([["focus", %{}]])

    assert attribute(view, "#properties-#{fifth.id}", "tabindex") == "-1"
    assert attribute(view, "#properties-#{hd(properties).id}", "phx-mounted") == nil

    view |> element("#show-more-properties") |> render_click()

    assert card_ids(view) == Enum.map(properties, &"properties-#{&1.id}")
    refute has_element?(view, "#show-more-properties")
  end

  test "a shown card that loses its last Unit stays in place and the next cards are neither skipped nor repeated",
       %{conn: conn} do
    owner = owner_fixture()

    properties =
      for index <- 1..6 do
        property = property_fixture(%{owner: owner, name: name_at(index)})
        %{property: property, unit: unit_fixture(%{property: property})}
      end

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    first = hd(properties)
    view |> element("#unit-#{first.unit.id}") |> render_click()
    view |> element("#delete-unit") |> render_click()

    assert hd(card_ids(view)) == "properties-#{first.property.id}"

    view |> element("#show-more-properties") |> render_click()

    assert card_ids(view) == Enum.map(properties, &"properties-#{&1.property.id}")
    refute has_element?(view, "#show-more-properties")
  end

  test "a Property not yet shown that gains its first Unit is still loaded once, after the shown cards",
       %{conn: conn} do
    owner = owner_fixture()
    scope = scope_fixture(%{owner: owner})
    properties = for index <- 1..6, do: property_fixture(%{owner: owner, name: name_at(index)})
    last = List.last(properties)

    {:ok, view, _html} = conn |> log_in_user(scope.user) |> live(~p"/panel")

    {:ok, _unit} = Properties.create_unit(scope, last.id, %{area_m2: 1_000, status: :available})
    view |> element("#show-more-properties") |> render_click()

    assert card_ids(view) ==
             Enum.map(
               Enum.take(properties, 4) ++ [last, Enum.at(properties, 4)],
               &"properties-#{&1.id}"
             )
  end

  test "the Property count and cards never include another Owner's Properties", %{conn: conn} do
    owner = owner_fixture()
    for index <- 1..5, do: property_fixture(%{owner: owner, name: name_at(index)})
    for _index <- 1..3, do: property_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert text(view, "#show-more-properties-count") == "Pokazano 4 z 5"
    view |> element("#show-more-properties") |> render_click()
    assert length(card_ids(view)) == 5
  end

  test "an Owner with exactly four Properties sees them all without the show-all button", %{
    conn: conn
  } do
    owner = owner_fixture()
    for name <- ["A", "B", "C", "D"], do: property_fixture(%{owner: owner, name: name})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert length(card_ids(view)) == 4
    refute has_element?(view, "#show-more-properties")
  end

  test "a card shows the total, the free area and when availability was confirmed", %{
    conn: conn
  } do
    owner = owner_fixture()
    scope = scope_fixture(%{owner: owner})

    property =
      property_fixture(%{owner: owner, total_area_m2: 46_751, available_area_m2: 2_380})

    confirmed_on = Date.shift(Date.utc_today(), day: -7)
    Properties.confirm_availability(scope, property.id, confirmed_on)

    {:ok, view, _html} = conn |> log_in_user(scope.user) |> live(~p"/panel")

    assert text(view, "#property-figures-#{property.id}") ==
             "46#{@nbsp}751#{@nbsp}m². 2#{@nbsp}380#{@nbsp}m² wolne. Potwierdzono #{dotted(confirmed_on)}."

    assert text(view, "#property-figures-#{property.id} strong") ==
             "2#{@nbsp}380#{@nbsp}m² wolne."

    assert text(view, "#confirm-availability-#{property.id}") == "Potwierdź dostępność"
    refute has_element?(view, "#confirm-availability-#{property.id}.bg-brand")
  end

  test "with nothing free the card names the area being negotiated, never 0 m² wolne", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, total_area_m2: 52_302})
    unit_fixture(%{property: property, area_m2: 30_000, status: :leased})
    unit_fixture(%{property: property, area_m2: 10_000, status: :negotiating})
    unit_fixture(%{property: property, area_m2: 2_913, status: :negotiating})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert text(view, "#property-figures-#{property.id}") ==
             "52#{@nbsp}302#{@nbsp}m². 12#{@nbsp}913#{@nbsp}m² w negocjacjach. Dostępność jeszcze niepotwierdzona."

    assert text(view, "#property-figures-#{property.id} [data-role='negotiating-area']") ==
             "12#{@nbsp}913#{@nbsp}m² w negocjacjach."

    refute has_element?(view, "#property-figures-#{property.id} [data-role='free-area']")
  end

  test "with nothing free and nothing negotiated the card has no bold part", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, total_area_m2: 20_000})
    unit_fixture(%{property: property, area_m2: 20_000, status: :leased})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert text(view, "#property-figures-#{property.id}") ==
             "20#{@nbsp}000#{@nbsp}m². Dostępność jeszcze niepotwierdzona."

    refute has_element?(view, "#property-figures-#{property.id} strong")
  end

  test "a card under construction shows the total and the completion date line without a free area",
       %{conn: conn} do
    owner = owner_fixture()

    property =
      property_fixture(%{
        owner: owner,
        status: :under_construction,
        total_area_m2: 240_000,
        available_area_m2: 0
      })

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert text(view, "#property-figures-#{property.id}") ==
             "240#{@nbsp}000#{@nbsp}m². Termin oddania jeszcze nieustalony."
  end

  test "confirming availability stores today, says so on the card and on the public page", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    today = Date.utc_today()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#confirm-availability-#{property.id}") |> render_click()

    assert Repo.reload!(property).availability_confirmed_on == today
    assert text(view, "#confirm-availability-#{property.id}") == "Potwierdzono dziś"
    assert has_element?(view, "#confirm-availability-#{property.id}[disabled]")

    assert text(view, "#property-figures-#{property.id} [data-role='status-line']") ==
             "Potwierdzono #{dotted(today)}."

    {:ok, public_view, _html} = live(build_conn(), ~p"/nieruchomosci/#{Property.slug(property)}")

    assert text(public_view, "[data-role='availability-confirmed']") ==
             "Dostępność potwierdzona #{dotted(today)}"
  end

  test "a stale or missing confirmation asks to confirm now, with the days since or none", %{
    conn: conn
  } do
    owner = owner_fixture()
    scope = scope_fixture(%{owner: owner})
    stale = property_fixture(%{owner: owner, name: "A"})
    never = property_fixture(%{owner: owner, name: "B"})
    fresh = property_fixture(%{owner: owner, name: "C"})
    Properties.confirm_availability(scope, stale.id, Date.shift(Date.utc_today(), day: -17))
    Properties.confirm_availability(scope, fresh.id, Date.shift(Date.utc_today(), day: -14))

    {:ok, view, _html} = conn |> log_in_user(scope.user) |> live(~p"/panel")

    assert status_line(view, stale) == "Bez potwierdzenia od 17 dni."
    assert status_line(view, never) == "Dostępność jeszcze niepotwierdzona."

    assert status_line(view, fresh) ==
             "Potwierdzono #{dotted(Date.shift(Date.utc_today(), day: -14))}."

    assert text(view, "#confirm-availability-#{stale.id}") == "Potwierdź teraz"
    assert text(view, "#confirm-availability-#{never.id}") == "Potwierdź teraz"
    assert text(view, "#confirm-availability-#{fresh.id}") == "Potwierdź dostępność"
    assert has_element?(view, "#confirm-availability-#{stale.id}.bg-brand")
    assert has_element?(view, "#confirm-availability-#{never.id}.bg-brand")
    refute has_element?(view, "#confirm-availability-#{fresh.id}.bg-brand")
  end

  test "a Property under construction or planned gets the completion date button instead of confirming",
       %{conn: conn} do
    owner = owner_fixture()
    building = property_fixture(%{owner: owner, name: "A", status: :under_construction})
    planned = property_fixture(%{owner: owner, name: "B", status: :planned})
    available = property_fixture(%{owner: owner, name: "C", status: :available})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    for property <- [building, planned] do
      assert text(view, "#set-completion-date-#{property.id}") == "Ustaw termin oddania"
      assert attribute(view, "#set-completion-date-#{property.id}", "aria-expanded") == "false"
      refute has_element?(view, "#completion-form-#{property.id}")
      refute has_element?(view, "#confirm-availability-#{property.id}")
      assert status_line(view, property) == "Termin oddania jeszcze nieustalony."
    end

    refute has_element?(view, "#set-completion-date-#{available.id}")
    assert has_element?(view, "#confirm-availability-#{available.id}")
  end

  test "Ustaw termin oddania reveals the date field under the heading and hides it again", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, status: :under_construction})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#set-completion-date-#{property.id}") |> render_click()

    assert has_element?(view, "#completion-form-#{property.id} input[type='date']")
    assert text(view, "#completion-form-#{property.id} label") == "Termin oddania"
    assert text(view, "#save-completion-date-#{property.id}") == "Zapisz termin"
    assert attribute(view, "#set-completion-date-#{property.id}", "aria-expanded") == "true"

    view |> element("#set-completion-date-#{property.id}") |> render_click()

    refute has_element?(view, "#completion-form-#{property.id}")
  end

  test "a completion date set on the panel is shown on the card and the public page", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, status: :under_construction})
    completion_date = Date.shift(Date.utc_today(), month: 6)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#set-completion-date-#{property.id}") |> render_click()

    view
    |> form("#completion-form-#{property.id}",
      completion: %{completion_date: Date.to_iso8601(completion_date)}
    )
    |> render_submit()

    assert Repo.reload!(property).completion_date == completion_date
    assert status_line(view, property) == "Termin oddania #{dotted(completion_date)}."
    refute has_element?(view, "#completion-form-#{property.id}")

    {:ok, public_view, _html} = live(build_conn(), ~p"/nieruchomosci/#{Property.slug(property)}")

    assert public_view |> element("#areas") |> render() =~ dotted(completion_date)
  end

  test "a completion date in the past is refused with an error on the card", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, status: :planned})
    yesterday = Date.shift(Date.utc_today(), day: -1)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#set-completion-date-#{property.id}") |> render_click()

    view
    |> form("#completion-form-#{property.id}",
      completion: %{completion_date: Date.to_iso8601(yesterday)}
    )
    |> render_submit()

    assert text(view, "#completion-#{property.id}_completion_date-error") ==
             "Termin oddania nie może być w przeszłości"

    assert Repo.reload!(property).completion_date == nil
  end

  test "Dodaj moduł adds a Unit to the Property, re-sizes its bar and refreshes the summary", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, available_area_m2: 9_999})
    unit_fixture(%{property: property, area_m2: 10_695, status: :leased})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#add-unit-#{property.id}") |> render_click()

    assert text(view, "#unit-editor-title") == "Nowy moduł"
    refute has_element?(view, "#delete-unit")

    view
    |> form("#unit-form",
      unit: %{
        label: "B2",
        area_m2: "7275",
        status: "available",
        tenant_name: "",
        lease_end: ""
      }
    )
    |> render_submit()

    refute has_element?(view, "#unit-editor")
    [unit] = Unit |> Repo.all() |> Enum.filter(&(&1.status == :available))
    assert unit.label == "B2"
    assert unit.property_id == property.id

    assert text(view, "#unit-#{unit.id}") == "7#{@nbsp}275#{@nbsp}m² Wolne"

    assert text(view, "#property-figures-#{property.id} strong") ==
             "7#{@nbsp}275#{@nbsp}m² wolne."

    assert text(view, "#summary [data-role='available'] [data-role='value']") ==
             "7#{@nbsp}275#{@nbsp}m²"
  end

  test "clicking a Unit opens it for editing and saving changes its block", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})

    unit =
      unit_fixture(%{
        property: property,
        label: "A1",
        area_m2: 12_420,
        status: :leased,
        tenant_name: "Najemca B, e-commerce",
        lease_end: ~D[2028-09-01]
      })

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#unit-#{unit.id}") |> render_click()

    assert text(view, "#unit-editor-title") == "Edytuj moduł"
    assert attribute(view, "#unit_label", "value") == "A1"
    assert attribute(view, "#unit_area_m2", "value") == "12420"
    assert attribute(view, "#unit_status option[selected]", "value") == "leased"
    assert attribute(view, "#unit_tenant_name", "value") == "Najemca B, e-commerce"
    assert attribute(view, "#unit_lease_end", "value") == "2028-09"
    assert attribute(view, "#unit_lease_end", "type") == "month"

    view
    |> form("#unit-form",
      unit: %{area_m2: "13000", status: "leased", tenant_name: "Najemca D", lease_end: "2031-01"}
    )
    |> render_submit()

    assert %Unit{area_m2: 13_000, tenant_name: "Najemca D", lease_end: ~D[2031-01-01]} =
             Repo.reload!(unit)

    assert text(view, "#unit-#{unit.id}") ==
             "13#{@nbsp}000#{@nbsp}m² Najemca D do 01.2031"

    assert attribute(view, "#unit-#{unit.id}", "style") == "flex-grow: 13000"
  end

  test "an invalid area is shown as an error and nothing is saved", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    unit = unit_fixture(%{property: property, area_m2: 2_000})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#unit-#{unit.id}") |> render_click()
    view |> form("#unit-form", unit: %{area_m2: "0"}) |> render_change()

    assert text(view, "#unit_area_m2-error") == "Podaj powierzchnię większą od zera"

    view |> form("#unit-form", unit: %{area_m2: "0"}) |> render_submit()

    assert text(view, "#unit_area_m2-error") == "Podaj powierzchnię większą od zera"
    assert has_element?(view, "#unit-editor")
    assert Repo.reload!(unit).area_m2 == 2_000
  end

  test "Usuń deletes the Unit after confirmation and takes its block away", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    kept = unit_fixture(%{property: property, area_m2: 10_695, status: :leased})
    deleted = unit_fixture(%{property: property, area_m2: 7_275})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#unit-#{deleted.id}") |> render_click()

    assert attribute(view, "#delete-unit", "data-confirm") == "Usunąć ten moduł?"

    view |> element("#delete-unit") |> render_click()

    refute has_element?(view, "#unit-editor")
    refute has_element?(view, "#unit-#{deleted.id}")
    assert has_element?(view, "#unit-#{kept.id}")
    assert Repo.all(Unit) |> Enum.map(& &1.id) == [kept.id]
    refute has_element?(view, "#property-figures-#{property.id} strong")
  end

  test "Anuluj and the Escape key close the Unit form without saving", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    unit = unit_fixture(%{property: property, area_m2: 2_000})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#unit-#{unit.id}") |> render_click()
    view |> form("#unit-form", unit: %{area_m2: "3000"}) |> render_change()
    view |> element("#cancel-unit") |> render_click()

    refute has_element?(view, "#unit-editor")

    view |> element("#unit-#{unit.id}") |> render_click()
    view |> element("#unit-editor") |> render_keydown(%{"key" => "Escape"})

    refute has_element?(view, "#unit-editor")
    assert Repo.reload!(unit).area_m2 == 2_000
  end

  test "after a Unit change the card's free area and the public search row follow the available Units",
       %{conn: conn} do
    owner = owner_fixture()

    property =
      property_fixture(%{
        owner: owner,
        name: "Park Lublin",
        total_area_m2: 46_751,
        available_area_m2: 12_913
      })

    unit = unit_fixture(%{property: property, area_m2: 12_913, status: :available})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#unit-#{unit.id}") |> render_click()
    view |> form("#unit-form", unit: %{status: "negotiating"}) |> render_submit()

    assert text(view, "#property-figures-#{property.id} strong") ==
             "12#{@nbsp}913#{@nbsp}m² w negocjacjach."

    {:ok, search_view, _html} = live(build_conn(), ~p"/")

    assert text(search_view, "#properties-#{property.id} [data-role='available-area']") ==
             "Dostępne: 0#{@nbsp}m²"
  end

  test "a Property's name links to its public page", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, name: "Park Lublin"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert attribute(view, "#property-link-#{property.id}", "href") ==
             "/nieruchomosci/#{Property.slug(property)}"

    assert text(view, "#property-link-#{property.id}") == "Park Lublin"
  end

  test "events naming another Owner's Property or Unit are not found and change nothing", %{
    conn: conn
  } do
    owner = owner_fixture()
    property_fixture(%{owner: owner})
    foreign = property_fixture(%{status: :planned})
    foreign_unit = unit_fixture(%{property: foreign, area_m2: 2_000})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    for {event, params} <- [
          {"confirm_availability", %{"property_id" => foreign.id}},
          {"toggle_completion_form", %{"property_id" => foreign.id}},
          {"set_completion_date",
           %{
             "property_id" => foreign.id,
             "completion" => %{"completion_date" => Date.to_iso8601(Date.utc_today())}
           }},
          {"new_unit", %{"property_id" => foreign.id}},
          {"edit_unit", %{"unit_id" => foreign_unit.id}}
        ] do
      render_click(view, event, params)

      assert text(view, "#flash-error") == "Nie znaleziono."
      refute has_element?(view, "#unit-editor")
    end

    foreign = Repo.reload!(foreign)
    assert foreign.availability_confirmed_on == nil
    assert foreign.completion_date == nil
    assert Repo.reload!(foreign_unit).area_m2 == 2_000
    assert Repo.aggregate(Unit, :count) == 1
  end

  test "hostile payloads show not found or are ignored, and change nothing", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    unit = unit_fixture(%{property: property, area_m2: 2_000})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    render_click(view, "edit_unit", %{"unit_id" => %{"id" => unit.id}})
    render_click(view, "edit_unit", %{"unit_id" => "99999999999999999999"})
    render_click(view, "edit_unit", %{})
    render_click(view, "confirm_availability", %{"property_id" => ["1"]})
    render_click(view, "new_unit", %{"property_id" => "1 OR 1=1"})
    render_click(view, "set_completion_date", %{"property_id" => nil, "completion" => "x"})
    render_click(view, "save_unit", %{"unit" => %{"area_m2" => "1"}})
    render_click(view, "delete_unit", %{"unit_id" => unit.id})
    render_click(view, "validate_unit", %{"unit" => ["x"]})

    assert text(view, "#flash-error") == "Nie znaleziono."
    refute has_element?(view, "#unit-editor")

    view |> element("#unit-#{unit.id}") |> render_click()
    render_submit(view, "save_unit", %{"unit" => "x"})
    render_change(view, "validate_unit", %{"unit" => ["x"]})

    assert Repo.reload!(unit).area_m2 == 2_000
    assert Repo.aggregate(Unit, :count) == 1
    assert Repo.reload!(property).availability_confirmed_on == nil
  end

  test "saving a Unit naming another Owner's Property keeps it on the Owner's own Property", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    foreign = property_fixture()
    unit = unit_fixture(%{property: property, area_m2: 2_000})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#unit-#{unit.id}") |> render_click()

    render_submit(view, "save_unit", %{
      "unit" => %{"area_m2" => "2500", "status" => "available", "property_id" => foreign.id}
    })

    view |> element("#add-unit-#{property.id}") |> render_click()

    render_submit(view, "save_unit", %{
      "unit" => %{"area_m2" => "700", "status" => "available", "property_id" => foreign.id}
    })

    assert Unit |> Repo.all() |> Enum.map(&{&1.area_m2, &1.property_id}) |> Enum.sort() == [
             {700, property.id},
             {2_500, property.id}
           ]

    assert Repo.reload!(foreign).available_area_m2 == 3_000
  end

  test "a crafted confirmation for a Property under construction shows an error and changes nothing",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, status: :under_construction})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    render_click(view, "confirm_availability", %{"property_id" => property.id})

    assert text(view, "#flash-error") ==
             "Dostępność potwierdzisz tylko dla obiektu dostępnego od zaraz."

    assert Repo.reload!(property).availability_confirmed_on == nil
    refute has_element?(view, "#confirm-availability-#{property.id}")
  end

  test "a crafted completion date toggle for an available Property shows no date field", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, status: :available})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    render_click(view, "toggle_completion_form", %{"property_id" => property.id})

    refute has_element?(view, "#completion-form-#{property.id}")
    assert has_element?(view, "#confirm-availability-#{property.id}")
  end

  test "a crafted event for a hidden Property while the list is collapsed adds no card", %{
    conn: conn
  } do
    owner = owner_fixture()

    [_a, _b, _c, _d, hidden] =
      properties =
      for name <- ["A", "B", "C", "D", "E"], do: property_fixture(%{owner: owner, name: name})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    render_click(view, "confirm_availability", %{"property_id" => hidden.id})
    render_click(view, "new_unit", %{"property_id" => hidden.id})
    render_submit(view, "save_unit", %{"unit" => %{"area_m2" => "700", "status" => "available"}})

    assert card_ids(view) == properties |> Enum.take(4) |> Enum.map(&"properties-#{&1.id}")
    assert Repo.reload!(hidden).available_area_m2 == 700
  end

  test "the rents strip counts the Owner's Properties without a rent and links to filling them in",
       %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner})
    property_fixture(%{owner: owner})
    property_fixture(%{owner: owner, base_rent_eur_m2: 4})
    property_fixture()
    conn = log_in_user(conn, user_fixture(%{owner: owner}))

    {:ok, view, _html} = live(conn, ~p"/panel")

    assert text(view, "#billing") ==
             "Zapytania trafiają prosto do Twojego działu najmu Bez pośrednika po drodze. Rozliczenie: [MODEL OPŁAT]. Najemca nie płaci nic."

    assert text(view, "#rents") ==
             "Podaj stawki czynszu Najemcy mogą filtrować i sortować po cenie. Oferta bez stawki wypada z takich wyników. Brakuje stawek: 2 Uzupełnij stawki"

    assert has_element?(view, "#billing-and-rents #rents")
    assert attribute(view, "#fill-rents-link", "href") == "/panel/stawki"

    {:ok, rents_view, _html} =
      view |> element("#fill-rents-link") |> render_click() |> follow_redirect(conn)

    assert text(rents_view, "h1") == "Uzupełnij stawki"
  end

  test "with every rent given the rents strip says so without the link", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, base_rent_eur_m2: 4})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert text(view, "#rents") == "Podaj stawki czynszu Wszystkie oferty mają stawkę."
    refute has_element?(view, "#fill-rents-link")
  end

  test "the panel menu links to all offers on the overview", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    assert attribute(view, "#panel-nav-offers", "href") == "/panel#oferty"
    assert text(view, "#panel-nav-offers") == "Wszystkie oferty"
    refute has_element?(view, "#panel-nav-offers[aria-current]")
  end

  test "the offers table lists all the Owner's Properties with their figures, and no other Owner's",
       %{conn: conn} do
    owner = owner_fixture()

    available =
      property_fixture(%{
        owner: owner,
        name: "Park A",
        voivodeship: :slaskie,
        total_area_m2: 46_751,
        available_area_m2: 2_380,
        base_rent_eur_m2: "4.5"
      })

    planned =
      property_fixture(%{
        owner: owner,
        name: "Park B",
        status: :planned,
        total_area_m2: 240_000,
        available_area_m2: nil
      })

    foreign = property_fixture(%{name: "Obcy park"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert text(view, "#oferty h2") == "Wszystkie Twoje oferty"
    assert has_element?(view, "#offers-card #offers-heading")
    assert has_element?(view, "#offers-card #offers-filter")
    assert has_element?(view, "#offers-card #export-offers")
    assert has_element?(view, "#offers-card #offers-table")
    assert text(view, "#offers-filter label[for='status']") == "Status"

    assert offer_rows(view) == [
             "Park A śląskie 46#{@nbsp}751#{@nbsp}m² 2#{@nbsp}380#{@nbsp}m² 4,50#{@nbsp}€/m² Dostępne od zaraz",
             "Park B mazowieckie 240#{@nbsp}000#{@nbsp}m² Na zapytanie — Planowane"
           ]

    assert attribute(view, "#offer-link-#{available.id}", "href") ==
             "/nieruchomosci/#{Property.slug(available)}"

    assert has_element?(view, "#offers-#{planned.id}")
    refute has_element?(view, "#offers-#{foreign.id}")
    assert attribute(view, "#export-offers", "href") == "/panel/oferty.csv"

    assert texts(view, "#offers-table thead th") == [
             "Nieruchomość",
             "Województwo",
             "Całkowita",
             "Dostępne",
             "Czynsz",
             "Status"
           ]

    assert texts(view, "#offers-filter option") == [
             "Wszystkie statusy",
             "Dostępne od zaraz",
             "W budowie",
             "Planowane"
           ]
  end

  test "the status filter is kept in the address and narrows the offers table and the export", %{
    conn: conn
  } do
    owner = owner_fixture()
    property_fixture(%{owner: owner, name: "Park A"})
    building = property_fixture(%{owner: owner, name: "Park B", status: :under_construction})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> form("#offers-filter", %{status: "under_construction"}) |> render_change()

    assert_patch(view, "/panel?status=under_construction")
    assert offer_ids(view) == ["offers-#{building.id}"]
    assert attribute(view, "#offers-filter option[selected]", "value") == "under_construction"

    assert attribute(view, "#export-offers", "href") ==
             "/panel/oferty.csv?status=under_construction"

    view |> form("#offers-filter", %{status: ""}) |> render_change()

    assert_patch(view, "/panel")
    assert length(offer_ids(view)) == 2
  end

  test "the offers table shows 50 rows at a time and the button loads the rest; a status change returns it to the first page",
       %{conn: conn} do
    owner = owner_fixture()
    offers = for index <- 1..52, do: property_fixture(%{owner: owner, name: name_at(index)})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert offer_ids(view) == offers |> Enum.take(50) |> Enum.map(&"offers-#{&1.id}")
    assert text(view, "#show-more-offers") == "Pokaż kolejne 2"
    assert text(view, "#show-more-offers-count") == "Pokazano 50 z 52"

    view |> element("#show-more-offers") |> render_click()

    assert offer_ids(view) == Enum.map(offers, &"offers-#{&1.id}")
    refute has_element?(view, "#show-more-offers")

    view |> form("#offers-filter", %{status: "available"}) |> render_change()

    assert offer_ids(view) == offers |> Enum.take(50) |> Enum.map(&"offers-#{&1.id}")
    assert text(view, "#show-more-offers-count") == "Pokazano 50 z 52"
  end

  test "loading the offers table's last page moves focus to its first new row", %{conn: conn} do
    owner = owner_fixture()
    offers = for index <- 1..51, do: property_fixture(%{owner: owner, name: name_at(index)})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert attribute(view, "#offer-link-#{hd(offers).id}", "phx-mounted") == nil

    view |> element("#show-more-offers") |> render_click()

    assert attribute(view, "#offer-link-#{List.last(offers).id}", "phx-mounted") ==
             Phoenix.json_library().encode!([["focus", %{}]])
  end

  test "a Unit block with a tenant names its status in a tooltip", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    leased = unit_fixture(%{property: property, status: :leased, tenant_name: "Najemca A"})
    free = unit_fixture(%{property: property, status: :available})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert attribute(view, "#unit-#{leased.id}", "title") == "Wynajęte"
    assert attribute(view, "#unit-#{free.id}", "title") == nil
  end

  test "opening the panel with a status in the address filters the offers, and an unknown one is ignored",
       %{conn: conn} do
    owner = owner_fixture()
    user = user_fixture(%{owner: owner})
    available = property_fixture(%{owner: owner, name: "Park A"})
    planned = property_fixture(%{owner: owner, name: "Park B", status: :planned})

    {:ok, view, _html} = conn |> log_in_user(user) |> live(~p"/panel?status=planned")

    assert offer_ids(view) == ["offers-#{planned.id}"]

    {:ok, view, _html} = build_conn() |> log_in_user(user) |> live(~p"/panel?status=sold")

    assert offer_ids(view) == ["offers-#{available.id}", "offers-#{planned.id}"]
    assert attribute(view, "#export-offers", "href") == "/panel/oferty.csv"

    render_change(view, "filter_offers", %{"status" => "drop table"})

    assert_patch(view, "/panel")
  end

  test "after a Unit change the matching offers row shows the new available area", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, name: "Park Lublin", available_area_m2: 2_000})
    unit = unit_fixture(%{property: property, area_m2: 2_000, status: :available})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#unit-#{unit.id}") |> render_click()
    view |> form("#unit-form", unit: %{area_m2: "3500"}) |> render_submit()

    assert text(view, "#offers-#{property.id} [data-role='available-area']") ==
             "3#{@nbsp}500#{@nbsp}m²"

    view |> element("#unit-#{unit.id}") |> render_click()
    view |> element("#delete-unit") |> render_click()

    assert text(view, "#offers-#{property.id} [data-role='available-area']") == "0#{@nbsp}m²"
  end

  test "a Unit change on a Property outside the status filter adds no offers row", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, name: "Park Lublin"})
    unit = unit_fixture(%{property: property, area_m2: 2_000, status: :available})
    planned = property_fixture(%{owner: owner, name: "Park Planowany", status: :planned})

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel?status=planned")

    view |> element("#unit-#{unit.id}") |> render_click()
    view |> form("#unit-form", unit: %{area_m2: "3500"}) |> render_submit()

    assert offer_ids(view) == ["offers-#{planned.id}"]
  end

  test "a draft card shows the Szkic pill and Usuń szkic instead of availability and Units", %{
    conn: conn
  } do
    owner = owner_fixture()
    draft = draft_property_fixture(%{owner: owner, name: "Park Szkic"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert text(view, "#draft-name-#{draft.id}") == "Park Szkic"
    assert text(view, "#draft-pill-#{draft.id}") == "Szkic"
    assert text(view, "#delete-draft-#{draft.id}") == "Usuń szkic"
    assert attribute(view, "#delete-draft-#{draft.id}", "data-confirm") == "Usunąć ten szkic?"
    refute has_element?(view, "#property-link-#{draft.id}")
    refute has_element?(view, "#confirm-availability-#{draft.id}")
    refute has_element?(view, "#completion-form-#{draft.id}")
    refute has_element?(view, "#occupancy-#{draft.id}")
    refute has_element?(view, "#add-unit-#{draft.id}")
    assert offer_ids(view) == []
  end

  test "Usuń szkic deletes the draft and takes its card away", %{conn: conn} do
    owner = owner_fixture()
    draft = draft_property_fixture(%{owner: owner})
    kept = property_fixture(%{owner: owner})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    view |> element("#delete-draft-#{draft.id}") |> render_click()

    refute has_element?(view, "#properties-#{draft.id}")
    assert has_element?(view, "#properties-#{kept.id}")
    assert text(view, "#flash-info") == "Usunięto szkic."
    assert Repo.reload(draft) == nil
  end

  test "a crafted draft deletion of a published or another Owner's Property changes nothing", %{
    conn: conn
  } do
    owner = owner_fixture()
    published = property_fixture(%{owner: owner})
    foreign_draft = draft_property_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    render_click(view, "delete_draft", %{"property_id" => published.id})

    assert text(view, "#flash-error") == "Opublikowanej nieruchomości nie usuniesz."

    render_click(view, "delete_draft", %{"property_id" => foreign_draft.id})

    assert text(view, "#flash-error") == "Nie znaleziono."
    assert Repo.reload(published).id == published.id
    assert Repo.reload(foreign_draft).id == foreign_draft.id
  end

  test "Dodaj nieruchomość in the header and in the Owner menu opens the add form", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    assert text(view, "#add-property-button") == "Dodaj nieruchomość"
    assert text(view, "#panel-nav-add-property") == "Dodaj nieruchomość"
    assert has_element?(view, "#panel-nav-add-property[href='/panel/nieruchomosci/nowa']")

    assert {:error, {:live_redirect, %{to: "/panel/nieruchomosci/nowa"}}} =
             view |> element("#add-property-button") |> render_click()
  end

  test "an Owner without Properties is led to add the first one", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    assert text(view, "#no-properties-add-property") == "Dodaj pierwszą nieruchomość"

    assert {:error, {:live_redirect, %{to: "/panel/nieruchomosci/nowa"}}} =
             view |> element("#no-properties-add-property") |> render_click()
  end

  test "a draft card continues the draft and a published card is edited", %{conn: conn} do
    owner = owner_fixture()
    draft = draft_property_fixture(%{owner: owner})
    published = property_fixture(%{owner: owner})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert text(view, "#continue-draft-#{draft.id}") == "Dokończ"
    assert text(view, "#edit-property-#{published.id}") == "Edytuj"
    refute has_element?(view, "#edit-property-#{draft.id}")
    refute has_element?(view, "#continue-draft-#{published.id}")

    draft_edit_path = "/panel/nieruchomosci/#{draft.id}/edytuj"

    assert {:error, {:live_redirect, %{to: ^draft_edit_path}}} =
             view |> element("#continue-draft-#{draft.id}") |> render_click()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")
    published_edit_path = "/panel/nieruchomosci/#{published.id}/edytuj"

    assert {:error, {:live_redirect, %{to: ^published_edit_path}}} =
             view |> element("#edit-property-#{published.id}") |> render_click()
  end

  @tag :tmp_dir
  test "a card shows the main photo as a thumbnail, and a placeholder tile without photos", %{
    conn: conn,
    tmp_dir: tmp_dir
  } do
    owner = owner_fixture()
    scope = scope_fixture(%{owner: owner})
    with_photos = property_fixture(%{owner: owner, name: "Park Ze Zdjęciem"})
    without_photos = property_fixture(%{owner: owner})
    path = AwareRental.PhotoFixtures.jpeg_file_fixture(tmp_dir)
    {:ok, main} = Properties.add_photo(scope, with_photos.id, %{path: path})
    {:ok, _second} = Properties.add_photo(scope, with_photos.id, %{path: path})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert attribute(view, "#property-thumbnail-#{with_photos.id}", "src") ==
             "/uploads/#{main.storage_key}"

    assert attribute(view, "#property-thumbnail-#{with_photos.id}", "alt") ==
             "Park Ze Zdjęciem: zdjęcie główne"

    assert attribute(view, "#property-thumbnail-#{with_photos.id}", "width") == "88"
    assert attribute(view, "#property-thumbnail-#{with_photos.id}", "height") == "60"

    refute has_element?(view, "#property-thumbnail-#{without_photos.id}")
    assert has_element?(view, "#property-thumbnail-placeholder-#{without_photos.id}")
    refute has_element?(view, "#property-thumbnail-placeholder-#{with_photos.id}")

    assert attribute(view, "#property-thumbnail-placeholder-#{without_photos.id}", "aria-hidden") ==
             "true"
  end

  test "beside the Properties the Owner sees the three newest matched requests with a link to all of them, and the top share of each demand group",
       %{conn: conn} do
    owner = owner_fixture()

    property =
      property_fixture(%{
        owner: owner,
        name: "Park Łódź",
        total_area_m2: 20_000,
        available_area_m2: 12_000
      })

    [oldest, older, newer, newest] =
      [
        {%{
           "voivodeship" => "mazowieckie",
           "area_min_m2" => "6000",
           "move_in" => "now",
           "cold_storage" => "true"
         }, ~U[2026-12-01 10:00:00Z]},
        {%{
           "voivodeship" => "mazowieckie",
           "area_min_m2" => "7000",
           "move_in" => "now",
           "cold_storage" => "true"
         }, ~U[2026-12-02 10:00:00Z]},
        {%{"voivodeship" => "", "area_min_m2" => "8000", "move_in" => "within_6_months"},
         ~U[2026-12-03 10:00:00Z]},
        {%{
           "voivodeship" => "",
           "area_min_m2" => "12000",
           "move_in" => "later",
           "heating" => "true"
         }, ~U[2026-12-04 10:00:00Z]}
      ]
      |> Enum.map(fn {attrs, inserted_at} -> matched_inquiry_at(property, attrs, inserted_at) end)

    create_space_request(%{
      "voivodeship" => "slaskie",
      "area_min_m2" => "30000",
      "move_in" => "now"
    })

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert text(view, "#matched-requests-block h2") ==
             "Najemcy szukający takiej powierzchni jak Twoja"

    assert view
           |> render()
           |> LazyHTML.from_fragment()
           |> LazyHTML.query("#matched-requests-block-list > li")
           |> LazyHTML.attribute("id") ==
             [
               "matched-request-#{newest.id}",
               "matched-request-#{newer.id}",
               "matched-request-#{older.id}"
             ]

    refute has_element?(view, "#matched-request-#{oldest.id}")

    assert text(view, "#matched-request-#{newest.id} [data-role='title']") ==
             "12#{@nbsp}000#{@nbsp}m², Cała Polska, później"

    assert text(view, "#matched-request-#{newest.id} [data-role='requirements']") == "Ogrzewanie"

    assert text(view, "#matched-request-#{newest.id} [data-role='property']") ==
             "Pasuje do: Park Łódź"

    assert attribute(view, "#matched-request-#{newest.id}-reply", "href") ==
             "/panel/zapytania?z=#{newest.id}"

    assert text(view, "#matched-requests-all") == "Zobacz wszystkie"
    assert attribute(view, "#matched-requests-all", "href") == "/panel/popyt#matched-requests"

    assert text(view, "#demand-block h2") == "Czego szukają najemcy"
    assert text(view, "#demand-block p") == "Udział w zapotrzebowaniach z ostatnich 30 dni"

    assert texts(view, "#demand-block [data-role='label']") == [
             "mazowieckie",
             "5–10#{@nbsp}tys.#{@nbsp}m²",
             "Od zaraz",
             "Chłodnia",
             "Ogrzewanie"
           ]

    assert texts(view, "#demand-block [data-role='percent']") == [
             "40%",
             "60%",
             "60%",
             "40%",
             "20%"
           ]

    assert view
           |> render()
           |> LazyHTML.from_fragment()
           |> LazyHTML.query("#demand-block [data-role='row']")
           |> LazyHTML.attribute("id") ==
             [
               "demand-block-voivodeship-1",
               "demand-block-area-1",
               "demand-block-move_in-1",
               "demand-block-requirement-1",
               "demand-block-requirement-2"
             ]

    assert attribute(view, "#demand-block-area-1 [aria-hidden]", "aria-hidden") == "true"
    assert attribute(view, "#demand-block-area-1 [data-role='bar']", "style") == "width: 60%"
    assert text(view, "#demand-link") == "Zobacz popyt"
    assert attribute(view, "#demand-link", "href") == "/panel/popyt"

    assert view
           |> render()
           |> LazyHTML.from_fragment()
           |> LazyHTML.query("#owner-properties, #matched-requests-block, #demand-block")
           |> LazyHTML.attribute("id") ==
             ["owner-properties", "matched-requests-block", "demand-block"]
  end

  test "with three matched requests or fewer there is no link to all of them", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, total_area_m2: 20_000, available_area_m2: 12_000})

    for day <- 1..3 do
      matched_inquiry_at(
        property,
        %{"area_min_m2" => "5000"},
        DateTime.add(~U[2026-12-01 10:00:00Z], day, :day)
      )
    end

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel")

    assert length(texts(view, "#matched-requests-block-list > li")) == 3
    refute has_element?(view, "#matched-requests-all")
  end

  test "without matched requests the matched block is hidden while the demand block still shows the period's demand",
       %{conn: conn} do
    for _request <- 1..5, do: create_space_request(%{"area_min_m2" => "5000"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    refute has_element?(view, "#matched-requests-block")
    assert has_element?(view, "#demand-block")
  end

  test "with fewer than 5 requests in the last 30 days the demand block is hidden", %{conn: conn} do
    for _request <- 1..4, do: create_space_request(%{"area_min_m2" => "5000"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    refute has_element?(view, "#demand-block")
  end

  test "the demand block's top Voivodeship is never the row of the remaining Voivodeships", %{
    conn: conn
  } do
    for voivodeship <- ~w(dolnoslaskie lubelskie lubuskie lodzkie mazowieckie slaskie) do
      create_space_request(%{"voivodeship" => voivodeship, "area_min_m2" => "5000"})
    end

    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    assert text(view, "#demand-block-voivodeship-1 [data-role='label']") == "dolnośląskie"
    assert text(view, "#demand-block-voivodeship-1 [data-role='percent']") == "17%"
  end

  test "without matched requests or demand in the last 30 days neither side block is shown", %{
    conn: conn
  } do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    refute has_element?(view, "#matched-requests-block")
    refute has_element?(view, "#demand-block")
  end

  test "every panel page is marked noindex for search engines and sends no canonical address", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    conn = log_in_user(conn, user_fixture(%{owner: owner}))

    for path <- [
          ~p"/panel",
          ~p"/panel/zapytania",
          ~p"/panel/popyt",
          ~p"/panel/stawki",
          ~p"/panel/nieruchomosci/nowa",
          ~p"/panel/nieruchomosci/#{property.id}/edytuj",
          ~p"/panel/zrodla-danych"
        ] do
      response = get(conn, path)
      tags = response |> html_response(200) |> AwareRentalWeb.HeadTags.read()

      assert %{path: path, robots: tags.robots, canonical: tags.canonical} ==
               %{path: path, robots: "noindex, nofollow", canonical: nil}

      assert get_resp_header(response, "x-robots-tag") == ["noindex"]
    end
  end

  defp create_space_request(attrs) do
    {:ok, space_request} =
      AwareRental.SpaceRequests.create_space_request(
        AwareRental.SpaceRequestsFixtures.valid_space_request_attrs(attrs),
        panel_options()
      )

    Oban.drain_queue(queue: :matching)
    space_request
  end

  defp matched_inquiry_at(property, space_request_attrs, inserted_at) do
    {:ok, space_request} =
      AwareRental.SpaceRequests.create_space_request(
        AwareRental.SpaceRequestsFixtures.valid_space_request_attrs(space_request_attrs),
        panel_options()
      )

    Oban.drain_queue(queue: :matching)

    AwareRental.Inquiries.Inquiry
    |> Repo.get_by!(space_request_id: space_request.id, property_id: property.id)
    |> Ecto.Changeset.change(inserted_at: inserted_at)
    |> Repo.update!()
  end

  defp name_at(index), do: "Park #{String.pad_leading(Integer.to_string(index), 3, "0")}"

  defp card_ids(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#owner-properties > article")
    |> LazyHTML.attribute("id")
  end

  defp offer_ids(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#offers > tr[id^='offers-']")
    |> LazyHTML.attribute("id")
  end

  defp offer_rows(view), do: texts(view, "#offers > tr[id^='offers-']")

  defp summary_tiles(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#summary > div")
    |> Enum.map(fn tile ->
      %{
        role: tile |> LazyHTML.attribute("data-role") |> List.first(),
        label: tile |> LazyHTML.query("[data-role='label']") |> squished_text(),
        value: tile |> LazyHTML.query("[data-role='value']") |> squished_text()
      }
    end)
  end

  defp blocks(view, selector) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#{selector} [data-role='block']")
    |> Enum.map(fn block ->
      %{
        id: block |> LazyHTML.attribute("id") |> List.first(),
        text: squished_text(block),
        style: block |> LazyHTML.attribute("style") |> List.first()
      }
    end)
  end

  defp status_line(view, property) do
    text(view, "#property-figures-#{property.id} [data-role='status-line']")
  end

  defp dotted(%Date{} = date), do: Calendar.strftime(date, "%d.%m.%Y")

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
    |> squished_text()
  end

  defp texts(view, selector) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(selector)
    |> Enum.map(&squished_text/1)
  end

  defp squished_text(html) do
    html
    |> LazyHTML.text()
    |> String.split()
    |> Enum.join(" ")
  end
end
