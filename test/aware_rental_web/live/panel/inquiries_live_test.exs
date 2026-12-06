defmodule AwareRentalWeb.Panel.InquiriesLiveTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import AwareRental.InquiriesFixtures
  import AwareRental.PropertiesFixtures
  import Ecto.Query
  import Phoenix.LiveViewTest

  alias AwareRental.Inquiries
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Inquiries.Message
  alias AwareRental.Repo

  @path "/panel/zapytania"
  @nbsp "\u00A0"

  test "the page shows the Owner, the heading, the intro and the export link, and Zapytania is the second, current panel menu entry",
       %{conn: conn} do
    owner = owner_fixture(%{name: "Panattoni"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(view, "#owner-name") == "Panattoni"
    assert text(view, "h1") == "Zapytania"

    assert text(view, "#inquiries-intro") ==
             "Zapytania ze stron nieruchomości, prośby o wizytę i pasujące zapotrzebowania najemców."

    assert text(view, "#export-inquiries") == "Eksport"
    assert attribute(view, "#export-inquiries", "href") == "/panel/zapytania.csv"
    assert page_title(view) == "Zapytania · AwareRental"

    assert ids(view, "#panel-menu-links a") == [
             "panel-nav-overview",
             "panel-nav-inquiries",
             "panel-nav-demand",
             "panel-nav-offers",
             "panel-nav-data-sources",
             "panel-nav-add-property"
           ]

    assert text(view, "#panel-nav-inquiries") == "Zapytania"
    assert attribute(view, "#panel-nav-inquiries", "href") == @path
    assert has_element?(view, "#panel-nav-inquiries[aria-current='page']")
  end

  test "the list holds only Inquiries on the Owner's Properties, newest first", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    older = inquiry_at(property, %{}, ~U[2026-12-01 10:00:00Z])
    newer = inquiry_at(property, %{}, ~U[2026-12-03 10:00:00Z])
    foreign = inquiry_at(property_fixture(), %{}, ~U[2026-12-04 10:00:00Z])

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert ids(view, "#inquiries > li[id^='inquiries-']") == [
             "inquiries-#{newer.id}",
             "inquiries-#{older.id}"
           ]

    refute has_element?(view, "#inquiries-#{foreign.id}")
    assert text(view, "#inquiries-count") == "Wyniki: 2"
  end

  test "a row shows what is needed, the Property, the source, the date and the status", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, name: "Park Łódź", town: "Łódź"})

    message =
      inquiry_at(
        property,
        %{"area_needed_m2" => "2380", "move_in" => "now"},
        ~U[2026-12-03 10:00:00Z]
      )

    visit =
      inquiry_at(
        property,
        %{"kind" => "visit_request", "area_needed_m2" => "500", "move_in" => "within_6_months"},
        ~U[2026-12-02 10:00:00Z]
      )

    set_status(visit, :taken_up)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert row(view, message) == %{
             title: "2#{@nbsp}380#{@nbsp}m², od zaraz",
             subtitle: "Park Łódź · Formularz · 03.12.2026",
             status: "Nowe"
           }

    assert row(view, visit) == %{
             title: "500#{@nbsp}m², Łódź, w ciągu 6 miesięcy",
             subtitle: "Park Łódź · Prośba o wizytę · 02.12.2026",
             status: "Podjęte"
           }

    assert attribute(view, "#inquiries-#{message.id} [data-role='status']", "data-status") ==
             "new"

    assert attribute(view, "#inquiries-#{visit.id} [data-role='status']", "data-status") ==
             "taken_up"
  end

  test "the status pills tell qualified and visit apart from closed", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    qualified = property |> inquiry_fixture(:qualified)
    visit = property |> inquiry_fixture(:visit)
    closed = property |> inquiry_fixture(:closed)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(view, "#inquiries-#{qualified.id} [data-role='status']") == "Zakwalifikowane"

    assert attribute(view, "#inquiries-#{qualified.id} [data-role='status']", "data-status") ==
             "qualified"

    assert text(view, "#inquiries-#{visit.id} [data-role='status']") == "Wizyta"

    assert attribute(view, "#inquiries-#{visit.id} [data-role='status']", "data-status") ==
             "visit"

    assert text(view, "#inquiries-#{closed.id} [data-role='status']") == "Zamknięte"

    assert attribute(view, "#inquiries-#{closed.id} [data-role='status']", "data-status") ==
             "closed"
  end

  test "without Inquiries the list says so, the count is zero and there is no detail", %{
    conn: conn
  } do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    assert text(view, "#no-inquiries") == "Brak zapytań dla tych filtrów."
    assert text(view, "#inquiries-count") == "Wyniki: 0"
    refute has_element?(view, "#inquiry-detail")
  end

  test "the filters offer the statuses, the Owner's published Properties and the sources", %{
    conn: conn
  } do
    owner = owner_fixture()
    property_fixture(%{owner: owner, name: "B Park"})
    property_fixture(%{owner: owner, name: "A Park"})
    draft_property_fixture(%{owner: owner, name: "Szkic"})
    property_fixture(%{name: "Obcy Park"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert texts(view, "#filters_status option") ==
             ["Wszystkie statusy", "Nowe", "Podjęte", "Zakwalifikowane", "Wizyta", "Zamknięte"]

    assert texts(view, "#filters_nieruchomosc option") ==
             ["Wszystkie nieruchomości", "A Park", "B Park"]

    assert texts(view, "#filters_zrodlo option") == [
             "Wszystkie źródła",
             "Formularz na stronie nieruchomości",
             "Prośba o wizytę",
             "Zapotrzebowanie"
           ]
  end

  test "each filter narrows the list, the count follows and the filters are kept in the address",
       %{conn: conn} do
    owner = owner_fixture()
    first = property_fixture(%{owner: owner})
    second = property_fixture(%{owner: owner})
    new_on_first = inquiry_fixture(first, :new)
    visit_on_first = inquiry_fixture(first, :visit)
    visit_request = inquiry_at(second, %{"kind" => "visit_request"}, ~U[2026-12-01 10:00:00Z])

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    change_filters(view, %{"status" => "new"})
    assert_patch(view, "/panel/zapytania?status=new")
    assert row_ids(view) == Enum.sort([new_on_first.id, visit_request.id])
    assert text(view, "#inquiries-count") == "Wyniki: 2"

    change_filters(view, %{"status" => "", "nieruchomosc" => Integer.to_string(first.id)})
    assert_patch(view, "/panel/zapytania?nieruchomosc=#{first.id}")
    assert row_ids(view) == Enum.sort([new_on_first.id, visit_on_first.id])

    change_filters(view, %{"nieruchomosc" => "", "zrodlo" => "visit_request"})
    assert_patch(view, "/panel/zapytania?zrodlo=visit_request")
    assert row_ids(view) == [visit_request.id]
    assert text(view, "#inquiries-count") == "Wyniki: 1"

    change_filters(view, %{
      "status" => "new",
      "nieruchomosc" => Integer.to_string(first.id),
      "zrodlo" => "message"
    })

    assert_patch(view, "/panel/zapytania?nieruchomosc=#{first.id}&status=new&zrodlo=message")
    assert row_ids(view) == [new_on_first.id]

    assert attribute(view, "#export-inquiries", "href") ==
             "/panel/zapytania.csv?nieruchomosc=#{first.id}&status=new&zrodlo=message"
  end

  test "opening the address with filters restores them in the form and the list", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    qualified = inquiry_fixture(property, :qualified)
    inquiry_fixture(property, :new)

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live("#{@path}?status=qualified&nieruchomosc=#{property.id}&zrodlo=message")

    assert row_ids(view) == [qualified.id]
    assert attribute(view, "#filters_status option[selected]", "value") == "qualified"

    assert attribute(view, "#filters_nieruchomosc option[selected]", "value") ==
             Integer.to_string(property.id)

    assert attribute(view, "#filters_zrodlo option[selected]", "value") == "message"
  end

  test "unknown filter values and another Owner's Property are ignored", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    first = inquiry_fixture(property, :new)
    second = inquiry_fixture(property, :closed)
    foreign_property = property_fixture()

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(
        "#{@path}?status=deleted&nieruchomosc=#{foreign_property.id}&zrodlo=%3Cscript%3E&z=abc"
      )

    assert row_ids(view) == Enum.sort([first.id, second.id])
    assert text(view, "#inquiries-count") == "Wyniki: 2"
    assert attribute(view, "#filters_status option[selected]", "value") == ""
    assert attribute(view, "#export-inquiries", "href") == "/panel/zapytania.csv"
  end

  test "the first Inquiry is shown in detail with its facts and messages in order", %{conn: conn} do
    owner = owner_fixture()
    user = user_fixture(%{owner: owner})
    property = property_fixture(%{owner: owner, name: "Park Łódź"})
    inquiry_at(property, %{}, ~U[2026-12-01 10:00:00Z])

    inquiry =
      inquiry_at(
        property,
        %{
          "name" => "Anna Nowak",
          "company" => "Logistyka Sp. z o.o.",
          "email" => "anna@firma.pl",
          "area_needed_m2" => "2380",
          "move_in" => "within_6_months",
          "advisor_email" => "doradca@cbre.pl",
          "message" => "Czy jest rampa?\nPilne."
        },
        ~U[2026-12-03 10:00:00Z]
      )

    {:ok, _inquiry} =
      Inquiries.reply(AwareRental.Accounts.Scope.for_user(user), inquiry.id, %{
        "body" => "Tak, jest."
      })

    {:ok, view, _html} = conn |> log_in_user(user) |> live(@path)

    assert attribute(view, "#inquiry-link-#{inquiry.id}", "aria-current") == "true"
    assert text(view, "#inquiry-detail h2") == "2#{@nbsp}380#{@nbsp}m², w ciągu 6 miesięcy"
    assert text(view, "#inquiry-tenant") == "Logistyka Sp. z o.o."

    assert detail_rows(view) == [
             %{label: "Nieruchomość", value: "Park Łódź"},
             %{label: "Potrzebna powierzchnia", value: "2#{@nbsp}380#{@nbsp}m²"},
             %{label: "Termin wprowadzenia", value: "W ciągu 6 miesięcy"},
             %{label: "Źródło", value: "Formularz na stronie nieruchomości"},
             %{label: "Kontakt", value: "Anna Nowak, anna@firma.pl"},
             %{label: "Doradca w rozmowie", value: "Tak"}
           ]

    assert attribute(view, "#inquiry-property-link", "href") ==
             "/nieruchomosci/#{AwareRental.Properties.Property.slug(property)}"

    assert attribute(view, "#inquiry-email", "href") == "mailto:anna@firma.pl"
    assert attribute(view, "#inquiry_status option[selected]", "value") == "taken_up"

    today = Calendar.strftime(Date.utc_today(), "%d.%m.%Y")

    assert messages(view) == [
             %{meta: "Najemca · #{today}", body: "Czy jest rampa?\nPilne."},
             %{meta: "Ty · #{today}", body: "Tak, jest."}
           ]

    assert has_element?(
             view,
             "#inquiry-messages li.bg-ground [data-role='body'].whitespace-pre-line"
           )

    assert has_element?(view, "#inquiry-messages li.bg-brand-soft")
    assert text(view, "label[for='reply_body']") == "Odpowiedź"
    assert attribute(view, "#reply_body", "maxlength") == "5000"
    assert text(view, "#send-reply") == "Wyślij odpowiedź"
    assert text(view, "#propose-visit") == "Zaproponuj wizytę"
  end

  test "an Inquiry without an adviser says Nie and one without messages says so", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner}) |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert %{label: "Doradca w rozmowie", value: "Nie"} = List.last(detail_rows(view))
    assert text(view, "#no-messages") == "Brak wiadomości."
  end

  test "choosing a row shows it in detail and keeps it in the address", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    older = inquiry_at(property, %{"area_needed_m2" => "700"}, ~U[2026-12-01 10:00:00Z])
    inquiry_at(property, %{}, ~U[2026-12-03 10:00:00Z])

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live("#{@path}?status=new")

    view |> element("#inquiry-link-#{older.id}") |> render_click()

    assert_patch(view, "/panel/zapytania?status=new&z=#{older.id}")
    assert text(view, "#inquiry-detail h2") == "700#{@nbsp}m², w ciągu 6 miesięcy"
    assert attribute(view, "#inquiry-link-#{older.id}", "aria-current") == "true"
  end

  test "a chosen row moves focus to its detail heading, while the first Inquiry shown on arrival leaves focus alone",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    older = inquiry_at(property, %{}, ~U[2026-12-01 10:00:00Z])
    newer = inquiry_at(property, %{}, ~U[2026-12-03 10:00:00Z])

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert attribute(view, "#inquiry-detail", "aria-labelledby") ==
             "inquiry-detail-heading-#{newer.id}"

    assert attribute(view, "#inquiry-detail-heading-#{newer.id}", "tabindex") == "-1"
    assert attribute(view, "#inquiry-detail-heading-#{newer.id}", "phx-mounted") == nil

    view |> element("#inquiry-link-#{older.id}") |> render_click()

    assert attribute(view, "#inquiry-detail", "aria-labelledby") ==
             "inquiry-detail-heading-#{older.id}"

    assert attribute(view, "#inquiry-detail-heading-#{older.id}", "tabindex") == "-1"

    assert attribute(view, "#inquiry-detail-heading-#{older.id}", "phx-mounted") ==
             Phoenix.json_library().encode!([["focus", %{}]])
  end

  test "a reply is stored, emailed to the Tenant with the adviser copied, and a new Inquiry becomes taken up",
       %{conn: conn} do
    owner = owner_fixture(%{name: "Panattoni"})
    user = user_fixture(%{owner: owner, name: "Jan Kowalski", email: "jan@panattoni.pl"})
    property = property_fixture(%{owner: owner, name: "Park Łódź"})

    inquiry =
      inquiry_at(
        property,
        %{"email" => "anna@firma.pl", "advisor_email" => "doradca@cbre.pl"},
        ~U[2026-12-03 10:00:00Z]
      )

    {:ok, view, _html} = conn |> log_in_user(user) |> live(@path)
    drain_emails()

    view |> form("#reply-form", reply: %{body: "Dzień dobry,\nzapraszamy."}) |> render_submit()

    assert_patch(view, "/panel/zapytania?z=#{inquiry.id}")
    assert text(view, "#flash-info") =~ "Odpowiedź wysłana."
    assert text(view, "#inquiries-#{inquiry.id} [data-role='status']") == "Podjęte"
    assert attribute(view, "#inquiry_status option[selected]", "value") == "taken_up"
    assert List.last(messages(view)).body == "Dzień dobry,\nzapraszamy."
    assert attribute(view, "#reply_body", "value") == nil
    assert text(view, "#reply_body") == ""

    assert [%Message{author: :owner, body: "Dzień dobry,\nzapraszamy."} = message] =
             messages_of(inquiry)

    assert message.user_id == user.id
    assert Repo.get!(Inquiry, inquiry.id).status == :taken_up

    assert [email] = drain_emails()
    assert email.to == [{"", "anna@firma.pl"}]
    assert email.cc == [{"", "doradca@cbre.pl"}]
    assert email.reply_to == {"", "jan@panattoni.pl"}
    assert email.subject == "Odpowiedź w sprawie: Park Łódź"
    assert email.text_body == "Dzień dobry,\nzapraszamy.\n\nJan Kowalski, Panattoni\n"
  end

  test "a reply to a qualified Inquiry keeps it qualified", %{conn: conn} do
    owner = owner_fixture()
    inquiry = property_fixture(%{owner: owner}) |> inquiry_fixture(:qualified)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    view |> form("#reply-form", reply: %{body: "Dzień dobry"}) |> render_submit()

    assert Repo.get!(Inquiry, inquiry.id).status == :qualified
    assert text(view, "#inquiries-#{inquiry.id} [data-role='status']") == "Zakwalifikowane"
  end

  test "a blank reply shows Napisz wiadomość and sends nothing", %{conn: conn} do
    owner = owner_fixture()
    inquiry = property_fixture(%{owner: owner}) |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)
    drain_emails()

    view |> form("#reply-form", reply: %{body: "   "}) |> render_submit()

    assert text(view, "#reply-form [data-role='field-error']") == "Napisz wiadomość"
    assert messages_of(inquiry) == []
    assert Repo.get!(Inquiry, inquiry.id).status == :new
    assert drain_emails() == []
  end

  test "after a reply is sent the typed text is cleared from the reply box and no error shows",
       %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner}) |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    view |> form("#reply-form", reply: %{body: "Zapraszamy w piątek"}) |> render_change()
    assert reply_box_text(view) == "Zapraszamy w piątek"

    view |> form("#reply-form", reply: %{body: "Zapraszamy w piątek"}) |> render_submit()

    assert List.last(messages(view)).body == "Zapraszamy w piątek"
    assert reply_box_text(view) == ""
    refute has_element?(view, "#reply-form [data-role='field-error']")
    assert attribute(view, "#reply_body", "aria-invalid") == "false"
  end

  test "a failed blank reply shows the error in the reply box", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner}) |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    view |> form("#reply-form", reply: %{body: "  \n "}) |> render_change()
    view |> form("#reply-form", reply: %{body: "  \n "}) |> render_submit()

    assert text(view, "#reply-form [data-role='field-error']") == "Napisz wiadomość"
    assert attribute(view, "#reply_body", "aria-invalid") == "true"
  end

  test "a refused reply keeps the typed text in the reply box next to the error", %{conn: conn} do
    owner = owner_fixture()
    inquiry = property_fixture(%{owner: owner}) |> inquiry_fixture()
    too_long = String.duplicate("a", Message.max_body_length() + 1)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    view |> form("#reply-form", reply: %{body: too_long}) |> render_change()
    view |> form("#reply-form", reply: %{body: too_long}) |> render_submit()

    assert reply_box_text(view) == too_long
    assert has_element?(view, "#reply-form [data-role='field-error']")
    assert messages_of(inquiry) == []
  end

  test "proposing a visit keeps an unsent draft in the reply box so the Owner can still send it",
       %{conn: conn} do
    owner = owner_fixture()
    inquiry = property_fixture(%{owner: owner}) |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    view |> form("#reply-form", reply: %{body: "Szkic odpowiedzi"}) |> render_change()
    view |> element("#propose-visit") |> render_click()

    assert List.last(messages(view)).body ==
             "Proponujemy wizytę na miejscu. Prosimy o dogodny termin."

    assert reply_box_text(view) == "Szkic odpowiedzi"
    refute has_element?(view, "#reply-form [data-role='field-error']")

    assert Enum.map(messages_of(inquiry), & &1.body) == [
             "Proponujemy wizytę na miejscu. Prosimy o dogodny termin."
           ]
  end

  test "a crafted draft keeps only the body and drops every other key", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner}) |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    render_hook(view, "draft_reply", %{
      "reply" => %{"body" => "Szkic", "padding" => String.duplicate("x", 10_000)}
    })

    assert reply_box_text(view) == "Szkic"
    assert :sys.get_state(view.pid).socket.assigns.reply_form.params == %{"body" => "Szkic"}
  end

  test "a crafted draft with a body that is not text leaves the reply box empty", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner}) |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    render_hook(view, "draft_reply", %{"reply" => %{"body" => %{"nested" => "Szkic"}}})

    assert reply_box_text(view) == ""
  end

  test "a crafted draft longer than the message limit is cut to the limit", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner}) |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    render_hook(view, "draft_reply", %{
      "reply" => %{"body" => String.duplicate("ż", Message.max_body_length() + 500)}
    })

    assert reply_box_text(view) == String.duplicate("ż", Message.max_body_length())
  end

  test "choosing another Inquiry starts it with an empty reply box", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    older = inquiry_at(property, %{}, ~U[2026-12-01 10:00:00Z])
    inquiry_at(property, %{}, ~U[2026-12-03 10:00:00Z])

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    view |> form("#reply-form", reply: %{body: "Do nowszego"}) |> render_change()
    view |> element("#inquiry-link-#{older.id}") |> render_click()

    assert reply_box_text(view) == ""
  end

  test "Zaproponuj wizytę sends the proposal and sets the status to visit", %{conn: conn} do
    owner = owner_fixture()
    inquiry = property_fixture(%{owner: owner}) |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)
    drain_emails()

    view |> element("#propose-visit") |> render_click()

    assert text(view, "#flash-info") =~ "Propozycja wizyty wysłana."
    assert text(view, "#inquiries-#{inquiry.id} [data-role='status']") == "Wizyta"

    assert List.last(messages(view)).body ==
             "Proponujemy wizytę na miejscu. Prosimy o dogodny termin."

    assert Repo.get!(Inquiry, inquiry.id).status == :visit
    assert [%{to: [{"", to}]}] = drain_emails()
    assert to == inquiry.email
  end

  test "changing the status updates the row and the panel summary follows", %{conn: conn} do
    owner = owner_fixture()
    user = user_fixture(%{owner: owner})
    inquiry = property_fixture(%{owner: owner}) |> inquiry_fixture()
    conn = log_in_user(conn, user)

    {:ok, view, _html} = live(conn, @path)

    view |> form("#inquiry-status-form", inquiry: %{status: "visit"}) |> render_change()

    assert text(view, "#flash-info") =~ "Status zmieniony."
    assert text(view, "#inquiries-#{inquiry.id} [data-role='status']") == "Wizyta"
    assert Repo.get!(Inquiry, inquiry.id).status == :visit

    {:ok, overview, _html} = live(conn, ~p"/panel")

    assert text(overview, "#summary [data-role='qualified'] [data-role='value']") == "1"
    assert text(overview, "#summary [data-role='visits'] [data-role='value']") == "1"

    view |> form("#inquiry-status-form", inquiry: %{status: "closed"}) |> render_change()

    {:ok, overview, _html} = live(conn, ~p"/panel")

    assert text(overview, "#summary [data-role='qualified'] [data-role='value']") == "0"
    assert text(overview, "#summary [data-role='visits'] [data-role='value']") == "0"
  end

  test "an unknown status sent by a crafted event is refused and the stored one kept", %{
    conn: conn
  } do
    owner = owner_fixture()
    inquiry = property_fixture(%{owner: owner}) |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    render_change(view, "set_status", %{"inquiry" => %{"status" => "deleted"}})
    render_change(view, "set_status", %{"inquiry" => "closed"})

    assert text(view, "#flash-error") =~ "Nie udało się zmienić statusu."
    assert Repo.get!(Inquiry, inquiry.id).status == :new
  end

  test "another Owner's Inquiry in the address is ignored and the first own one shown instead", %{
    conn: conn
  } do
    owner = owner_fixture()
    own = property_fixture(%{owner: owner}) |> inquiry_fixture()

    foreign =
      property_fixture(%{name: "Obcy Park"})
      |> inquiry_at(
        %{"company" => "Obca Firma", "email" => "obcy@firma.pl"},
        ~U[2026-12-01 10:00:00Z]
      )

    {:ok, view, html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live("#{@path}?z=#{foreign.id}")

    assert attribute(view, "#inquiry-link-#{own.id}", "aria-current") == "true"
    assert text(view, "#inquiry-tenant") == own.company
    refute html =~ "Obca Firma"
    refute render(view) =~ "obcy@firma.pl"
    refute render(view) =~ "Obcy Park"
  end

  test "crafted events cannot reach another Owner's Inquiry", %{conn: conn} do
    owner = owner_fixture()
    own = property_fixture(%{owner: owner}) |> inquiry_fixture()
    foreign = property_fixture() |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)
    drain_emails()

    render_submit(view, "reply", %{"id" => foreign.id, "reply" => %{"body" => "Hej"}})

    render_change(view, "set_status", %{
      "id" => foreign.id,
      "inquiry" => %{"status" => "closed", "id" => foreign.id}
    })

    render_click(view, "propose_visit", %{"id" => foreign.id})

    assert messages_of(foreign) == []
    assert Repo.get!(Inquiry, foreign.id).status == :new

    assert Enum.map(messages_of(own), & &1.body) == [
             "Hej",
             "Proponujemy wizytę na miejscu. Prosimy o dogodny termin."
           ]

    assert Repo.get!(Inquiry, own.id).status == :visit
    assert Enum.all?(drain_emails(), &(&1.to == [{"", own.email}]))
  end

  test "events without a shown Inquiry do nothing", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    render_submit(view, "reply", %{"reply" => %{"body" => "Hej"}})
    render_click(view, "propose_visit", %{})
    render_change(view, "set_status", %{"inquiry" => %{"status" => "closed"}})
    render_change(view, "filter", %{"filters" => "x"})

    assert text(view, "#inquiries-count") == "Wyniki: 0"
    assert Repo.aggregate(Message, :count) == 0
  end

  test "a hidden company shows as Firma ukryta without the Tenant's name or email, and a reply still reaches the Tenant",
       %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, available_area_m2: 6_000})

    {:ok, _space_request} =
      AwareRental.SpaceRequests.create_space_request(
        AwareRental.SpaceRequestsFixtures.valid_space_request_attrs(%{
          "area_min_m2" => "5000",
          "name" => "Anna Tajna",
          "company" => "Tajna Firma",
          "email" => "anna@tajna.pl",
          "phone" => "+48 601 222 333",
          "show_company" => "false"
        }),
        panel_options()
      )

    Oban.drain_queue(queue: :matching)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(view, "#inquiry-tenant") == "Firma ukryta"

    assert Enum.map(detail_rows(view), & &1.label) == [
             "Nieruchomość",
             "Potrzebna powierzchnia",
             "Termin wprowadzenia",
             "Długość najmu",
             "Źródło",
             "Doradca w rozmowie"
           ]

    refute has_element?(view, "#inquiry-email")
    refute has_element?(view, "#inquiry-phone")
    refute render(view) =~ "Tajna"
    refute render(view) =~ "anna@tajna.pl"
    refute render(view) =~ "601 222 333"
    refute render(view) =~ "601222333"
    drain_emails()

    view |> form("#reply-form", reply: %{body: "Dzień dobry"}) |> render_submit()

    assert [%{to: [{"", "anna@tajna.pl"}]}] = drain_emails()
  end

  test "a Space Request Inquiry shows the stored range, lease length, Property type and clear height, and the Tenant's phone in the contact row",
       %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, name: "Park Łódź", available_area_m2: 10_000})

    matched_inquiry(%{
      "area_min_m2" => "5000",
      "area_max_m2" => "8000",
      "move_in" => "within_6_months",
      "lease_length" => "years_3_5",
      "property_type" => "big_box",
      "min_clear_height_m" => "10",
      "name" => "Anna Nowak",
      "company" => "Logistyka Sp. z o.o.",
      "email" => "anna@firma.pl",
      "phone" => "+48 600 100 200",
      "advisor_email" => ""
    })

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert detail_rows(view) == [
             %{label: "Nieruchomość", value: "Park Łódź"},
             %{label: "Potrzebna powierzchnia", value: "5#{@nbsp}000–8#{@nbsp}000#{@nbsp}m²"},
             %{label: "Termin wprowadzenia", value: "W ciągu 6 miesięcy"},
             %{label: "Długość najmu", value: "3–5 lat"},
             %{label: "Typ obiektu", value: "Big box"},
             %{label: "Wysokość składowania", value: "od 10#{@nbsp}m"},
             %{label: "Źródło", value: "Zapotrzebowanie najemcy"},
             %{label: "Kontakt", value: "Anna Nowak, anna@firma.pl +48 600 100 200"},
             %{label: "Doradca w rozmowie", value: "Nie"}
           ]

    assert attribute(view, "#inquiry-phone", "href") == "tel:+48600100200"
  end

  test "a Space Request Inquiry with only the required fields shows its area, move-in and lease length and no empty rows",
       %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, name: "Park Łódź", available_area_m2: 10_000})

    matched_inquiry(%{
      "area_min_m2" => "5000",
      "move_in" => "now",
      "name" => "Anna Nowak",
      "email" => "anna@firma.pl",
      "phone" => "+48 600 100 200"
    })

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert Enum.map(detail_rows(view), &{&1.label, &1.value}) |> Enum.take(5) == [
             {"Nieruchomość", "Park Łódź"},
             {"Potrzebna powierzchnia", "5#{@nbsp}000#{@nbsp}m²"},
             {"Termin wprowadzenia", "Od zaraz"},
             {"Długość najmu", "Do ustalenia"},
             {"Źródło", "Zapotrzebowanie najemcy"}
           ]

    refute Enum.any?(detail_rows(view), &(&1.label in ["Typ obiektu", "Wysokość składowania"]))
  end

  test "a form Inquiry shows no Space Request rows and no phone", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner}) |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    refute Enum.any?(
             detail_rows(view),
             &(&1.label in ["Długość najmu", "Typ obiektu", "Wysokość składowania"])
           )

    refute has_element?(view, "#inquiry-phone")
  end

  test "user text is shown as text, never as markup", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})

    property
    |> inquiry_at(
      %{"company" => "<b>Firma</b>", "message" => "<script>alert(1)</script>"},
      ~U[2026-12-03 10:00:00Z]
    )

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(view, "#inquiry-tenant") == "<b>Firma</b>"
    assert hd(messages(view)).body == "<script>alert(1)</script>"
    refute has_element?(view, "#inquiry-detail script")
    refute has_element?(view, "#inquiry-tenant b")
  end

  test "a message's text starts right under its meta line, without a blank line", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    inquiry = inquiry_at(property, %{"message" => "Czy jest rampa?"}, ~U[2026-12-03 10:00:00Z])
    [message] = messages_of(inquiry)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert view
           |> element("#message-#{message.id} [data-role='body']")
           |> render()
           |> LazyHTML.from_fragment()
           |> LazyHTML.text() == "Czy jest rampa?"
  end

  test "a Space Request Inquiry's title names its Voivodeship, or Cała Polska for a request for all of Poland",
       %{conn: conn} do
    owner = owner_fixture()

    property_fixture(%{
      owner: owner,
      voivodeship: :mazowieckie,
      total_area_m2: 20_000,
      available_area_m2: 20_000
    })

    regional =
      matched_inquiry(%{
        "voivodeship" => "mazowieckie",
        "area_min_m2" => "2000",
        "move_in" => "now"
      })

    nationwide =
      matched_inquiry(%{
        "voivodeship" => "",
        "area_min_m2" => "12000",
        "move_in" => "within_6_months"
      })

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(view, "#inquiries-#{regional.id} [data-role='title']") ==
             "2#{@nbsp}000#{@nbsp}m², mazowieckie, od zaraz"

    assert text(view, "#inquiries-#{nationwide.id} [data-role='title']") ==
             "12#{@nbsp}000#{@nbsp}m², Cała Polska, w ciągu 6 miesięcy"

    view |> element("#inquiry-link-#{regional.id}") |> render_click()

    assert text(view, "#inquiry-detail h2") == "2#{@nbsp}000#{@nbsp}m², mazowieckie, od zaraz"
  end

  test "a visit request's title names the Property's town and a form Inquiry's does not", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, town: "Kraków"})

    visit =
      inquiry_at(
        property,
        %{"kind" => "visit_request", "area_needed_m2" => "7000", "move_in" => "now"},
        ~U[2026-12-03 10:00:00Z]
      )

    message =
      inquiry_at(
        property,
        %{"area_needed_m2" => "7000", "move_in" => "now"},
        ~U[2026-12-02 10:00:00Z]
      )

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(view, "#inquiries-#{visit.id} [data-role='title']") ==
             "7#{@nbsp}000#{@nbsp}m², Kraków, od zaraz"

    assert text(view, "#inquiry-detail h2") == "7#{@nbsp}000#{@nbsp}m², Kraków, od zaraz"

    assert text(view, "#inquiries-#{message.id} [data-role='title']") ==
             "7#{@nbsp}000#{@nbsp}m², od zaraz"
  end

  test "a Space Request Inquiry's needed area adds the office area and the ticked requirements, and its source reads Zapotrzebowanie najemcy",
       %{conn: conn} do
    owner = owner_fixture()

    property_fixture(%{
      owner: owner,
      name: "Park Łódź",
      total_area_m2: 20_000,
      available_area_m2: 20_000
    })

    inquiry =
      matched_inquiry(%{
        "voivodeship" => "",
        "area_min_m2" => "2380",
        "office_area_m2" => "173",
        "food_grade" => "true",
        "loading_docks" => "true",
        "property_type" => "light_production"
      })

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert attribute(view, "#inquiry-link-#{inquiry.id}", "aria-current") == "true"

    assert %{
             value:
               "2#{@nbsp}380#{@nbsp}m² + 173#{@nbsp}m² biura, standard spożywczy, doki załadunkowe, lekka produkcja"
           } =
             Enum.find(detail_rows(view), &(&1.label == "Potrzebna powierzchnia"))

    assert %{value: "Zapotrzebowanie najemcy"} =
             Enum.find(detail_rows(view), &(&1.label == "Źródło"))

    assert text(view, "#inquiries-#{inquiry.id} [data-role='subtitle']") =~
             "Park Łódź · Zapotrzebowanie · "

    assert texts(view, "#filters_zrodlo option[value='space_request']") == ["Zapotrzebowanie"]
  end

  test "a Space Request Inquiry without office area or requirements shows the area alone", %{
    conn: conn
  } do
    owner = owner_fixture()
    property_fixture(%{owner: owner, total_area_m2: 20_000, available_area_m2: 20_000})
    matched_inquiry(%{"area_min_m2" => "5000", "office_area_m2" => "0"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert %{value: "5#{@nbsp}000#{@nbsp}m²"} =
             Enum.find(detail_rows(view), &(&1.label == "Potrzebna powierzchnia"))
  end

  test "the filters have labels for screen readers only and the count sits in the same card", %{
    conn: conn
  } do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    assert texts(view, "#inquiry-filters label.sr-only") == ["Status", "Nieruchomość", "Źródło"]
    assert texts(view, "#inquiry-filters label:not(.sr-only)") == []
    assert text(view, "#inquiry-filter-card #inquiries-count") == "Wyniki: 0"
    assert has_element?(view, "#inquiry-filter-card #inquiry-filters")
  end

  test "the reply is sent with the first button and the visit proposal is the second", %{
    conn: conn
  } do
    owner = owner_fixture()
    property_fixture(%{owner: owner}) |> inquiry_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert ids(view, "#reply-form button") == ["send-reply", "propose-visit"]
  end

  test "the intro sits with the heading, before the export link", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    assert ids(view, "#owner-name, #inquiries-intro, #export-inquiries") ==
             ["owner-name", "inquiries-intro", "export-inquiries"]
  end

  test "the list loads 50 Inquiries at a time, the count covers every match and the button loads the rest once",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    inquiries = inquiries_in_order(property, 53)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert ids(view, "#inquiries > li[id^='inquiries-']") ==
             inquiries |> Enum.take(50) |> Enum.map(&"inquiries-#{&1.id}")

    assert text(view, "#inquiries-count") == "Wyniki: 53"
    assert text(view, "#load-more-inquiries-count") == "Pokazano 50 z 53"
    assert text(view, "#load-more-inquiries") == "Pokaż kolejne 3"

    view |> element("#load-more-inquiries") |> render_click()

    assert ids(view, "#inquiries > li[id^='inquiries-']") ==
             Enum.map(inquiries, &"inquiries-#{&1.id}")

    refute has_element?(view, "#load-more-inquiries")
    refute has_element?(view, "#load-more-inquiries-count")
  end

  test "with fewer than a page left the button names how many remain", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    inquiries_in_order(property, 51)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(view, "#load-more-inquiries") == "Pokaż kolejne 1"
    assert text(view, "#load-more-inquiries-count") == "Pokazano 50 z 51"
  end

  test "an Inquiry beyond the first page opens from the address while the list stays on its first page with no row highlighted",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    inquiries = inquiries_in_order(property, 52)
    oldest = List.last(inquiries)

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live("#{@path}?z=#{oldest.id}")

    assert attribute(view, "#inquiry-detail", "aria-labelledby") ==
             "inquiry-detail-heading-#{oldest.id}"

    refute has_element?(view, "#inquiries-#{oldest.id}")
    refute has_element?(view, "#inquiries a[aria-current='true']")
    assert hd(ids(view, "#inquiries > li[id^='inquiries-']")) == "inquiries-#{hd(inquiries).id}"
  end

  test "choosing and answering a row from the second page updates that row in place and keeps the loaded rows",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    inquiries = inquiries_in_order(property, 52)
    oldest = List.last(inquiries)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    view |> element("#load-more-inquiries") |> render_click()
    view |> element("#inquiry-link-#{oldest.id}") |> render_click()

    assert attribute(view, "#inquiry-link-#{oldest.id}", "aria-current") == "true"
    assert attribute(view, "#inquiry-link-#{hd(inquiries).id}", "aria-current") == nil

    view |> form("#reply-form", reply: %{body: "Dzień dobry"}) |> render_submit()

    assert text(view, "#inquiries-#{oldest.id} [data-role='status']") == "Podjęte"

    assert ids(view, "#inquiries > li[id^='inquiries-']") ==
             Enum.map(inquiries, &"inquiries-#{&1.id}")
  end

  test "a status change that takes the shown row out of the status filter removes it from the list",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    [newer, older] = inquiries_in_order(property, 2)

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live("#{@path}?status=new")

    view |> form("#inquiry-status-form", inquiry: %{status: "closed"}) |> render_change()

    assert ids(view, "#inquiries > li[id^='inquiries-']") == ["inquiries-#{older.id}"]
    assert text(view, "#inquiries-count") == "Wyniki: 1"

    assert attribute(view, "#inquiry-detail", "aria-labelledby") ==
             "inquiry-detail-heading-#{newer.id}"
  end

  test "an Inquiry arriving after the first page is loaded neither repeats nor hides a row of the next page",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    inquiries = inquiries_in_order(property, 52)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    inquiry_at(property, %{}, ~U[2026-12-02 10:00:00Z])
    view |> element("#load-more-inquiries") |> render_click()

    assert ids(view, "#inquiries > li[id^='inquiries-']") ==
             Enum.map(inquiries, &"inquiries-#{&1.id}")

    refute has_element?(view, "#load-more-inquiries")
  end

  test "an Inquiry deleted after the first page is loaded does not hide a row of the next page",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    inquiries = inquiries_in_order(property, 52)
    deleted = Enum.at(inquiries, 10)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    Repo.delete!(deleted)
    view |> element("#load-more-inquiries") |> render_click()

    assert ids(view, "#inquiries > li[id^='inquiries-']") ==
             Enum.map(inquiries, &"inquiries-#{&1.id}")
  end

  test "loading the last page moves focus to its first row and only then", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    inquiries = inquiries_in_order(property, 51)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert attribute(view, "#inquiries-count", "aria-live") == "polite"
    assert attribute(view, "#load-more-inquiries-count", "aria-live") == "polite"
    assert attribute(view, "#inquiry-link-#{hd(inquiries).id}", "phx-mounted") == nil

    view |> element("#load-more-inquiries") |> render_click()

    assert attribute(view, "#inquiry-link-#{List.last(inquiries).id}", "phx-mounted") ==
             Phoenix.json_library().encode!([["focus", %{}]])
  end

  test "opening the page without a chosen Inquiry shows the first one still in the filter", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    [newer, older] = inquiries_in_order(property, 2)

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live("#{@path}?status=new")

    set_status(newer, :closed)
    render_patch(view, "#{@path}?status=new")

    assert attribute(view, "#inquiry-detail", "aria-labelledby") ==
             "inquiry-detail-heading-#{older.id}"
  end

  test "after a filter with no rows, going back to a filter with rows pages from its own start without skipping",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    inquiries = inquiries_in_order(property, 52)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    view |> element("#load-more-inquiries") |> render_click()
    change_filters(view, %{"status" => "closed"})
    assert text(view, "#inquiries-count") == "Wyniki: 0"

    change_filters(view, %{"status" => "new"})
    view |> element("#load-more-inquiries") |> render_click()

    assert ids(view, "#inquiries > li[id^='inquiries-']") ==
             Enum.map(inquiries, &"inquiries-#{&1.id}")
  end

  test "changing a filter returns the list to its first page", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    inquiries = inquiries_in_order(property, 52)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    view |> element("#load-more-inquiries") |> render_click()
    change_filters(view, %{"status" => "new"})

    assert ids(view, "#inquiries > li[id^='inquiries-']") ==
             inquiries |> Enum.take(50) |> Enum.map(&"inquiries-#{&1.id}")

    assert text(view, "#load-more-inquiries-count") == "Pokazano 50 z 52"
  end

  test "a visitor who is not signed in is sent to the sign-in page", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/logowanie"}}} = live(conn, @path)
  end

  defp inquiry_at(property, attrs, inserted_at) do
    {:ok, inquiry} =
      Inquiries.create_inquiry(property, valid_inquiry_attrs(attrs), panel_options())

    inquiry
    |> Ecto.Changeset.change(inserted_at: inserted_at)
    |> Repo.update!()
  end

  defp inquiries_in_order(property, count) do
    for index <- 1..count do
      inquiry_at(property, %{}, DateTime.add(~U[2026-12-01 10:00:00Z], -index, :minute))
    end
  end

  defp matched_inquiry(space_request_attrs) do
    {:ok, space_request} =
      AwareRental.SpaceRequests.create_space_request(
        AwareRental.SpaceRequestsFixtures.valid_space_request_attrs(space_request_attrs),
        panel_options()
      )

    Oban.drain_queue(queue: :matching)
    Repo.get_by!(Inquiry, space_request_id: space_request.id)
  end

  defp set_status(inquiry, status) do
    inquiry |> Ecto.Changeset.change(status: status) |> Repo.update!()
  end

  defp change_filters(view, filters) do
    view |> form("#inquiry-filters", filters: filters) |> render_change()
  end

  defp messages_of(%Inquiry{id: inquiry_id}) do
    Message
    |> from(as: :message)
    |> where([message: message], message.inquiry_id == ^inquiry_id)
    |> order_by([message: message], asc: message.id)
    |> Repo.all()
  end

  defp drain_emails do
    Oban.drain_queue(queue: :mailers)
    received_emails()
  end

  defp received_emails do
    receive do
      {:email, email} -> [email | received_emails()]
    after
      0 -> []
    end
  end

  defp row_ids(view) do
    view
    |> ids("#inquiries > li[id^='inquiries-']")
    |> Enum.map(&(&1 |> String.replace_prefix("inquiries-", "") |> String.to_integer()))
    |> Enum.sort()
  end

  defp row(view, %Inquiry{id: id}) do
    %{
      title: text(view, "#inquiries-#{id} [data-role='title']"),
      subtitle: text(view, "#inquiries-#{id} [data-role='subtitle']"),
      status: text(view, "#inquiries-#{id} [data-role='status']")
    }
  end

  defp detail_rows(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#inquiry-facts [data-role='row']")
    |> Enum.map(fn row ->
      %{
        label: row |> LazyHTML.query("[data-role='label']") |> squished_text(),
        value: row |> LazyHTML.query("[data-role='value']") |> squished_text()
      }
    end)
  end

  defp messages(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#inquiry-messages li[id^='message-']")
    |> Enum.map(fn message ->
      %{
        meta: message |> LazyHTML.query("[data-role='meta']") |> squished_text(),
        body: message |> LazyHTML.query("[data-role='body']") |> LazyHTML.text()
      }
    end)
  end

  defp reply_box_text(view) do
    view
    |> element("#reply-form textarea")
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.text()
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
