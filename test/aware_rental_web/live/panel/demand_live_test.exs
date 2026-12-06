defmodule AwareRentalWeb.Panel.DemandLiveTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import AwareRental.InquiriesFixtures
  import AwareRental.PropertiesFixtures
  import Phoenix.LiveViewTest

  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Repo
  alias AwareRental.SpaceRequests
  alias AwareRental.SpaceRequests.SpaceRequest
  alias AwareRental.SpaceRequestsFixtures

  @path "/panel/popyt"
  @nbsp " "

  test "the page shows the Owner, the heading, the intro and the filters, and Popyt is the third, current panel menu entry",
       %{conn: conn} do
    owner = owner_fixture(%{name: "Panattoni"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(view, "#owner-name") == "Panattoni"
    assert text(view, "h1") == "Czego szukają najemcy"

    assert text(view, "#demand-intro") ==
             "Udział w zapotrzebowaniach z wybranego okresu. Jedno zapotrzebowanie może trafić do kilku kategorii."

    assert page_title(view) == "Popyt · AwareRental"

    assert texts(view, "#demand-filters label") == ["Województwo", "Okres"]

    assert texts(view, "#filters_woj option") ==
             ["Cała Polska" | Enum.map(AwareRental.Voivodeships.all(), & &1.name)]

    assert texts(view, "#filters_okres option") ==
             ["Ostatnie 30 dni", "Ostatnie 90 dni", "Ostatnie 12 miesięcy"]

    assert attribute(view, "#filters_woj option[selected]", "value") == ""
    assert attribute(view, "#filters_okres option[selected]", "value") == "days_30"

    assert view |> ids("#panel-menu-links a") |> Enum.take(3) ==
             ["panel-nav-overview", "panel-nav-inquiries", "panel-nav-demand"]

    assert text(view, "#panel-nav-demand") == "Popyt"
    assert attribute(view, "#panel-nav-demand", "href") == @path
    assert has_element?(view, "#panel-nav-demand[aria-current='page']")
  end

  test "each card lists its shares of the period's requests as whole percentages with a bar as wide as the share",
       %{conn: conn} do
    recent = DateTime.add(DateTime.utc_now(), -1, :day)

    space_request_at(
      %{
        "voivodeship" => "mazowieckie",
        "area_min_m2" => "10000",
        "move_in" => "within_6_months",
        "food_grade" => "true",
        "loading_docks" => "true"
      },
      recent
    )

    space_request_at(
      %{
        "voivodeship" => "mazowieckie",
        "area_min_m2" => "1500",
        "move_in" => "now",
        "cold_storage" => "true"
      },
      recent
    )

    space_request_at(
      %{
        "voivodeship" => "",
        "area_min_m2" => "2500",
        "move_in" => "now",
        "cold_storage" => "true",
        "property_type" => "light_production"
      },
      recent
    )

    space_request_at(
      %{
        "voivodeship" => "mazowieckie",
        "area_min_m2" => "1500",
        "move_in" => "now",
        "cold_storage" => "true"
      },
      recent
    )

    space_request_at(
      %{"voivodeship" => "", "area_min_m2" => "6000", "move_in" => "later", "heating" => "true"},
      recent
    )

    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    assert text(view, "#demand-total") == "Zapotrzebowań w tym okresie: 5"
    refute has_element?(view, "#demand-empty")
    refute has_element?(view, "#demand-too-few")

    assert text(view, "#demand-voivodeship h2") == "Według województwa"

    assert demand_rows(view, "#demand-voivodeship") == [
             row("mazowieckie", 60),
             row("Dowolna lokalizacja", 40)
           ]

    assert text(view, "#demand-area h2") == "Według powierzchni"

    assert demand_rows(view, "#demand-area") == [
             row("do 2#{@nbsp}tys.#{@nbsp}m²", 40),
             row("2–5#{@nbsp}tys.#{@nbsp}m²", 20),
             row("5–10#{@nbsp}tys.#{@nbsp}m²", 20),
             row("ponad 10#{@nbsp}tys.#{@nbsp}m²", 20)
           ]

    assert text(view, "#demand-move-in h2") == "Według terminu"

    assert demand_rows(view, "#demand-move-in") == [
             row("Od zaraz", 60),
             row("W ciągu 6 miesięcy", 20),
             row("W ciągu 12 miesięcy", 0),
             row("Później", 20)
           ]

    assert text(view, "#demand-requirement h2") == "Według wymagań"

    assert demand_rows(view, "#demand-requirement") == [
             row("Chłodnia", 60),
             row("Ogrzewanie", 20),
             row("Standard spożywczy", 20),
             row("Doki załadunkowe", 20),
             row("Lekka produkcja", 20)
           ]
  end

  test "choosing a Voivodeship and a period keeps them in the address and recounts, nationwide requests included",
       %{conn: conn} do
    for _request <- 1..3 do
      space_request_at(
        %{"voivodeship" => "mazowieckie"},
        DateTime.add(DateTime.utc_now(), -1, :day)
      )
    end

    for _request <- 1..2 do
      space_request_at(%{"voivodeship" => ""}, DateTime.add(DateTime.utc_now(), -60, :day))
    end

    space_request_at(%{"voivodeship" => "slaskie"}, DateTime.add(DateTime.utc_now(), -1, :day))

    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    assert text(view, "#demand-total") == "Zapotrzebowań w tym okresie: 4"

    view
    |> form("#demand-filters", filters: %{woj: "mazowieckie", okres: "days_90"})
    |> render_change()

    assert_patch(view, "/panel/popyt?okres=days_90&woj=mazowieckie")
    assert text(view, "#demand-total") == "Zapotrzebowań w tym okresie: 5"

    assert demand_rows(view, "#demand-voivodeship") == [
             row("mazowieckie", 60),
             row("Dowolna lokalizacja", 40)
           ]

    view |> form("#demand-filters", filters: %{woj: "", okres: "days_30"}) |> render_change()

    assert_patch(view, "/panel/popyt?okres=days_30")
    assert text(view, "#demand-total") == "Zapotrzebowań w tym okresie: 4"
  end

  test "opening the address with filters restores them in the form and the numbers", %{conn: conn} do
    space_request_at(%{"voivodeship" => "slaskie"}, DateTime.add(DateTime.utc_now(), -200, :day))

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture()) |> live("#{@path}?woj=slaskie&okres=months_12")

    assert attribute(view, "#filters_woj option[selected]", "value") == "slaskie"
    assert attribute(view, "#filters_okres option[selected]", "value") == "months_12"
    assert text(view, "#demand-total") == "Zapotrzebowań w tym okresie: 1"
  end

  test "unknown or hostile filter values in the address open the defaults", %{conn: conn} do
    space_request_at(%{"voivodeship" => "slaskie"}, DateTime.add(DateTime.utc_now(), -1, :day))

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture())
      |> live("#{@path}?woj=%3Cscript%3E&okres[]=days_90")

    assert attribute(view, "#filters_woj option[selected]", "value") == ""
    assert attribute(view, "#filters_okres option[selected]", "value") == "days_30"
    assert text(view, "#demand-total") == "Zapotrzebowań w tym okresie: 1"
  end

  test "a filter event that is not a form changes nothing", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live("#{@path}?okres=days_90")

    render_change(view, "filter", %{"filters" => "x"})
    render_change(view, "filter", %{})

    assert attribute(view, "#filters_okres option[selected]", "value") == "days_90"
  end

  test "without requests in the period the page says so and shows no cards", %{conn: conn} do
    space_request_at(%{}, DateTime.add(DateTime.utc_now(), -45, :day))

    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    assert text(view, "#demand-empty") == "W tym okresie nie było zapotrzebowań."
    assert text(view, "#demand-total") == "Zapotrzebowań w tym okresie: 0"
    refute has_element?(view, "#demand-too-few")

    for card <- ~w(#demand-voivodeship #demand-area #demand-move-in #demand-requirement) do
      refute has_element?(view, card)
    end
  end

  test "with 4 requests in the period the page says there are too few to show shares, with 5 it shows the cards",
       %{conn: conn} do
    for _request <- 1..4 do
      space_request_at(%{}, DateTime.add(DateTime.utc_now(), -1, :day))
    end

    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    assert text(view, "#demand-total") == "Zapotrzebowań w tym okresie: 4"

    assert text(view, "#demand-too-few") ==
             "Za mało zapotrzebowań w tym okresie, żeby pokazać udziały."

    refute has_element?(view, "#demand-empty")

    for card <- ~w(#demand-voivodeship #demand-area #demand-move-in #demand-requirement) do
      refute has_element?(view, card)
    end

    space_request_at(%{}, DateTime.add(DateTime.utc_now(), -1, :day))

    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    refute has_element?(view, "#demand-too-few")

    for card <- ~w(#demand-voivodeship #demand-area #demand-move-in #demand-requirement) do
      assert has_element?(view, card)
    end
  end

  test "the matching requests are only those matched to the Owner's Properties, each opening its Inquiry",
       %{conn: conn} do
    owner = owner_fixture()

    property =
      property_fixture(%{
        owner: owner,
        name: "Park Łódź",
        total_area_m2: 20_000,
        available_area_m2: 12_000
      })

    other_property = property_fixture(%{total_area_m2: 20_000, available_area_m2: 12_000})

    create_space_request(%{
      "voivodeship" => "",
      "area_min_m2" => "10000",
      "move_in" => "within_6_months",
      "food_grade" => "true",
      "loading_docks" => "true"
    })

    inquiry = Repo.get_by!(Inquiry, property_id: property.id)
    foreign = Repo.get_by!(Inquiry, property_id: other_property.id)
    conn = log_in_user(conn, user_fixture(%{owner: owner}))

    {:ok, view, _html} = live(conn, @path)

    assert text(view, "#matched-requests h2") ==
             "Zapotrzebowania pasujące do Twoich wolnych modułów"

    assert text(view, "#matched-requests-count") == "Wyniki: 1"

    assert ids(view, "#matched-requests-list > li[id^='matched-request-']") == [
             "matched-request-#{inquiry.id}"
           ]

    refute has_element?(view, "#matched-request-#{foreign.id}")

    item = "#matched-request-#{inquiry.id}"

    assert text(view, "#{item} [data-role='title']") ==
             "10#{@nbsp}000#{@nbsp}m², Cała Polska, w ciągu 6 miesięcy"

    assert text(view, "#{item} [data-role='requirements']") ==
             "Standard spożywczy · Doki załadunkowe"

    assert text(view, "#{item} [data-role='property']") == "Pasuje do: Park Łódź"
    assert text(view, "#matched-request-#{inquiry.id}-reply") == "Odpowiedz"

    assert attribute(view, "#matched-request-#{inquiry.id}-reply", "href") ==
             "/panel/zapytania?z=#{inquiry.id}"

    {:ok, inquiries_view, _html} =
      view
      |> element("#matched-request-#{inquiry.id}-reply")
      |> render_click()
      |> follow_redirect(conn)

    assert attribute(inquiries_view, "#inquiry-link-#{inquiry.id}", "aria-current") == "true"
  end

  test "without matching requests the section says so", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    assert text(view, "#matched-requests-count") == "Wyniki: 0"
    assert text(view, "#no-matched-requests") == "Brak pasujących zapotrzebowań."
  end

  test "choosing a Voivodeship narrows the matching requests to that Voivodeship and to all of Poland, and the count follows",
       %{conn: conn} do
    owner = owner_fixture()

    property_fixture(%{owner: owner, voivodeship: :mazowieckie, available_area_m2: 10_000})
    property_fixture(%{owner: owner, voivodeship: :slaskie, available_area_m2: 10_000})

    for_masovia = create_space_request(%{"voivodeship" => "mazowieckie"})
    nationwide = create_space_request(%{"voivodeship" => ""})
    for_silesia = create_space_request(%{"voivodeship" => "slaskie"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(view, "#matched-requests-count") == "Wyniki: 3"

    view
    |> form("#demand-filters", filters: %{woj: "mazowieckie", okres: "days_30"})
    |> render_change()

    assert ids(view, "#matched-requests-list > li[id^='matched-request-']") == [
             "matched-request-#{inquiry_id(nationwide)}",
             "matched-request-#{inquiry_id(for_masovia)}"
           ]

    refute has_element?(view, "#matched-request-#{inquiry_id(for_silesia)}")
    assert text(view, "#matched-requests-count") == "Wyniki: 2"
    refute has_element?(view, "#no-matched-requests")
  end

  test "with a Voivodeship chosen and no matching request the section says none fits in this Voivodeship",
       %{conn: conn} do
    owner = owner_fixture()

    property_fixture(%{
      owner: owner,
      voivodeship: :slaskie,
      total_area_m2: 20_000,
      available_area_m2: 20_000
    })

    create_space_request(%{"voivodeship" => "slaskie"})

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live("#{@path}?woj=mazowieckie")

    assert ids(view, "#matched-requests-list > li[id^='matched-request-']") == []
    assert text(view, "#matched-requests-count") == "Wyniki: 0"

    assert text(view, "#no-matched-requests") ==
             "Brak pasujących zapotrzebowań w tym województwie."
  end

  test "Voivodeships beyond the top four are counted together as Pozostałe województwa", %{
    conn: conn
  } do
    recent = DateTime.add(DateTime.utc_now(), -1, :day)

    for voivodeship <- ~w(mazowieckie mazowieckie slaskie lodzkie malopolskie wielkopolskie) do
      space_request_at(%{"voivodeship" => voivodeship}, recent)
    end

    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    assert List.last(demand_rows(view, "#demand-voivodeship")) ==
             row("Pozostałe województwa", 17)

    assert length(demand_rows(view, "#demand-voivodeship")) == 5
  end

  test "the filters have labels for screen readers only", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    assert texts(view, "#demand-filters label.sr-only") == ["Województwo", "Okres"]
    assert texts(view, "#demand-filters label:not(.sr-only)") == []
  end

  test "the matching requests come 50 at a time, the count covers all of them and the button loads the rest",
       %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner})

    requests =
      for index <- 1..51 do
        space_request = create_space_request(%{"area_min_m2" => "2000"})

        Inquiry
        |> Repo.get_by!(space_request_id: space_request.id)
        |> Ecto.Changeset.change(
          inserted_at: DateTime.add(~U[2026-12-01 10:00:00Z], -index, :minute)
        )
        |> Repo.update!()
      end

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert ids(view, "#matched-requests-list > li[id^='matched-request-']") ==
             requests |> Enum.take(50) |> Enum.map(&"matched-request-#{&1.id}")

    assert text(view, "#matched-requests-count") == "Wyniki: 51"
    assert text(view, "#show-more-matched-requests") == "Pokaż kolejne 1"
    assert text(view, "#show-more-matched-requests-count") == "Pokazano 50 z 51"

    assert attribute(view, "#matched-request-#{hd(requests).id}-reply", "phx-mounted") == nil

    view |> element("#show-more-matched-requests") |> render_click()

    assert ids(view, "#matched-requests-list > li[id^='matched-request-']") ==
             Enum.map(requests, &"matched-request-#{&1.id}")

    assert attribute(view, "#matched-request-#{List.last(requests).id}-reply", "phx-mounted") ==
             Phoenix.json_library().encode!([["focus", %{}]])

    refute has_element?(view, "#show-more-matched-requests")
  end

  test "no company, Tenant name or email appears anywhere on the page, even for a request with its company shown",
       %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, total_area_m2: 20_000, available_area_m2: 12_000})

    create_space_request(%{
      "voivodeship" => "mazowieckie",
      "area_min_m2" => "5000",
      "name" => "Anna Widoczna",
      "company" => "Widoczna Firma",
      "email" => "anna@widoczna.pl",
      "advisor_email" => "doradca@widoczna.pl",
      "show_company" => "true"
    })

    {:ok, view, html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(view, "#matched-requests-count") == "Wyniki: 1"

    for page <- [html, render(view)], secret <- ["Widoczna", "anna@widoczna.pl", "doradca@"] do
      refute page =~ secret
    end
  end

  test "a visitor who is not signed in is sent to the sign-in page", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/logowanie"}}} = live(conn, @path)
  end

  defp space_request_at(attrs, inserted_at) do
    %SpaceRequest{}
    |> SpaceRequest.changeset(SpaceRequestsFixtures.valid_space_request_attrs(attrs))
    |> Ecto.Changeset.put_change(:inserted_at, DateTime.truncate(inserted_at, :second))
    |> Repo.insert!()
  end

  defp create_space_request(attrs) do
    {:ok, space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(attrs),
        panel_options()
      )

    Oban.drain_queue(queue: :matching)
    space_request
  end

  defp inquiry_id(%SpaceRequest{id: space_request_id}) do
    Repo.get_by!(Inquiry, space_request_id: space_request_id).id
  end

  defp row(label, percent),
    do: %{label: label, percent: "#{percent}%", bar_hidden: "true", width: "width: #{percent}%"}

  defp demand_rows(view, card) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#{card} [data-role='row']")
    |> Enum.map(fn row ->
      %{
        label: row |> LazyHTML.query("[data-role='label']") |> squished_text(),
        percent: row |> LazyHTML.query("[data-role='percent']") |> squished_text(),
        bar_hidden:
          row |> LazyHTML.query("[aria-hidden]") |> LazyHTML.attribute("aria-hidden") |> hd(),
        width: row |> LazyHTML.query("[data-role='bar']") |> LazyHTML.attribute("style") |> hd()
      }
    end)
  end

  defp ids(view, selector) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(selector)
    |> LazyHTML.attribute("id")
  end

  defp attribute(view, selector, name) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(selector)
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
    |> String.split(~r/[ \t\n\r]+/)
    |> Enum.reject(&(&1 == ""))
    |> Enum.join(" ")
  end
end
