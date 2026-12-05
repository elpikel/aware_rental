defmodule AwareRentalWeb.SpaceRequestLiveTest do
  use AwareRentalWeb.ConnCase, async: true
  use Oban.Testing, repo: AwareRental.Repo

  import AwareRental.AccountsFixtures, only: [user_fixture: 1]
  import AwareRental.PropertiesFixtures
  import Phoenix.LiveViewTest
  import Swoosh.TestAssertions

  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Repo
  alias AwareRental.SpaceRequests.SpaceRequest
  alias AwareRental.Workers.DeliverSpaceRequestCopy
  alias AwareRental.Workers.MatchSpaceRequest

  @nbsp " "

  test "the Space Request form shows its four groups, the next steps and the page title",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    assert text(view, "h1") == "Zgłoś zapotrzebowanie"

    assert text(view, "#space-request-intro") ==
             "Opisz, jakiej powierzchni potrzebujesz. Wyślemy opis do właścicieli z pasującą ofertą, także taką, której nie ma jeszcze na mapie."

    assert texts(view, "#space-request-form > fieldset > legend") == [
             "Gdzie i ile",
             "Kiedy i na jak długo",
             "Wymagania",
             "Kontakt"
           ]

    assert texts(view, "#space-request-form label") == [
             "Województwo",
             "Powierzchnia magazynu od (m²)",
             "Powierzchnia magazynu do (m²)",
             "Biuro (m²)",
             "Termin wprowadzenia",
             "Długość najmu",
             "Typ obiektu",
             "Wysokość składowania",
             "Chłodnia",
             "Ogrzewanie",
             "Standard spożywczy",
             "Duża moc przyłączeniowa",
             "Doki załadunkowe",
             "Inne wymagania",
             "Imię i nazwisko",
             "Firma",
             "E-mail służbowy",
             "Telefon",
             "E-mail doradcy (opcjonalnie)",
             "Pokaż właścicielom nazwę firmy",
             "Pokaż tylko parametry, bez nazwy firmy"
           ]

    assert text(view, "#send-space-request") == "Wyślij zapotrzebowanie"
    assert text(view, "#cancel-space-request") == "Anuluj i wróć do mapy"
    assert text(view, "#space-request-next-steps h2") == "Co się stanie dalej"

    assert texts(view, "#space-request-next-steps ol [data-role='step']") == [
             "Dopasujemy zgłoszenie do wolnych modułów i obiektów w budowie.",
             "Właściciele z pasującą ofertą zobaczą je w swoim panelu.",
             "Odpowiedzą bezpośrednio do Ciebie, a jeśli podasz doradcę, także do niego."
           ]

    assert text(view, "#space-request-next-steps [data-role='free-note']") ==
             "Zgłoszenie jest bezpłatne i do niczego nie zobowiązuje."

    assert page_title(view) =~ "Zgłoś zapotrzebowanie"
  end

  test "the header marks Zgłoś zapotrzebowanie as the current page", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    assert attribute(view, "header #nav-space-request", "aria-current") == "page"
    assert attribute(view, "header #nav-search", "aria-current") == nil
  end

  test "the select fields offer every choice with its Polish label", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    assert view |> option_labels("#space_request_voivodeship") |> Enum.take(2) == [
             "Cała Polska",
             "dolnośląskie"
           ]

    assert option_labels(view, "#space_request_move_in") == [
             "Od zaraz",
             "W ciągu 6 miesięcy",
             "W ciągu 12 miesięcy",
             "Później"
           ]

    assert option_labels(view, "#space_request_lease_length") == [
             "Do ustalenia",
             "Do 12 miesięcy",
             "1–3 lata",
             "3–5 lat",
             "Ponad 5 lat"
           ]

    assert option_labels(view, "#space_request_property_type") == [
             "Dowolny",
             "Big box",
             "Małe moduły (SBU)",
             "Logistyka miejska",
             "Lekka produkcja"
           ]

    assert option_labels(view, "#space_request_min_clear_height_m") == [
             "Dowolna",
             "od 8#{@nbsp}m",
             "od 10#{@nbsp}m",
             "od 12#{@nbsp}m"
           ]
  end

  test "an empty form starts for the whole of Poland, from now, lease undecided and the company shown",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    assert selected_value(view, "#space_request_voivodeship") == ""
    assert attribute(view, "#space_request_area_min_m2", "value") == nil
    assert selected_value(view, "#space_request_move_in") == "now"
    assert selected_value(view, "#space_request_lease_length") == "undecided"
    assert selected_value(view, "#space_request_property_type") == ""
    assert selected_value(view, "#space_request_min_clear_height_m") == ""
    assert checked_ids(view) == ["space_request_show_company_true"]
    assert field_errors(view) == %{}
  end

  test "opened from a filtered search the form starts with those filters", %{conn: conn} do
    {:ok, view, _html} =
      live(
        conn,
        ~p"/zapotrzebowanie?woj=mazowieckie&pow=from_5000&termin=within_6_months&typ=big_box&wys=from_10&chlodnia=true&ogrzewanie=true"
      )

    assert selected_value(view, "#space_request_voivodeship") == "mazowieckie"
    assert attribute(view, "#space_request_area_min_m2", "value") == "5000"
    assert attribute(view, "#space_request_area_max_m2", "value") == nil
    assert selected_value(view, "#space_request_move_in") == "within_6_months"
    assert selected_value(view, "#space_request_property_type") == "big_box"
    assert selected_value(view, "#space_request_min_clear_height_m") == "10"

    assert checked_ids(view) == [
             "space_request_cold_storage",
             "space_request_heating",
             "space_request_show_company_true"
           ]
  end

  test "following the banner on the Search screen opens the form with the search filters",
       %{conn: conn} do
    {:ok, search_view, _html} = live(conn, ~p"/?woj=slaskie&pow=from_10000&chlodnia=true")

    {:ok, view, _html} =
      search_view
      |> element("#space-request-link")
      |> render_click()
      |> follow_redirect(conn)

    assert selected_value(view, "#space_request_voivodeship") == "slaskie"
    assert attribute(view, "#space_request_area_min_m2", "value") == "10000"

    assert checked_ids(view) == [
             "space_request_cold_storage",
             "space_request_show_company_true"
           ]
  end

  test "sending a correctly filled form stores the Space Request, confirms it and emails a copy",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie?woj=mazowieckie&chlodnia=true")

    view
    |> form("#space-request-form",
      space_request:
        tenant_form_values(%{
          area_max_m2: "8000",
          office_area_m2: "200",
          lease_length: "years_3_5",
          property_type: "big_box",
          min_clear_height_m: "10",
          loading_docks: "true",
          other_requirements: "Plac manewrowy\ndla 40 TIR-ów"
        })
    )
    |> render_submit()

    assert [
             %SpaceRequest{
               voivodeship: :mazowieckie,
               area_min_m2: 5000,
               area_max_m2: 8000,
               office_area_m2: 200,
               move_in: :within_6_months,
               lease_length: :years_3_5,
               property_type: :big_box,
               min_clear_height_m: 10,
               cold_storage: true,
               heating: false,
               food_grade: false,
               high_power: false,
               loading_docks: true,
               other_requirements: "Plac manewrowy\ndla 40 TIR-ów",
               name: "Anna Nowak",
               company: "Logistyka Sp. z o.o.",
               email: "anna@firma.pl",
               phone: "+48 600 100 200",
               advisor_email: "doradca@cbre.pl",
               show_company: true
             }
           ] = Repo.all(SpaceRequest)

    refute has_element?(view, "#space-request-form")
    assert text(view, "#space-request-sent[role='status'] h2") == "Zapotrzebowanie wysłane"

    assert text(view, "#space-request-sent [data-role='sent-message']") ==
             "Trafiło do właścicieli z pasującą powierzchnią. Odpowiedzi przyjdą na podany e-mail. Kopię zgłoszenia wysłaliśmy też do Ciebie."

    assert attribute(view, "#sent-back-to-map", "href") ==
             "/?chlodnia=true&woj=mazowieckie"

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(
      to: [{"", "anna@firma.pl"}],
      cc: [{"", "doradca@cbre.pl"}],
      subject: "Twoje zapotrzebowanie na AwareRental"
    )
  end

  test "the form shows the sent state at once, with the matching and the Tenant's copy only enqueued",
       %{conn: conn} do
    owner = owner_fixture()
    user_fixture(%{owner: owner})
    property_fixture(%{owner: owner, voivodeship: :lodzkie, available_area_m2: 6_000})

    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    view
    |> form("#space-request-form", space_request: tenant_form_values(%{voivodeship: "lodzkie"}))
    |> render_submit()

    assert has_element?(view, "#space-request-sent[role='status']")
    [%SpaceRequest{id: space_request_id}] = Repo.all(SpaceRequest)
    assert_enqueued(worker: MatchSpaceRequest, args: %{space_request_id: space_request_id})
    assert_enqueued(worker: DeliverSpaceRequestCopy, args: %{space_request_id: space_request_id})
    assert Repo.all(Inquiry) == []
    assert_no_email_sent()
  end

  test "a sent Space Request reaches the matching Owner's panel as an Inquiry from Zapotrzebowanie",
       %{conn: conn} do
    owner = owner_fixture()
    owner_user = user_fixture(%{owner: owner})

    property =
      property_fixture(%{
        owner: owner,
        name: "Park Łódź",
        voivodeship: :lodzkie,
        available_area_m2: 6_000
      })

    property_fixture(%{voivodeship: :slaskie, available_area_m2: 9_000})

    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    view
    |> form("#space-request-form",
      space_request:
        tenant_form_values(%{voivodeship: "lodzkie", other_requirements: "Plac manewrowy"})
    )
    |> render_submit()

    Oban.drain_queue(queue: :matching)
    Oban.drain_queue(queue: :mailers)

    assert_email_sent(subject: "Twoje zapotrzebowanie na AwareRental")
    assert_email_sent(to: [{"", owner_user.email}], subject: "Nowe zapytanie: Park Łódź")

    {:ok, panel, _html} = build_conn() |> log_in_user(owner_user) |> live(~p"/panel/zapytania")

    assert text(panel, "#inquiries-count") == "Wyniki: 1"
    assert text(panel, "#inquiries [data-role='subtitle']") =~ "Park Łódź · Zapotrzebowanie · "
    assert text(panel, "#inquiry-tenant") == "Logistyka Sp. z o.o."
    assert text(panel, "#inquiry-messages [data-role='body']") == "Plac manewrowy"

    assert attribute(panel, "#inquiry-property-link", "href") ==
             "/nieruchomosci/#{AwareRental.Properties.Property.slug(property)}"
  end

  test "sending the form with required fields missing shows an error at each and stores nothing",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    view
    |> form("#space-request-form",
      space_request: %{name: "", company: "", email: "", phone: "", area_min_m2: ""}
    )
    |> render_submit()

    assert field_errors(view) == %{
             "space_request_name-error" => "Uzupełnij to pole",
             "space_request_company-error" => "Uzupełnij to pole",
             "space_request_email-error" => "Uzupełnij to pole",
             "space_request_phone-error" => "Uzupełnij to pole",
             "space_request_area_min_m2-error" => "Uzupełnij to pole"
           }

    assert has_element?(view, "#space_request_name[aria-invalid='true']")
    assert Repo.all(SpaceRequest) == []
    assert_no_email_sent()
  end

  test "a work email or adviser email that is not an email address shows an error and stores nothing",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    view
    |> form("#space-request-form",
      space_request: tenant_form_values(%{email: "anna-firma.pl", advisor_email: "doradca@cbre"})
    )
    |> render_submit()

    assert field_errors(view) == %{
             "space_request_email-error" => "Podaj adres e-mail, np. jan@firma.pl",
             "space_request_advisor_email-error" => "Podaj adres e-mail, np. jan@firma.pl"
           }

    assert Repo.all(SpaceRequest) == []
    assert_no_email_sent()
  end

  test "a maximum area smaller than the minimum shows an error at the maximum and stores nothing",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    view
    |> form("#space-request-form",
      space_request: tenant_form_values(%{area_min_m2: "5000", area_max_m2: "3000"})
    )
    |> render_submit()

    assert field_errors(view) == %{
             "space_request_area_max_m2-error" => "Podaj wartość nie mniejszą niż powierzchnia od"
           }

    assert Repo.all(SpaceRequest) == []
    assert_no_email_sent()
  end

  test "sending without a Voivodeship stores the Space Request for the whole of Poland",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    view
    |> form("#space-request-form", space_request: tenant_form_values(%{voivodeship: ""}))
    |> render_submit()

    assert [%SpaceRequest{voivodeship: nil}] = Repo.all(SpaceRequest)
    assert has_element?(view, "#space-request-sent")
  end

  test "choosing to show only the parameters stores that Owners must not see the company name",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    view
    |> form("#space-request-form", space_request: tenant_form_values(%{show_company: "false"}))
    |> render_submit()

    assert [%SpaceRequest{show_company: false}] = Repo.all(SpaceRequest)
  end

  test "leaving the company choice as it is stores that Owners may see the company name",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    view
    |> form("#space-request-form", space_request: tenant_form_values())
    |> render_submit()

    assert [%SpaceRequest{show_company: true}] = Repo.all(SpaceRequest)
  end

  test "changing the form shows errors for the fields filled in wrongly", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    view
    |> form("#space-request-form", space_request: tenant_form_values(%{phone: "abc"}))
    |> render_change()

    assert field_errors(view) == %{
             "space_request_phone-error" => "Podaj numer telefonu, np. +48 600 100 200"
           }
  end

  test "Zgłoś kolejne shows an empty form again", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie?woj=mazowieckie&pow=from_5000")

    view
    |> form("#space-request-form", space_request: tenant_form_values(%{food_grade: "true"}))
    |> render_submit()

    view
    |> element("#another-space-request")
    |> render_click()

    refute has_element?(view, "#space-request-sent")
    assert selected_value(view, "#space_request_voivodeship") == ""
    assert attribute(view, "#space_request_area_min_m2", "value") == nil
    assert attribute(view, "#space_request_name", "value") == nil
    assert attribute(view, "#space_request_company", "value") == nil
    assert attribute(view, "#space_request_email", "value") == nil
    assert attribute(view, "#space_request_phone", "value") == nil
    assert attribute(view, "#space_request_advisor_email", "value") == nil
    assert text(view, "#space_request_other_requirements") == ""
    assert selected_value(view, "#space_request_move_in") == "now"
    assert checked_ids(view) == ["space_request_show_company_true"]
    assert field_errors(view) == %{}
  end

  test "Anuluj i wróć do mapy links to the Search screen with the filters the form came with",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie?woj=mazowieckie&chlodnia=true&evil=1")

    assert attribute(view, "#cancel-space-request", "href") == "/?chlodnia=true&woj=mazowieckie"
    assert attribute(view, "#back-to-map", "href") == "/?chlodnia=true&woj=mazowieckie"
  end

  test "clicking Anuluj i wróć do mapy opens the Search screen and stores nothing", %{conn: conn} do
    property_fixture(%{voivodeship: :mazowieckie})

    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    view
    |> form("#space-request-form", space_request: tenant_form_values())
    |> render_change()

    {:ok, search_view, _html} =
      view
      |> element("#cancel-space-request")
      |> render_click()
      |> follow_redirect(conn, "/")

    assert has_element?(search_view, "#properties")
    assert Repo.all(SpaceRequest) == []
    assert_no_email_sent()
  end

  test "a name with a line break and an extra header shows an error, stores nothing and sends no email",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    view
    |> form("#space-request-form",
      space_request: tenant_form_values(%{name: "Anna\r\nBcc: x@y.z"})
    )
    |> render_submit()

    assert field_errors(view) == %{"space_request_name-error" => "Usuń niedozwolone znaki"}
    assert Repo.all(SpaceRequest) == []
    assert_no_email_sent()
  end

  test "hostile Space Request payloads do not crash the page and store nothing", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    render_change(view, "validate", %{})
    render_change(view, "validate", %{"space_request" => "name"})
    render_submit(view, "save", %{"space_request" => ["name"]})

    render_submit(view, "save", %{
      "space_request" => %{
        "name" => %{"first" => "Anna"},
        "area_min_m2" => %{"x" => "1"},
        "voivodeship" => %{"x" => "1"},
        "cold_storage" => %{"x" => "1"},
        "show_company" => ["true"],
        "other_requirements" => %{"x" => "1"},
        "min_clear_height_m" => "99999999999999999999",
        "lease_length" => nil
      }
    })

    render_submit(view, "save", %{})

    assert has_element?(view, "#space-request-form")
    assert Repo.all(SpaceRequest) == []
    assert_no_email_sent()
  end

  test "signed out, the page renders with the Owner sign-in link in the header", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/zapotrzebowanie")

    assert has_element?(view, "#owner-login-link[href='/logowanie']")
    refute has_element?(view, "#panel-link")
    refute has_element?(view, "#logout-link")
  end

  test "signed in, the page renders with Panel and Wyloguj in the header", %{conn: conn} do
    user = AwareRental.AccountsFixtures.user_fixture()

    {:ok, view, _html} = conn |> log_in_user(user) |> live(~p"/zapotrzebowanie")

    assert has_element?(view, "#panel-link[href='/panel']")
    assert has_element?(view, "#logout-link[href='/wyloguj'][data-method='delete']")
    refute has_element?(view, "#owner-login-link")
  end

  test "the Space Request page has its own title, description and canonical address", %{
    conn: conn
  } do
    tags =
      conn
      |> get(~p"/zapotrzebowanie?woj=mazowieckie")
      |> html_response(200)
      |> AwareRentalWeb.HeadTags.read()

    description =
      "Opisz, jakiej powierzchni magazynowej lub produkcyjnej szukasz. Przekażemy zapotrzebowanie właścicielom pasujących obiektów, a oni odezwą się bezpośrednio."

    assert tags == %{
             title: "Zgłoś zapotrzebowanie na magazyn · AwareRental",
             description: description,
             canonical: AwareRentalWeb.Endpoint.url() <> "/zapotrzebowanie",
             robots: nil,
             open_graph: %{
               "og:title" => "Zgłoś zapotrzebowanie na magazyn",
               "og:description" => description,
               "og:url" => AwareRentalWeb.Endpoint.url() <> "/zapotrzebowanie",
               "og:site_name" => "AwareRental",
               "og:type" => "website",
               "og:locale" => "pl_PL"
             },
             twitter_card: "summary"
           }
  end

  test "the Space Request page shows no map, so it opens no connection to the map tiles", %{
    conn: conn
  } do
    document = conn |> get(~p"/zapotrzebowanie") |> html_response(200) |> LazyHTML.from_document()

    assert document |> LazyHTML.query("link[rel='preconnect']") |> Enum.count() == 0
    assert document |> LazyHTML.query("[phx-hook]") |> Enum.count() == 0
  end

  defp tenant_form_values(overrides \\ %{}) do
    Map.merge(
      %{
        area_min_m2: "5000",
        move_in: "within_6_months",
        name: "Anna Nowak",
        company: "Logistyka Sp. z o.o.",
        email: "anna@firma.pl",
        phone: "+48 600 100 200",
        advisor_email: "doradca@cbre.pl"
      },
      overrides
    )
  end

  defp field_errors(view) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("#space-request-form [data-role='field-error']")
    |> Map.new(fn node -> {node |> LazyHTML.attribute("id") |> hd(), squished_text(node)} end)
  end

  defp checked_ids(view) do
    view
    |> element("#space-request-form")
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("input[checked]")
    |> LazyHTML.attribute("id")
  end

  defp selected_value(view, select_selector) do
    view
    |> element(select_selector)
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("option[selected]")
    |> LazyHTML.attribute("value")
    |> List.first()
  end

  defp option_labels(view, select_selector) do
    view
    |> element(select_selector)
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("option")
    |> Enum.map(&squished_text/1)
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
    |> squished_text()
  end

  defp texts(view, selector) do
    view
    |> render()
    |> LazyHTML.from_document()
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
