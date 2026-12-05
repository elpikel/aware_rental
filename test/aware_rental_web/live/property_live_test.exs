defmodule AwareRentalWeb.PropertyLiveTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures, only: [user_fixture: 1, unapproved_user_fixture: 1]
  import AwareRental.PropertiesFixtures
  import Phoenix.LiveViewTest
  import Swoosh.TestAssertions

  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Inquiries.Message
  alias AwareRental.Properties.Property
  alias AwareRental.Repo
  alias AwareRentalWeb.HeadTags

  @nbsp "\u00A0"

  test "an unknown Property id answers with a 404 page", %{conn: conn} do
    property = property_fixture()

    assert_error_sent 404, fn -> get(conn, ~p"/nieruchomosci/#{property.id + 1000}") end
  end

  test "a malformed Property id answers with a 404 page", %{conn: conn} do
    assert_error_sent 404, fn -> get(conn, ~p"/nieruchomosci/abc") end
  end

  test "a Property id beyond the bigint range answers with a 404 page", %{conn: conn} do
    assert_error_sent 404, fn -> get(conn, ~p"/nieruchomosci/99999999999999999999") end
  end

  test "a draft's page answers with a 404 page, also for its own Owner", %{conn: conn} do
    owner = owner_fixture()
    draft = draft_property_fixture(%{owner: owner})

    assert_error_sent 404, fn -> get(conn, ~p"/nieruchomosci/#{draft.id}") end

    assert_error_sent 404, fn ->
      build_conn()
      |> log_in_user(user_fixture(%{owner: owner}))
      |> get(~p"/nieruchomosci/#{draft.id}")
    end
  end

  test "Wróć do mapy opened from a search links to the Search screen with those filters and the Property",
       %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} =
      live(
        conn,
        ~p"/nieruchomosci/#{Property.slug(property)}?szukaj=ogrzewanie%3Dtrue%26woj%3Dmazowieckie"
      )

    assert back_link_href(view) ==
             "/?nieruchomosc=#{property.id}&ogrzewanie=true&woj=mazowieckie"
  end

  test "clicking Wróć do mapy opens the Search screen with the filters kept and the Property selected",
       %{conn: conn} do
    property_fixture(%{name: "Alfa Park", voivodeship: :mazowieckie})
    property = property_fixture(%{name: "Beta Park", voivodeship: :mazowieckie})
    property_fixture(%{name: "Gamma Park", voivodeship: :dolnoslaskie})

    {:ok, view, _html} =
      live(conn, ~p"/nieruchomosci/#{Property.slug(property)}?szukaj=woj%3Dmazowieckie")

    {:ok, search_view, _html} =
      view
      |> element("#back-to-map")
      |> render_click()
      |> follow_redirect(conn)

    assert search_view
           |> element("#filter_voivodeship option[selected]")
           |> render()
           |> LazyHTML.from_fragment()
           |> LazyHTML.attribute("value") == ["mazowieckie"]

    assert has_element?(search_view, "#select-properties-#{property.id}[aria-pressed='true']")

    assert has_element?(
             search_view,
             "#properties > [data-selected] [data-role='name']",
             "Beta Park"
           )
  end

  test "Wróć do mapy opened directly links to the Search screen with only the Property",
       %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert back_link_href(view) == "/?nieruchomosc=#{property.id}"
  end

  test "Wróć do mapy keeps only valid filter params from the search it came from",
       %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} =
      live(conn, ~p"/nieruchomosci/#{Property.slug(property)}?szukaj=woj%3Dnope%26evil%3D1")

    assert back_link_href(view) == "/?nieruchomosc=#{property.id}"
  end

  test "the header shows the name, status, Owner, town and Voivodeship, and the summary",
       %{conn: conn} do
    owner = owner_fixture(%{name: "Panattoni"})

    property =
      property_fixture(%{
        owner: owner,
        name: "Panattoni Park Pruszków VI",
        status: :available,
        town: "Pruszków",
        voivodeship: :mazowieckie,
        summary: "1,5 km od A2, węzeł Pruszków"
      })

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert text(view, "#property-hero h1") == "Panattoni Park Pruszków VI"
    assert text(view, "#property-hero [data-role='status']") == "Dostępne od zaraz"
    assert text(view, "#property-hero [data-role='owner']") == "Wystawia: Panattoni"
    assert text(view, "#property-hero [data-role='location']") == "Pruszków · mazowieckie"
    assert text(view, "#property-hero [data-role='summary']") == "1,5 km od A2, węzeł Pruszków"
    assert has_element?(view, "#property-hero a#contact-cta[href='#kontakt']")
    assert has_element?(view, "section#kontakt")
    assert page_title(view) =~ "Panattoni Park Pruszków VI"
  end

  test "a Property whose availability was confirmed shows the confirmation date",
       %{conn: conn} do
    property =
      property_fixture()
      |> Ecto.Changeset.change(availability_confirmed_on: ~D[2026-11-28])
      |> Repo.update!()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert text(view, "[data-role='availability-confirmed']") ==
             "Dostępność potwierdzona 28.11.2026"
  end

  test "opening a Property's page raises its view count by one", %{conn: conn} do
    property = property_fixture()
    other = property_fixture()

    {:ok, _view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert Repo.reload!(property).views_count == 1
    assert Repo.reload!(other).views_count == 0
  end

  test "the page rendered before the live connection counts no view", %{conn: conn} do
    property = property_fixture()

    conn = get(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert html_response(conn, 200) =~ property.name
    assert Repo.reload!(property).views_count == 0
  end

  test "a Property never confirmed shows no confirmation line", %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    refute has_element?(view, "[data-role='availability-confirmed']")
  end

  test "the key facts show each value above its caption: total and available area, base rent, smallest Unit, clear height and type",
       %{conn: conn} do
    property = property_fixture(full_property_attrs())

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert key_facts(view) == [
             %{value: "46#{@nbsp}751#{@nbsp}m²", caption: "Powierzchnia całkowita"},
             %{
               value: "2#{@nbsp}380#{@nbsp}m²",
               caption: "Magazyn od zaraz, plus 173#{@nbsp}m² biura"
             },
             %{value: "4,50#{@nbsp}€", caption: "Czynsz bazowy za m² miesięcznie"},
             %{value: "od 1#{@nbsp}000#{@nbsp}m²", caption: "Najmniejszy moduł"},
             %{value: "12,5#{@nbsp}m", caption: "Wysokość składowania, posadzka 5#{@nbsp}t/m²"},
             %{value: "Lekka produkcja", caption: "Typ obiektu"}
           ]
  end

  test "the available area of a Property available now is the marked key fact", %{conn: conn} do
    property = property_fixture(full_property_attrs())

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert ids(view, "#key-facts [data-available-now]") == ["key-fact-available-area"]
  end

  test "a Property not available now captions its available area plainly, with the offices, and marks no key fact",
       %{conn: conn} do
    property =
      property_fixture(%{
        status: :under_construction,
        total_area_m2: 30_000,
        available_area_m2: 12_000,
        office_area_m2: 400,
        clear_height_m: "11"
      })

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert %{
             value: "12#{@nbsp}000#{@nbsp}m²",
             caption: "Dostępna powierzchnia, plus 400#{@nbsp}m² biura"
           } =
             Enum.at(key_facts(view), 1)

    assert %{value: "11#{@nbsp}m", caption: "Wysokość składowania"} =
             Enum.find(key_facts(view), &(&1.value == "11#{@nbsp}m"))

    assert ids(view, "#key-facts [data-available-now]") == []
  end

  test "the first distance of a Property is its sixth key fact, captioned with the place as the Owner wrote it, and the type moves to Dane techniczne",
       %{conn: conn} do
    property =
      property_fixture(
        Map.put(full_property_attrs(), :distances, [
          %{place: "Autostrada A2, węzeł Pruszków", distance: "1,5 km"},
          %{place: "Centrum Warszawy", distance: "22 km"}
        ])
      )

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert List.last(key_facts(view)) == %{
             value: "1,5 km",
             caption: "Autostrada A2, węzeł Pruszków"
           }

    assert length(key_facts(view)) == 6
    assert has_element?(view, "#key-fact-distance")
    refute has_element?(view, "#key-fact-property-type")

    assert %{label: "Typ obiektu", value: "Lekka produkcja"} =
             List.first(section_rows(view, "technical"))
  end

  test "without distances Typ obiektu is the sixth key fact and also the first row of Dane techniczne",
       %{conn: conn} do
    property = property_fixture(full_property_attrs())

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert List.last(key_facts(view)) == %{value: "Lekka produkcja", caption: "Typ obiektu"}

    assert %{label: "Typ obiektu", value: "Lekka produkcja"} =
             List.first(section_rows(view, "technical"))
  end

  test "a Property without a type has no Typ obiektu row", %{conn: conn} do
    property = property_fixture(%{property_type: nil, clear_height_m: "10"})

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    refute Enum.any?(section_rows(view, "technical"), &(&1.label == "Typ obiektu"))
    refute has_element?(view, "#key-fact-property-type")
  end

  test "the headline is shown above the description", %{conn: conn} do
    property =
      property_fixture(
        Map.put(full_property_attrs(), :headline, "Blisko Warszawy, przy drodze do reszty kraju")
      )

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert text(view, "#description h2#description-headline") ==
             "Blisko Warszawy, przy drodze do reszty kraju"

    assert text(view, "#description [data-role='description']") == "Dwa budynki klasy A."
  end

  test "a Property without a headline shows no headline", %{conn: conn} do
    property = property_fixture(full_property_attrs())

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    refute has_element?(view, "#description-headline")
    assert text(view, "#description h2") == "Opis"
  end

  test "the buildings are listed under Powierzchnia after Najmniejszy moduł", %{conn: conn} do
    property =
      property_fixture(
        Map.merge(full_property_attrs(), %{
          status: :under_construction,
          completion_date: ~D[2027-06-30],
          buildings: [
            %{name: "Budynek A", area_m2: 33_700},
            %{name: "Budynek B", area_m2: 13_051}
          ]
        })
      )

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert section_rows(view, "areas") == [
             %{label: "Całkowita", value: "46#{@nbsp}751#{@nbsp}m²"},
             %{label: "Dostępna", value: "2#{@nbsp}380#{@nbsp}m²"},
             %{label: "Biuro w komplecie", value: "173#{@nbsp}m²"},
             %{label: "Najmniejszy moduł", value: "1#{@nbsp}000#{@nbsp}m²"},
             %{label: "Budynek A", value: "33#{@nbsp}700#{@nbsp}m²"},
             %{label: "Budynek B", value: "13#{@nbsp}051#{@nbsp}m²"},
             %{label: "Termin oddania", value: "30.06.2027"}
           ]
  end

  test "the total area is captioned with the number of buildings from two buildings up",
       %{conn: conn} do
    captions =
      for count <- 0..3 do
        buildings = Enum.map(1..count//1, &%{name: "Budynek #{&1}", area_m2: 1_000})
        property = property_fixture(%{total_area_m2: 12_000, buildings: buildings})

        {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

        view |> key_facts() |> List.first() |> Map.fetch!(:caption)
      end

    assert captions == [
             "Powierzchnia całkowita",
             "Powierzchnia całkowita",
             "Łącznie w 2 budynkach",
             "Łącznie w 3 budynkach"
           ]
  end

  test "office fit-out and intended use are rows of Warunki najmu", %{conn: conn} do
    property =
      property_fixture(
        Map.merge(full_property_attrs(), %{
          office_fit_out: "Aranżacja pod najemcę",
          intended_use: "Magazyn, lekka produkcja"
        })
      )

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert section_rows(view, "lease-terms") == [
             %{label: "Czynsz bazowy", value: "4,50#{@nbsp}€/m²/mies."},
             %{label: "Opłata eksploatacyjna", value: "6,20#{@nbsp}zł/m²/mies."},
             %{label: "Najkrótsza umowa", value: "3 lata"},
             %{label: "Biura", value: "Aranżacja pod najemcę"},
             %{label: "Przeznaczenie", value: "Magazyn, lekka produkcja"}
           ]
  end

  test "a Property without office fit-out or intended use leaves both rows out", %{conn: conn} do
    property = property_fixture(full_property_attrs())

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    labels = view |> section_rows("lease-terms") |> Enum.map(& &1.label)
    refute "Biura" in labels
    refute "Przeznaczenie" in labels
  end

  test "Gdzie to jest lists the distances after Adres, each place with its distance",
       %{conn: conn} do
    property =
      property_fixture(
        Map.put(full_property_attrs(), :distances, [
          %{place: "Autostrada A2, węzeł Pruszków", distance: "1,5 km"},
          %{place: "Centrum Warszawy", distance: "22 km"},
          %{place: "Lotnisko Chopina", distance: "19 km"},
          %{place: "Kolej", distance: "Stacja w pobliżu"}
        ])
      )

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert section_rows(view, "location") == [
             %{label: "Adres", value: "ul. Żytnia 67, Pruszków"},
             %{label: "Autostrada A2, węzeł Pruszków", value: "1,5 km"},
             %{label: "Centrum Warszawy", value: "22 km"},
             %{label: "Lotnisko Chopina", value: "19 km"},
             %{label: "Kolej", value: "Stacja w pobliżu"},
             %{label: "Miejscowość", value: "Pruszków"},
             %{label: "Województwo", value: "mazowieckie"}
           ]
  end

  test "a Property without rent, available area or technical data reads Na zapytanie and leaves empty rows out",
       %{conn: conn} do
    property =
      property_fixture(%{
        total_area_m2: 12_000,
        available_area_m2: nil,
        base_rent_eur_m2: nil
      })

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert key_facts(view) == [
             %{value: "12#{@nbsp}000#{@nbsp}m²", caption: "Powierzchnia całkowita"},
             %{value: "Na zapytanie", caption: "Magazyn od zaraz"},
             %{value: "Na zapytanie", caption: "Czynsz bazowy za m² miesięcznie"}
           ]

    assert section_rows(view, "areas") == [
             %{label: "Całkowita", value: "12#{@nbsp}000#{@nbsp}m²"}
           ]

    refute has_element?(view, "#technical")
    refute has_element?(view, "#lease-terms")
    refute has_element?(view, "#description")
  end

  test "a Property with all fields shows the description and every section with its values",
       %{conn: conn} do
    property = property_fixture(full_property_attrs())
    property_id = property.id

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert text(view, "#description h2") == "Opis"
    assert text(view, "#description [data-role='description']") == "Dwa budynki klasy A."

    assert text(view, "#location h2") == "Gdzie to jest"

    assert section_rows(view, "location") == [
             %{label: "Adres", value: "ul. Żytnia 67, Pruszków"},
             %{label: "Miejscowość", value: "Pruszków"},
             %{label: "Województwo", value: "mazowieckie"}
           ]

    assert section_rows(view, "areas") == [
             %{label: "Całkowita", value: "46#{@nbsp}751#{@nbsp}m²"},
             %{label: "Magazyn dostępny od zaraz", value: "2#{@nbsp}380#{@nbsp}m²"},
             %{label: "Biuro w komplecie", value: "173#{@nbsp}m²"},
             %{label: "Najmniejszy moduł", value: "1#{@nbsp}000#{@nbsp}m²"}
           ]

    assert section_rows(view, "technical") == [
             %{label: "Typ obiektu", value: "Lekka produkcja"},
             %{label: "Wysokość składowania", value: "12,5#{@nbsp}m"},
             %{label: "Siatka słupów", value: "12 × 22,5 m"},
             %{label: "Nośność posadzki", value: "5#{@nbsp}t/m²"},
             %{label: "Ochrona przeciwpożarowa", value: "Tryskacze ESFR, klapy dymowe"},
             %{label: "Załadunek", value: "Doki i bramy z poziomu zero"},
             %{label: "Oświetlenie", value: "LED, świetliki"},
             %{label: "Certyfikat", value: "BREEAM Excellent"},
             %{label: "Chłodnia", value: "Tak"},
             %{label: "Ogrzewanie", value: "Tak"},
             %{label: "Standard spożywczy", value: "Tak"}
           ]

    assert section_rows(view, "lease-terms") == [
             %{label: "Czynsz bazowy", value: "4,50#{@nbsp}€/m²/mies."},
             %{label: "Opłata eksploatacyjna", value: "6,20#{@nbsp}zł/m²/mies."},
             %{label: "Najkrótsza umowa", value: "3 lata"}
           ]

    assert text(view, "#lease-terms [data-role='note']") ==
             "Stawki podaje właściciel. To ceny wyjściowe do rozmowy, bez zachęt."

    assert has_element?(
             view,
             "#property-location-map[phx-hook='PropertyMap'][phx-update='ignore']"
           )

    refute has_element?(view, "#property-location-map[data-selectable]")

    assert_push_event(view, "points_changed", payload)

    point = %{
      id: property_id,
      name: "Panattoni Park Pruszków VI",
      status: :available,
      lat: 52.17,
      lng: 20.81
    }

    assert payload == %{
             url: nil,
             points: [point],
             bbox: [20.81, 52.17, 20.81, 52.17],
             selected: point
           }
  end

  test "a Property not available now names its available area Dostępna under Powierzchnia",
       %{conn: conn} do
    property =
      property_fixture(%{
        status: :planned,
        total_area_m2: 30_000,
        available_area_m2: 12_000,
        office_area_m2: 400
      })

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert section_rows(view, "areas") == [
             %{label: "Całkowita", value: "30#{@nbsp}000#{@nbsp}m²"},
             %{label: "Dostępna", value: "12#{@nbsp}000#{@nbsp}m²"},
             %{label: "Biuro w komplecie", value: "400#{@nbsp}m²"}
           ]
  end

  test "a Property under construction with a completion date shows it under Powierzchnia",
       %{conn: conn} do
    property =
      property_fixture(%{
        status: :under_construction,
        total_area_m2: 30_000,
        available_area_m2: nil,
        completion_date: ~D[2027-06-30]
      })

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert section_rows(view, "areas") == [
             %{label: "Całkowita", value: "30#{@nbsp}000#{@nbsp}m²"},
             %{label: "Termin oddania", value: "30.06.2027"}
           ]
  end

  test "the Inquiry form is pre-filled with the available area and Od zaraz", %{conn: conn} do
    property = property_fixture(%{available_area_m2: 2_380})

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert attribute(view, "#inquiry-form input#inquiry_area_needed_m2", "value") == "2380"
    assert attribute(view, "#inquiry_move_in option[selected]", "value") == "now"
    assert text(view, "#inquiry_move_in option[selected]") == "Od zaraz"
    assert text(view, "label[for='inquiry_area_needed_m2']") == "Potrzebna powierzchnia (m²)"
    assert text(view, "label[for='inquiry_move_in']") == "Termin wprowadzenia"
  end

  test "the Inquiry form leaves the area empty for a Property without available area",
       %{conn: conn} do
    property = property_fixture(%{available_area_m2: nil})

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert attribute(view, "#inquiry-form input#inquiry_area_needed_m2", "value") == nil
  end

  test "the move-in date of the Inquiry form follows the search the Tenant came from",
       %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} =
      live(conn, ~p"/nieruchomosci/#{Property.slug(property)}?szukaj=termin%3Dwithin_6_months")

    assert text(view, "#inquiry_move_in option[selected]") == "W ciągu 6 miesięcy"
  end

  test "the contact section introduces the Owner's leasing team", %{conn: conn} do
    owner = owner_fixture(%{name: "Panattoni"})
    property = property_fixture(%{owner: owner})

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert text(view, "#kontakt h2") == "Odpowiedź z pierwszej ręki"

    assert text(view, "#kontakt [data-role='contact-intro']") ==
             "Wiadomość trafia prosto do działu najmu Panattoni, czyli do osób, które znają aktualną dostępność i warunki. Pracujesz z doradcą? Dodaj go do rozmowy."
  end

  test "sending a correctly filled form stores an Inquiry, confirms it and emails the Tenant",
       %{conn: conn} do
    owner = owner_fixture(%{name: "Panattoni"})

    property =
      property_fixture(%{owner: owner, name: "Panattoni Park Pruszków VI", town: "Pruszków"})

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    view
    |> form("#inquiry-form", inquiry: tenant_form_values())
    |> put_submitter("#send-inquiry")
    |> render_submit()

    assert [
             %Inquiry{
               property_id: property_id,
               kind: :message,
               status: :new,
               name: "Anna Nowak",
               company: "Logistyka Sp. z o.o.",
               email: "anna@firma.pl",
               area_needed_m2: 2380,
               move_in: :within_6_months,
               advisor_email: "doradca@cbre.pl"
             }
           ] = Repo.all(Inquiry)

    assert property_id == property.id
    refute has_element?(view, "#inquiry-form")
    assert text(view, "#inquiry-sent[role='status'] h3") == "Zapytanie wysłane"

    assert text(view, "#inquiry-sent [data-role='sent-message']") ==
             "Trafiło do działu najmu Panattoni. Odpowiedź przyjdzie na podany e-mail."

    assert attribute(view, "#sent-back-to-map", "href") == "/?nieruchomosc=#{property.id}"
    assert text(view, "#sent-back-to-map") == "Wróć do mapy"
    assert text(view, "#send-another") == "Wyślij kolejne zapytanie"

    assert_no_email_sent()
    Oban.drain_queue(queue: :mailers)

    assert_email_sent(
      to: [{"", "anna@firma.pl"}],
      cc: [{"", "doradca@cbre.pl"}],
      subject: "Twoje zapytanie o Panattoni Park Pruszków VI"
    )
  end

  test "the contact form asks for name, company, work email, area, move-in, adviser email and message in that order",
       %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert ids(
             view,
             "#inquiry-form input:not([type='hidden']), #inquiry-form select, #inquiry-form textarea"
           ) ==
             [
               "inquiry_name",
               "inquiry_company",
               "inquiry_email",
               "inquiry_area_needed_m2",
               "inquiry_move_in",
               "inquiry_advisor_email",
               "inquiry_message"
             ]

    assert ids(view, "#inquiry-form button[type='submit']") == ["send-inquiry", "request-visit"]
  end

  test "the form has an optional message field limited to the stored length", %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert text(view, "#inquiry-form label[for='inquiry_message']") == "Wiadomość (opcjonalnie)"
    assert attribute(view, "#inquiry-form textarea#inquiry_message", "maxlength") == "5000"
  end

  test "a message sent with the form is the Inquiry's first message, is in the confirmation and opens the panel detail",
       %{conn: conn} do
    owner = owner_fixture(%{name: "Panattoni"})
    owner_user = user_fixture(%{owner: owner})
    property = property_fixture(%{owner: owner, name: "Park Pruszków", town: "Pruszków"})

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    view
    |> form("#inquiry-form",
      inquiry: tenant_form_values(%{message: "Czy jest rampa?\nPilne."})
    )
    |> put_submitter("#send-inquiry")
    |> render_submit()

    assert [%Inquiry{id: inquiry_id}] = Repo.all(Inquiry)

    assert [%Message{author: :tenant, body: "Czy jest rampa?\nPilne."}] =
             Repo.all(Message)

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(
      to: [{"", "anna@firma.pl"}],
      text_body: ~r/Treść wiadomości:\nCzy jest rampa\?\nPilne\./
    )

    {:ok, panel, _html} =
      build_conn() |> log_in_user(owner_user) |> live(~p"/panel/zapytania?z=#{inquiry_id}")

    assert panel
           |> element("#inquiry-messages li:first-child [data-role='body']")
           |> render()
           |> LazyHTML.from_fragment()
           |> LazyHTML.text()
           |> String.trim() == "Czy jest rampa?\nPilne."
  end

  test "sending the form emails each approved user of the Owner with a link to the panel", %{
    conn: conn
  } do
    owner = owner_fixture()
    owner_user = user_fixture(%{owner: owner})
    unapproved_user_fixture(%{owner: owner})
    property = property_fixture(%{owner: owner, name: "Park Pruszków"})

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    view
    |> form("#inquiry-form", inquiry: tenant_form_values())
    |> put_submitter("#send-inquiry")
    |> render_submit()

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(to: [{"", "anna@firma.pl"}])

    assert_email_sent(
      to: [{"", owner_user.email}],
      subject: "Nowe zapytanie: Park Pruszków",
      text_body:
        ~r/Odpowiedz w panelu: #{Regex.escape(AwareRentalWeb.Endpoint.url())}\/panel\/zapytania\n/
    )

    refute_email_sent()
  end

  test "an Owner without approved users still gets the Inquiry and the Tenant the confirmation",
       %{conn: conn} do
    owner = owner_fixture()
    unapproved_user_fixture(%{owner: owner})
    property = property_fixture(%{owner: owner})

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    view
    |> form("#inquiry-form", inquiry: tenant_form_values())
    |> put_submitter("#send-inquiry")
    |> render_submit()

    assert [%Inquiry{}] = Repo.all(Inquiry)
    assert has_element?(view, "#inquiry-sent")
    Oban.drain_queue(queue: :mailers)

    assert_email_sent(to: [{"", "anna@firma.pl"}])
    refute_email_sent()
  end

  test "asking for a visit stores a visit request and confirms it", %{conn: conn} do
    owner = owner_fixture(%{name: "Panattoni"})
    property = property_fixture(%{owner: owner, name: "Panattoni Park Pruszków VI"})

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    view
    |> form("#inquiry-form", inquiry: tenant_form_values())
    |> put_submitter("#request-visit")
    |> render_submit()

    assert [%Inquiry{kind: :visit_request, status: :new}] = Repo.all(Inquiry)
    assert text(view, "#inquiry-sent h3") == "Prośba o wizytę wysłana"

    assert text(view, "#inquiry-sent [data-role='sent-message']") ==
             "Dział najmu Panattoni zaproponuje termin wizyty na podany e-mail."

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(subject: "Twoja prośba o wizytę: Panattoni Park Pruszków VI")
  end

  test "sending the form with required fields missing shows an error at each and stores nothing",
       %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    view
    |> form("#inquiry-form", inquiry: %{name: "", company: "", email: "", area_needed_m2: ""})
    |> put_submitter("#send-inquiry")
    |> render_submit(%{"inquiry" => %{"move_in" => ""}})

    assert field_errors(view) == %{
             "inquiry_name-error" => "Uzupełnij to pole",
             "inquiry_company-error" => "Uzupełnij to pole",
             "inquiry_email-error" => "Uzupełnij to pole",
             "inquiry_area_needed_m2-error" => "Uzupełnij to pole",
             "inquiry_move_in-error" => "Uzupełnij to pole"
           }

    assert has_element?(view, "#inquiry_name[aria-invalid='true']")
    assert Repo.all(Inquiry) == []
    assert_no_email_sent()
  end

  test "an email or adviser email that is not an email address shows an error and stores nothing",
       %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    view
    |> form("#inquiry-form",
      inquiry: tenant_form_values(%{email: "anna-firma.pl", advisor_email: "doradca @cbre.pl"})
    )
    |> put_submitter("#send-inquiry")
    |> render_submit()

    assert field_errors(view) == %{
             "inquiry_email-error" => "Podaj adres e-mail, np. jan@firma.pl",
             "inquiry_advisor_email-error" => "Podaj adres e-mail, np. jan@firma.pl"
           }

    assert Repo.all(Inquiry) == []
    assert_no_email_sent()
  end

  test "a name with a line break and an extra header shows an error, stores nothing and sends no email",
       %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    view
    |> form("#inquiry-form", inquiry: tenant_form_values(%{name: "Anna\r\nBcc: x@y.z"}))
    |> put_submitter("#send-inquiry")
    |> render_submit()

    assert field_errors(view) == %{"inquiry_name-error" => "Usuń niedozwolone znaki"}
    assert Repo.all(Inquiry) == []
    assert_no_email_sent()
  end

  test "the name, company and email inputs are limited to 160 characters", %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    for input <- ~w(inquiry_name inquiry_company inquiry_email inquiry_advisor_email) do
      assert attribute(view, "##{input}", "maxlength") == "160"
    end
  end

  test "an area of 0 shows an error and stores nothing", %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    view
    |> form("#inquiry-form", inquiry: tenant_form_values(%{area_needed_m2: "0"}))
    |> put_submitter("#send-inquiry")
    |> render_submit()

    assert field_errors(view) == %{
             "inquiry_area_needed_m2-error" => "Podaj powierzchnię większą od zera"
           }

    assert Repo.all(Inquiry) == []
    assert_no_email_sent()
  end

  test "changing the form shows errors for the fields filled in wrongly", %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    view
    |> form("#inquiry-form", inquiry: tenant_form_values(%{email: "anna"}))
    |> render_change()

    assert field_errors(view) == %{
             "inquiry_email-error" => "Podaj adres e-mail, np. jan@firma.pl"
           }
  end

  test "an untouched form shows no errors", %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert field_errors(view) == %{}
  end

  test "Wyślij kolejne zapytanie shows the empty pre-filled form again", %{conn: conn} do
    property = property_fixture(%{available_area_m2: 2_380})

    {:ok, view, _html} =
      live(conn, ~p"/nieruchomosci/#{Property.slug(property)}?szukaj=termin%3Dwithin_12_months")

    view
    |> form("#inquiry-form", inquiry: tenant_form_values(%{area_needed_m2: "900"}))
    |> put_submitter("#send-inquiry")
    |> render_submit()

    view
    |> element("#send-another")
    |> render_click()

    refute has_element?(view, "#inquiry-sent")
    assert attribute(view, "#inquiry_name", "value") == nil
    assert attribute(view, "#inquiry_company", "value") == nil
    assert attribute(view, "#inquiry_email", "value") == nil
    assert attribute(view, "#inquiry_advisor_email", "value") == nil
    assert attribute(view, "#inquiry_area_needed_m2", "value") == "2380"
    assert text(view, "#inquiry_move_in option[selected]") == "W ciągu 12 miesięcy"
    assert field_errors(view) == %{}
  end

  test "hostile Inquiry payloads do not crash the page and store nothing", %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    render_change(view, "validate", %{})
    render_change(view, "validate", %{"inquiry" => "name"})
    render_submit(view, "send", %{"inquiry" => ["name"]})
    render_submit(view, "send", %{"inquiry" => %{"name" => %{"first" => "Anna"}, "kind" => "x"}})
    render_submit(view, "send", %{})

    assert has_element?(view, "#inquiry-form")
    assert Repo.all(Inquiry) == []
    assert_no_email_sent()
  end

  test "the header marks Szukaj powierzchni as the current page", %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert has_element?(view, "#nav-search[aria-current='page']")
    refute has_element?(view, "#nav-space-request[aria-current='page']")
  end

  test "the page has no market section and no link to a market page or calculator",
       %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    refute has_element?(view, "#market")
    refute has_element?(view, "#calculator-link")
    refute has_element?(view, "#market-link")
  end

  test "signed out, the page renders with the Owner sign-in link in the header", %{conn: conn} do
    property = property_fixture()
    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert has_element?(view, "#owner-login-link[href='/logowanie']")
    refute has_element?(view, "#panel-link")
    refute has_element?(view, "#logout-link")
  end

  test "signed in, the page renders with Panel and Wyloguj in the header", %{conn: conn} do
    property = property_fixture()
    user = AwareRental.AccountsFixtures.user_fixture()

    {:ok, view, _html} =
      conn |> log_in_user(user) |> live(~p"/nieruchomosci/#{Property.slug(property)}")

    assert has_element?(view, "#panel-link[href='/panel']")
    assert has_element?(view, "#logout-link[href='/wyloguj'][data-method='delete']")
    refute has_element?(view, "#owner-login-link")
  end

  @tag :tmp_dir
  test "a Property with photos shows the first photo in the hero, the other photos in the gallery and the map under Gdzie to jest",
       %{conn: conn, tmp_dir: tmp_dir} do
    property = property_with_photos(tmp_dir, 3)
    [first, second, third] = property.photos

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert attribute(view, "#hero-photo img", "src") == "/uploads/#{first.storage_key}"
    assert attribute(view, "#hero-photo img", "alt") == "Park Foto: zdjęcie 1"
    assert attribute(view, "#photos-cta", "href") == "#zdjecia"
    assert text(view, "#photos-cta") == "Zobacz zdjęcia"

    assert gallery(view) ==
             Enum.map([{second, 2}, {third, 3}], fn {photo, number} ->
               %{
                 src: "/uploads/#{photo.storage_key}",
                 alt: "Park Foto: zdjęcie #{number}",
                 loading: "lazy",
                 width: "800",
                 height: "600"
               }
             end)

    assert attribute(view, "#hero-photo-image", "fetchpriority") == "high"
    assert attribute(view, "#hero-photo-image", "loading") == nil
    assert attribute(view, "#hero-photo-image", "width") == "1200"
    assert attribute(view, "#hero-photo-image", "height") == "900"

    assert has_element?(
             view,
             "#location #property-location-map[phx-hook='PropertyMap'][phx-update='ignore']"
           )

    assert attribute(view, "#location #property-location-map", "data-initial-view") == "country"
    refute has_element?(view, "#property-hero #property-location-map")
  end

  @tag :tmp_dir
  test "a Property with four photos shows the first in the hero and the other three in the gallery",
       %{conn: conn, tmp_dir: tmp_dir} do
    property = property_with_photos(tmp_dir, 4)
    [first | others] = property.photos

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert attribute(view, "#hero-photo img", "src") == "/uploads/#{first.storage_key}"

    assert Enum.map(gallery(view), & &1.src) ==
             Enum.map(others, &"/uploads/#{&1.storage_key}")

    assert ids(view, "#gallery button") == [
             "gallery-photo-1",
             "gallery-photo-2",
             "gallery-photo-3"
           ]

    assert attribute(view, "#photos-cta", "href") == "#zdjecia"

    view |> element("#gallery-photo-3") |> render_click()
    assert text(view, "#photo-viewer-counter") == "4 / 4"
  end

  @tag :tmp_dir
  test "a Property with two photos shows the second alone in the gallery", %{
    conn: conn,
    tmp_dir: tmp_dir
  } do
    property = property_with_photos(tmp_dir, 2)
    [_first, second] = property.photos

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert Enum.map(gallery(view), & &1.src) == ["/uploads/#{second.storage_key}"]
    assert attribute(view, "#photos-cta", "href") == "#zdjecia"
  end

  @tag :tmp_dir
  test "a Property with a single photo has no gallery and Zobacz zdjęcia opens the photo full size",
       %{conn: conn, tmp_dir: tmp_dir} do
    property = property_with_photos(tmp_dir, 1)
    [photo] = property.photos

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert attribute(view, "#hero-photo img", "src") == "/uploads/#{photo.storage_key}"
    refute has_element?(view, "#zdjecia")
    refute has_element?(view, "#gallery")
    assert text(view, "#photos-cta") == "Zobacz zdjęcia"
    assert attribute(view, "#photos-cta", "href") == nil

    view |> element("#photos-cta") |> render_click()

    assert text(view, "#photo-viewer-counter") == "1 / 1"
    assert attribute(view, "#photo-viewer-image", "src") == "/uploads/#{photo.storage_key}"
  end

  test "a Property without photos keeps the map in the hero, with no gallery and no Zobacz zdjęcia",
       %{conn: conn} do
    property = property_fixture()

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    assert has_element?(view, "#property-hero #property-location-map")
    assert attribute(view, "#property-hero #property-location-map", "data-initial-view") == nil
    refute has_element?(view, "#location #property-location-map")
    refute has_element?(view, "#zdjecia")
    refute has_element?(view, "#photos-cta")
    refute has_element?(view, "#hero-photo")
  end

  @tag :tmp_dir
  test "clicking a photo opens it full size, with next and previous wrapping around, and Zamknij closes it",
       %{conn: conn, tmp_dir: tmp_dir} do
    property = property_with_photos(tmp_dir, 3)
    [first, second, third] = property.photos

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    refute has_element?(view, "#photo-viewer")

    view |> element("#gallery-photo-1") |> render_click()

    assert has_element?(
             view,
             "#photo-viewer[role='dialog'][aria-modal='true'][aria-label='Zdjęcia']"
           )

    assert has_element?(view, "#photo-viewer-close[phx-mounted]")
    assert text(view, "#photo-viewer-counter") == "2 / 3"
    assert attribute(view, "#photo-viewer-image", "src") == "/uploads/#{second.storage_key}"
    assert attribute(view, "#photo-viewer-image", "alt") == "Park Foto: zdjęcie 2"

    view |> element("#photo-viewer-next") |> render_click()
    assert text(view, "#photo-viewer-counter") == "3 / 3"
    assert attribute(view, "#photo-viewer-image", "src") == "/uploads/#{third.storage_key}"

    view |> element("#photo-viewer-next") |> render_click()
    assert text(view, "#photo-viewer-counter") == "1 / 3"
    assert attribute(view, "#photo-viewer-image", "src") == "/uploads/#{first.storage_key}"

    view |> element("#photo-viewer-previous") |> render_click()
    assert text(view, "#photo-viewer-counter") == "3 / 3"

    assert text(view, "#photo-viewer-previous") == "Poprzednie"
    assert text(view, "#photo-viewer-next") == "Następne"
    assert text(view, "#photo-viewer-close") == "Zamknij"

    view |> element("#photo-viewer-close") |> render_click()
    refute has_element?(view, "#photo-viewer")

    view |> element("#hero-photo") |> render_click()
    assert text(view, "#photo-viewer-counter") == "1 / 3"
  end

  @tag :tmp_dir
  test "the arrow keys move through the photos and Escape closes the viewer", %{
    conn: conn,
    tmp_dir: tmp_dir
  } do
    property = property_with_photos(tmp_dir, 2)

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    view |> element("#hero-photo") |> render_click()

    view |> element("#photo-viewer") |> render_keydown(%{"key" => "ArrowRight"})
    assert text(view, "#photo-viewer-counter") == "2 / 2"

    view |> element("#photo-viewer") |> render_keydown(%{"key" => "ArrowRight"})
    assert text(view, "#photo-viewer-counter") == "1 / 2"

    view |> element("#photo-viewer") |> render_keydown(%{"key" => "ArrowLeft"})
    assert text(view, "#photo-viewer-counter") == "2 / 2"

    view |> element("#photo-viewer") |> render_keydown(%{"key" => "a"})
    assert text(view, "#photo-viewer-counter") == "2 / 2"

    view |> element("#photo-viewer-focus") |> render_keydown(%{"key" => "Escape"})
    refute has_element?(view, "#photo-viewer")
  end

  @tag :tmp_dir
  test "the photo viewer keeps Tab inside and gives focus back to the photo that opened it", %{
    conn: conn,
    tmp_dir: tmp_dir
  } do
    property = property_with_photos(tmp_dir, 2)

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    for opener <- ["#hero-photo", "#gallery-photo-1"] do
      assert [["push_focus", %{}] | _push] = js_commands(view, opener, "phx-click")
    end

    view |> element("#gallery-photo-1") |> render_click()

    assert has_element?(view, "#photo-viewer #photo-viewer-focus[phx-hook='Phoenix.FocusWrap']")
    assert [_push, ["pop_focus", %{}]] = js_commands(view, "#photo-viewer-close", "phx-click")

    assert [_push, ["pop_focus", %{}]] =
             js_commands(view, "#photo-viewer-focus", "phx-window-keydown")

    assert attribute(view, "#photo-viewer-focus", "phx-key") == "Escape"
  end

  @tag :tmp_dir
  test "crafted photo events with an index out of range or malformed open nothing", %{
    conn: conn,
    tmp_dir: tmp_dir
  } do
    property = property_with_photos(tmp_dir, 2)

    {:ok, view, _html} = live(conn, ~p"/nieruchomosci/#{Property.slug(property)}")

    for index <- ["2", "-1", "abc", ["0"], nil] do
      render_click(view, "open_photo", %{"index" => index})
    end

    render_click(view, "open_photo", %{})
    render_click(view, "next_photo", %{})
    render_click(view, "previous_photo", %{})

    refute has_element?(view, "#photo-viewer")
  end

  @tag :tmp_dir
  test "a Property page has its own title, a description from its figures, its slugged canonical address and its main photo for social previews",
       %{conn: conn, tmp_dir: tmp_dir} do
    property = property_with_photos(tmp_dir, full_property_attrs(), 2)
    [main_photo, _second_photo] = property.photos
    canonical = base_url() <> "/nieruchomosci/#{property.id}-panattoni-park-pruszkow-vi"

    description =
      "Dostępne od zaraz. 46 751 m² w Pruszków, woj. mazowieckie. Dostępne: 2 380 m². Napisz bezpośrednio do właściciela."

    html =
      conn |> get(Property.slug(property) |> then(&"/nieruchomosci/#{&1}")) |> html_response(200)

    assert HeadTags.read(html) == %{
             title: "Panattoni Park Pruszków VI – Pruszków · AwareRental",
             description: description,
             canonical: canonical,
             robots: nil,
             open_graph: %{
               "og:title" => "Panattoni Park Pruszków VI – Pruszków",
               "og:description" => description,
               "og:url" => canonical,
               "og:site_name" => "AwareRental",
               "og:type" => "website",
               "og:locale" => "pl_PL",
               "og:image" => base_url() <> "/uploads/" <> main_photo.storage_key
             },
             twitter_card: "summary_large_image"
           }
  end

  test "a Property without available area or photos says availability is on request and has a summary social card",
       %{conn: conn} do
    property =
      property_fixture(%{
        name: "Hala Lublin",
        town: "Lublin",
        voivodeship: :lubelskie,
        status: :planned,
        total_area_m2: 8_000,
        available_area_m2: nil
      })

    tags =
      conn
      |> get("/nieruchomosci/#{Property.slug(property)}")
      |> html_response(200)
      |> HeadTags.read()

    assert tags.description ==
             "Planowane. 8 000 m² w Lublin, woj. lubelskie. Dostępność na zapytanie. Napisz bezpośrednio do właściciela."

    assert tags.twitter_card == "summary"
    refute Map.has_key?(tags.open_graph, "og:image")
  end

  test "a Property page carries its schema.org listing with the place, area, rent, photos and the Owner as the offering organisation",
       %{conn: conn} do
    owner = owner_fixture(%{name: "Panattoni"})
    property = property_fixture(Map.put(full_property_attrs(), :owner, owner))
    url = base_url() <> "/nieruchomosci/#{property.id}-panattoni-park-pruszkow-vi"

    html = conn |> get("/nieruchomosci/#{Property.slug(property)}") |> html_response(200)

    assert HeadTags.json_ld(html) == [
             %{
               "@context" => "https://schema.org",
               "@type" => "RealEstateListing",
               "name" => "Panattoni Park Pruszków VI",
               "description" => "Dwa budynki klasy A.",
               "url" => url,
               "datePosted" => property.published_at |> DateTime.to_date() |> Date.to_iso8601(),
               "about" => %{
                 "@type" => "Place",
                 "name" => "Panattoni Park Pruszków VI",
                 "address" => %{
                   "@type" => "PostalAddress",
                   "streetAddress" => "ul. Żytnia 67, Pruszków",
                   "addressLocality" => "Pruszków",
                   "addressRegion" => "mazowieckie",
                   "addressCountry" => "PL"
                 },
                 "geo" => %{
                   "@type" => "GeoCoordinates",
                   "latitude" => 52.17,
                   "longitude" => 20.81
                 },
                 "floorSize" => %{
                   "@type" => "QuantitativeValue",
                   "value" => 46_751,
                   "unitCode" => "MTK"
                 }
               },
               "offers" => %{
                 "@type" => "Offer",
                 "priceSpecification" => %{
                   "@type" => "UnitPriceSpecification",
                   "price" => "4.5",
                   "priceCurrency" => "EUR",
                   "unitCode" => "MTK",
                   "billingDuration" => "P1M"
                 }
               },
               "provider" => %{"@type" => "Organization", "name" => "Panattoni"}
             }
           ]
  end

  @tag :tmp_dir
  test "the schema.org listing names every photo and prefers the summary as description", %{
    conn: conn,
    tmp_dir: tmp_dir
  } do
    property =
      property_with_photos(tmp_dir, %{summary: "Krótko o parku.", description: "Długi opis."}, 2)

    [listing] =
      conn
      |> get("/nieruchomosci/#{Property.slug(property)}")
      |> html_response(200)
      |> HeadTags.json_ld()

    assert listing["description"] == "Krótko o parku."

    assert listing["image"] ==
             Enum.map(property.photos, &(base_url() <> "/uploads/" <> &1.storage_key))
  end

  test "a minimal Property's schema.org listing leaves out what it does not have", %{conn: conn} do
    owner = owner_fixture(%{name: "Mały Właściciel"})

    property =
      property_fixture(%{
        owner: owner,
        name: "Hala",
        town: "Opole",
        voivodeship: :opolskie,
        total_area_m2: 900,
        available_area_m2: nil,
        latitude: 50.67,
        longitude: 17.92
      })

    html = conn |> get("/nieruchomosci/#{Property.slug(property)}") |> html_response(200)

    assert HeadTags.json_ld(html) == [
             %{
               "@context" => "https://schema.org",
               "@type" => "RealEstateListing",
               "name" => "Hala",
               "url" => base_url() <> "/nieruchomosci/#{property.id}-hala",
               "datePosted" => property.published_at |> DateTime.to_date() |> Date.to_iso8601(),
               "about" => %{
                 "@type" => "Place",
                 "name" => "Hala",
                 "address" => %{
                   "@type" => "PostalAddress",
                   "addressLocality" => "Opole",
                   "addressRegion" => "opolskie",
                   "addressCountry" => "PL"
                 },
                 "geo" => %{
                   "@type" => "GeoCoordinates",
                   "latitude" => 50.67,
                   "longitude" => 17.92
                 },
                 "floorSize" => %{
                   "@type" => "QuantitativeValue",
                   "value" => 900,
                   "unitCode" => "MTK"
                 }
               },
               "provider" => %{"@type" => "Organization", "name" => "Mały Właściciel"}
             }
           ]
  end

  test "text typed by an Owner cannot break out of the page head's tags or the structured data",
       %{conn: conn} do
    name = "</script><script>alert(1)</script>"
    town = ~s[" onload="alert(2)]

    description =
      "Opis <!-- <script> \"cudzysłów\" i ' oraz " <>
        <<0x2028::utf8>> <> " i " <> <<0x2029::utf8>> <> " koniec"

    property = property_fixture(%{name: name, town: town, description: description})

    html = conn |> get("/nieruchomosci/#{Property.slug(property)}") |> html_response(200)

    assert [listing] = HeadTags.json_ld(html)
    assert listing["name"] == name
    assert listing["description"] == description
    assert listing["about"]["address"]["addressLocality"] == town

    tags = HeadTags.read(html)

    assert tags.open_graph["og:title"] == "#{name} – #{town}"
    assert tags.title == "#{name} – #{town} · AwareRental"
    refute html =~ "<script>alert(1)"
    refute html =~ ~s(" onload=")
  end

  test "a bare id or an outdated slug is redirected permanently to the current address, keeping the query string",
       %{conn: conn} do
    property = property_fixture(%{name: "Panattoni Park Pruszków VI"})
    canonical = "/nieruchomosci/#{property.id}-panattoni-park-pruszkow-vi"

    for path <- [
          "/nieruchomosci/#{property.id}",
          "/nieruchomosci/#{property.id}-stara-nazwa",
          "/nieruchomosci/#{property.id}-Panattoni-Park"
        ] do
      bare = get(conn, path)
      assert bare.status == 301
      assert get_resp_header(bare, "location") == [canonical]

      with_query = get(conn, path <> "?szukaj=woj%3Dmazowieckie")
      assert with_query.status == 301
      assert get_resp_header(with_query, "location") == [canonical <> "?szukaj=woj%3Dmazowieckie"]
    end
  end

  test "renaming a Property changes its address and the old one redirects to the new one", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, name: "Stara Hala"})
    scope = AwareRental.AccountsFixtures.scope_fixture(%{owner: owner})

    {:ok, _renamed} =
      AwareRental.Properties.update_property(scope, property.id, %{name: "Nowa Hala"})

    old = get(conn, "/nieruchomosci/#{property.id}-stara-hala")

    assert old.status == 301
    assert get_resp_header(old, "location") == ["/nieruchomosci/#{property.id}-nowa-hala"]
    assert conn |> get("/nieruchomosci/#{property.id}-nowa-hala") |> html_response(200)
  end

  test "opening a Property by a stale address within the app moves to its current address", %{
    conn: conn
  } do
    property = property_fixture(%{name: "Park Gdynia"})

    {:ok, view, _html} = live(conn, ~p"/")

    assert {:error, {:live_redirect, %{to: to}}} =
             live_redirect(view, to: "/nieruchomosci/#{property.id}?szukaj=woj%3Dpomorskie")

    assert to == "/nieruchomosci/#{property.id}-park-gdynia?szukaj=woj%3Dpomorskie"
  end

  defp js_commands(view, selector, name) do
    view
    |> attribute(selector, name)
    |> Jason.decode!()
  end

  defp tenant_form_values(overrides \\ %{}) do
    Map.merge(
      %{
        name: "Anna Nowak",
        company: "Logistyka Sp. z o.o.",
        email: "anna@firma.pl",
        area_needed_m2: "2380",
        move_in: "within_6_months",
        advisor_email: "doradca@cbre.pl"
      },
      overrides
    )
  end

  defp field_errors(view) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("#inquiry-form [data-role='field-error']")
    |> Map.new(fn node -> {node |> LazyHTML.attribute("id") |> hd(), squished_text(node)} end)
  end

  defp attribute(view, selector, name) do
    view
    |> element(selector)
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.attribute(name)
    |> List.first()
  end

  defp full_property_attrs do
    %{
      name: "Panattoni Park Pruszków VI",
      town: "Pruszków",
      voivodeship: :mazowieckie,
      status: :available,
      total_area_m2: 46_751,
      available_area_m2: 2_380,
      latitude: 52.17,
      longitude: 20.81,
      smallest_unit_m2: 1_000,
      clear_height_m: "12.5",
      property_type: :light_production,
      cold_storage: true,
      heating: true,
      base_rent_eur_m2: "4.5",
      address: "ul. Żytnia 67, Pruszków",
      description: "Dwa budynki klasy A.",
      office_area_m2: 173,
      column_grid: "12 × 22,5 m",
      floor_load_t_m2: "5",
      fire_protection: "Tryskacze ESFR, klapy dymowe",
      loading: "Doki i bramy z poziomu zero",
      lighting: "LED, świetliki",
      certificate: "BREEAM Excellent",
      food_grade: true,
      service_charge_pln_m2: "6.2",
      min_lease: :years_3
    }
  end

  defp back_link_href(view) do
    [href] =
      view
      |> element("#back-to-map")
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.attribute("href")

    href
  end

  defp text(view, selector) do
    view
    |> element(selector)
    |> render()
    |> LazyHTML.from_fragment()
    |> squished_text()
  end

  defp key_facts(view) do
    view
    |> element("#key-facts")
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[data-role='key-fact']")
    |> Enum.map(fn node ->
      %{
        value: node |> LazyHTML.query("[data-role='value']") |> squished_text(),
        caption: node |> LazyHTML.query("[data-role='caption']") |> squished_text()
      }
    end)
  end

  defp ids(view, selector) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query(selector)
    |> LazyHTML.attribute("id")
  end

  defp section_rows(view, section_id) do
    view
    |> element("##{section_id}")
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[data-role='row']")
    |> Enum.map(&label_and_value/1)
  end

  defp label_and_value(node) do
    %{
      label: node |> LazyHTML.query("[data-role='label']") |> squished_text(),
      value: node |> LazyHTML.query("[data-role='value']") |> squished_text()
    }
  end

  defp base_url, do: AwareRentalWeb.Endpoint.url()

  defp property_with_photos(tmp_dir, count),
    do: property_with_photos(tmp_dir, %{name: "Park Foto"}, count)

  defp property_with_photos(tmp_dir, attrs, count) do
    owner = owner_fixture()
    scope = AwareRental.AccountsFixtures.scope_fixture(%{owner: owner})
    property = attrs |> Map.put(:owner, owner) |> property_fixture()
    path = AwareRental.PhotoFixtures.jpeg_file_fixture(tmp_dir)

    for _photo <- 1..count do
      {:ok, _photo} = AwareRental.Properties.add_photo(scope, property.id, %{path: path})
    end

    AwareRental.Properties.get_property!(property.id)
  end

  defp gallery(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#gallery img")
    |> Enum.map(fn image ->
      %{
        src: image |> LazyHTML.attribute("src") |> List.first(),
        alt: image |> LazyHTML.attribute("alt") |> List.first(),
        loading: image |> LazyHTML.attribute("loading") |> List.first(),
        width: image |> LazyHTML.attribute("width") |> List.first(),
        height: image |> LazyHTML.attribute("height") |> List.first()
      }
    end)
  end

  defp squished_text(html) do
    html
    |> LazyHTML.text()
    |> String.split()
    |> Enum.join(" ")
  end
end
