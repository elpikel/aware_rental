defmodule AwareRentalWeb.Panel.DataSourcesLiveTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import AwareRental.PropertiesFixtures
  import AwareRental.XlsxFixtures
  import Ecto.Query
  import Phoenix.LiveViewTest

  alias AwareRental.Accounts.Scope
  alias AwareRental.ApiKeys
  alias AwareRental.Imports
  alias AwareRental.Imports.Import
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.Repo

  @path "/panel/zrodla-danych"
  @nbsp " "
  @header "Nieruchomość;Moduł;Powierzchnia m2;Status;Najemca;Koniec umowy;Czynsz bazowy\n"

  test "the page shows the Owner, the heading and the file import card with a template link", %{
    conn: conn
  } do
    owner = owner_fixture(%{name: "Panattoni"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(view, "#owner-name") == "Panattoni"
    assert text(view, "h1") == "Źródła danych"

    assert text(view, "#data-sources-intro") ==
             "Utrzymuj oferty aktualne bez ręcznego przepisywania: plikiem albo połączeniem z Twoim systemem."

    assert text(view, "#file-import-heading") == "Import pliku CSV lub Excel"

    assert view |> texts("#file-drop-zone > span") |> Enum.reject(&(&1 == "")) == [
             "Przeciągnij plik tutaj",
             ".csv, .xlsx, do 10#{@nbsp}MB",
             "Wybierz plik"
           ]

    assert text(view, "#upload-file") == "Wgraj plik"
    assert has_element?(view, "#import-form input[type='file'][accept='.csv,.xlsx']")
    assert text(view, "#download-template") == "Pobierz szablon"
    assert attribute(view, "#download-template", "href") == "/panel/zrodla-danych/szablon.csv"
    assert has_element?(view, "#panel-nav-data-sources[aria-current='page']")
    assert text(view, "#panel-nav-data-sources") == "Źródła danych"
    assert page_title(view) == "Źródła danych · AwareRental"
  end

  test "the overview links to the file import", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    assert text(view, "#import-file-link") == "Import CSV lub Excel"

    assert {:error, {:live_redirect, %{to: @path}}} =
             view |> element("#import-file-link") |> render_click()
  end

  test "errors past the first 50 are counted with the right Polish form", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    for {error_rows, more} <- [
          {51, "i 1#{@nbsp}kolejny"},
          {53, "i 3#{@nbsp}kolejne"},
          {55, "i 5#{@nbsp}kolejnych"}
        ] do
      upload_csv(
        view,
        "bledy.csv",
        @header <> String.duplicate("Nieznany;;100;Dostępne;;;\n", error_rows)
      )

      assert text(view, "#more-import-errors") == more

      view |> element("#cancel-import") |> render_click()
    end
  end

  test "the overview links to the API connection card", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/panel")

    assert text(view, "#connect-api-link") == "Podłącz API lub CRM"

    assert {:error, {:live_redirect, %{to: "/panel/zrodla-danych#api"}}} =
             view |> element("#connect-api-link") |> render_click()
  end

  test "without a key the API card says it is not connected and offers Połącz", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    assert text(view, "#api-heading") == "API lub CRM"

    assert text(view, "#api-intro") ==
             "Twój system wysyła zmiany dostępności, a AwareRental aktualizuje oferty sam."

    assert text(view, "#api-status") == "Niepołączone"
    assert text(view, "#connect-api") == "Połącz"
    refute has_element?(view, "#new-api-key")
    refute has_element?(view, "#rotate-api-key")
    refute has_element?(view, "#disconnect-api")
  end

  test "Połącz creates a key shown once; after a reload only its prefix is shown", %{conn: conn} do
    owner = owner_fixture()
    conn = log_in_user(conn, user_fixture(%{owner: owner}))
    {:ok, view, _html} = live(conn, @path)

    view |> element("#connect-api") |> render_click()

    token = attribute(view, "#new-api-key-value", "value")
    key = ApiKeys.active_key(Scope.for_owner(owner))

    assert token =~ ~r/\Aar_[A-Za-z0-9_-]{43}\z/
    assert key.token_hash == :crypto.hash(:sha256, token)
    assert attribute(view, "#new-api-key", "role") == "status"
    assert text(view, "#new-api-key-warning") == "Skopiuj klucz teraz. Nie pokażemy go ponownie."
    assert text(view, "#api-status") == "Połączono"
    assert text(view, "#api-key-prefix") == String.slice(token, 0, 8) <> "…"
    assert text(view, "#api-key-last-used") == "Jeszcze nieużywany"
    refute has_element?(view, "#connect-api")

    {:ok, reloaded, html} = live(conn, @path)

    refute html =~ token
    refute has_element?(reloaded, "#new-api-key")
    assert text(reloaded, "#api-status") == "Połączono"
    assert text(reloaded, "#api-key-prefix") == String.slice(token, 0, 8) <> "…"
  end

  test "the new key is kept out of the socket's inspected assigns", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    view |> element("#connect-api") |> render_click()

    token = attribute(view, "#new-api-key-value", "value")
    %{socket: socket} = :sys.get_state(view.pid)

    assert token =~ ~r/\Aar_/
    refute inspect(socket.assigns) =~ token
    refute inspect(socket.assigns.new_api_token) =~ token
  end

  test "Połącz sent while a key is active keeps that key and shows no new one", %{conn: conn} do
    owner = owner_fixture()
    {:ok, %{key: key, token: token}} = ApiKeys.create_key(Scope.for_owner(owner))
    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    render_click(view, "connect_api", %{})

    assert ApiKeys.active_key(Scope.for_owner(owner)).id == key.id
    assert {:ok, %Scope{}} = ApiKeys.authenticate(token)
    refute has_element?(view, "#new-api-key")
    assert text(view, "#api-status") == "Połączono"
  end

  test "the API card shows when the key was last used", %{conn: conn} do
    owner = owner_fixture()
    {:ok, %{key: key}} = ApiKeys.create_key(Scope.for_owner(owner))
    key |> Ecto.Changeset.change(last_used_at: ~U[2026-12-04 09:05:00Z]) |> Repo.update!()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(view, "#api-key-last-used") == "04.12.2026, 09:05"
  end

  test "Wygeneruj nowy klucz replaces the key and the old one stops working", %{conn: conn} do
    owner = owner_fixture()
    {:ok, %{token: old_token}} = ApiKeys.create_key(Scope.for_owner(owner))
    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert attribute(view, "#rotate-api-key", "data-confirm") ==
             "Stary klucz przestanie działać. Kontynuować?"

    view |> element("#rotate-api-key") |> render_click()

    new_token = attribute(view, "#new-api-key-value", "value")

    refute new_token == old_token
    assert ApiKeys.authenticate(old_token) == :error
    assert {:ok, %Scope{}} = ApiKeys.authenticate(new_token)
  end

  test "Rozłącz revokes the key and the card goes back to not connected", %{conn: conn} do
    owner = owner_fixture()
    {:ok, %{token: token}} = ApiKeys.create_key(Scope.for_owner(owner))
    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert attribute(view, "#disconnect-api", "data-confirm") ==
             "Klucz przestanie działać, a Twój system nie będzie mógł wysyłać zmian. Rozłączyć?"

    view |> element("#disconnect-api") |> render_click()

    assert ApiKeys.authenticate(token) == :error
    assert text(view, "#api-status") == "Niepołączone"
    assert has_element?(view, "#connect-api")
    refute has_element?(view, "#api-key-prefix")
  end

  test "another Owner's key is never shown on the page", %{conn: conn} do
    {:ok, _created} = ApiKeys.create_key(Scope.for_owner(owner_fixture()))

    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    assert text(view, "#api-status") == "Niepołączone"
  end

  test "the API card shows the endpoint, a curl example and the fields and error codes on the page",
       %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)
    endpoint = AwareRentalWeb.Endpoint.url() <> "/api/v1/units"

    assert text(view, "#api-endpoint") == endpoint
    assert text(view, "#api-curl-example") =~ "curl -X POST #{endpoint}"
    assert text(view, "#api-curl-example") =~ "Authorization: Bearer ar_YOUR_KEY"
    assert attribute(view, "#api-docs-link", "href") == "#api-reference"

    assert texts(view, "#api-fields [data-role=name]") ==
             ["property", "unit", "area_m2", "status", "tenant", "lease_end", "base_rent"]

    assert texts(view, "#api-fields [data-role=required]") ==
             ["tak", "nie", "tak", "tak", "nie", "nie", "nie"]

    assert texts(view, "#api-error-codes [data-role=code]") == [
             "unauthorized",
             "invalid_request",
             "unsupported_media_type",
             "not_acceptable",
             "request_entity_too_large",
             "bad_request",
             "not_found",
             "internal_server_error",
             "missing_property",
             "invalid_property",
             "property_not_found",
             "ambiguous_property",
             "missing_area",
             "invalid_area",
             "missing_status",
             "unknown_status",
             "invalid_label",
             "duplicate_unit",
             "invalid_tenant",
             "invalid_lease_end",
             "invalid_rent",
             "invalid_unit"
           ]

    assert text(view, "#api-error-property_not_found [data-role=description]") ==
             "nie znaleziono nieruchomości o tej nazwie."

    assert text(view, "#api-error-not_acceptable [data-role=description]") ==
             "nagłówek Accept nie dopuszcza odpowiedzi JSON (406)."

    assert text(view, "#api-field-lease_end [data-role=description]") ==
             "Koniec umowy jako tekst: YYYY-MM, MM.YYYY, YYYY-MM-DD albo DD.MM.YYYY (liczy się miesiąc); null czyści."
  end

  test "an import made through the API shows in the history as API", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, name: "Park"})

    {:ok, _result} =
      Imports.apply_units(Scope.for_owner(owner), [
        %{"property" => "Park", "area_m2" => 100, "status" => "available"}
      ])

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert texts(view, "#imports [data-role=source]") == ["API"]
  end

  test "an uploaded CSV shows the mapping, the counts and the rows with errors, and writes nothing",
       %{conn: conn} do
    owner = owner_fixture()
    park = property_fixture(%{owner: owner, name: "Park Łódź", total_area_m2: 50_000})
    unit_fixture(%{property: park, label: "A1", area_m2: 1_000})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    upload_csv(
      view,
      "oferty.csv",
      @header <>
        "Park Łódź;A1;1200;Wynajęte;Firma;03.2029;\n" <>
        "Park Łódź;A2;2 380;Dostępne;;;4,50\n" <>
        "Park Łódź;;900;Dostępne;;;\n" <>
        "Park Łódź;A3;;Dostępne;;;\n"
    )

    assert text(view, "#import-file [data-role='name']") == "oferty.csv"
    assert text(view, "#import-file [data-role='rows']") == "4#{@nbsp}wiersze"
    assert text(view, "#count-add") == "Do dodania: 2"
    assert text(view, "#count-change") == "Do zmiany: 1"
    assert text(view, "#count-errors") == "Błędy: 1"

    assert texts(view, "#column-mapping [data-role='header']") == [
             "Nieruchomość",
             "Moduł",
             "Powierzchnia m2",
             "Status",
             "Najemca",
             "Koniec umowy",
             "Czynsz bazowy"
           ]

    assert selected_mapping(view) == [
             "property",
             "unit_label",
             "area_m2",
             "status",
             "tenant_name",
             "lease_end",
             "base_rent"
           ]

    assert texts(view, "#mapping_0 option") == [
             "Pomiń",
             "Nieruchomość",
             "Moduł",
             "Powierzchnia m2",
             "Status",
             "Najemca",
             "Koniec umowy",
             "Czynsz bazowy"
           ]

    assert texts(view, "#column-mapping [data-role='example']") == [
             "Park Łódź",
             "A1",
             "1200",
             "Wynajęte",
             "Firma",
             "03.2029",
             ""
           ]

    assert texts(view, "#import-errors li") == [
             "Wiersz 5: brak powierzchni modułu. Ten wiersz zostanie pominięty."
           ]

    assert text(view, "#unlabelled-note") ==
             "Wiersze bez oznaczenia modułu zawsze dodają nowy moduł."

    refute has_element?(view, "#confirm-import[disabled]")
    assert text(view, "#confirm-import") == "Zatwierdź import"
    assert text(view, "#cancel-import") == "Anuluj"
    assert unit_rows(park) == [%{label: "A1", area_m2: 1_000, status: :available}]
    assert Repo.aggregate(Import, :count) == 0
  end

  test "changing a column's field works the preview out again", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, name: "Park"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    upload_csv(view, "plik.csv", "Obiekt,Kod,Metry,Status\nPark,A1,100,Dostępne\n")

    assert selected_mapping(view) == ["property", "skip", "skip", "status"]
    assert texts(view, "#import-errors li") == ["Wskaż kolumny: Powierzchnia m2."]
    assert text(view, "#count-add") == "Do dodania: 0"
    assert has_element?(view, "#confirm-import[disabled]")

    view
    |> form("#mapping-form", mapping: %{"1" => "unit_label", "2" => "area_m2"})
    |> render_change()

    assert selected_mapping(view) == ["property", "unit_label", "area_m2", "status"]
    assert text(view, "#count-add") == "Do dodania: 1"
    refute has_element?(view, "#import-errors")
    refute has_element?(view, "#unlabelled-note")
    refute has_element?(view, "#confirm-import[disabled]")

    view |> form("#mapping-form", mapping: %{"1" => "skip"}) |> render_change()

    assert selected_mapping(view) == ["property", "skip", "area_m2", "status"]

    assert text(view, "#unlabelled-note") ==
             "Wiersze bez oznaczenia modułu zawsze dodają nowy moduł."
  end

  test "confirming writes the valid rows and says how many Units were added and changed", %{
    conn: conn
  } do
    owner = owner_fixture()
    park = property_fixture(%{owner: owner, name: "Park", total_area_m2: 50_000})
    unit_fixture(%{property: park, label: "A1", area_m2: 1_000})
    unit_fixture(%{property: park, label: "A2", area_m2: 1_000})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    upload_csv(
      view,
      "oferty.csv",
      @header <>
        "Park;A1;1100;Wynajęte;Firma;;\n" <>
        "Park;A2;1200;W negocjacjach;;;\n" <>
        "Park;B1;3000;Dostępne;;;4,50\n" <>
        "Park;B2;2000;Dostępne;;;\n" <>
        "Park;B3;500;Dostępne;;;\n" <>
        "Park;B4;;Dostępne;;;\n"
    )

    view |> element("#confirm-import") |> render_click()

    assert text(view, "#import-done") ==
             "Import zapisany Dodano 3#{@nbsp}moduły, zmieniono 2, pominięto 1#{@nbsp}wiersz z błędem. Zobacz w panelu Wgraj kolejny plik"

    assert attribute(view, "#import-done", "role") == "status"
    assert attribute(view, "#import-done-panel-link", "href") == "/panel"

    assert unit_rows(park) == [
             %{label: "A1", area_m2: 1_100, status: :leased},
             %{label: "A2", area_m2: 1_200, status: :negotiating},
             %{label: "B1", area_m2: 3_000, status: :available},
             %{label: "B2", area_m2: 2_000, status: :available},
             %{label: "B3", area_m2: 500, status: :available}
           ]

    assert %Property{available_area_m2: 5_500, smallest_unit_m2: 500} = Repo.reload!(park)
    assert Decimal.equal?(Repo.reload!(park).base_rent_eur_m2, "4.50")

    [import] = Repo.all(Import)

    assert %Import{
             source: :file,
             filename: "oferty.csv",
             added_count: 3,
             changed_count: 2,
             error_count: 1
           } =
             import

    assert texts(view, "#imports tr[id^='imports-'] td") == [
             Calendar.strftime(Date.utc_today(), "%d.%m.%Y"),
             "Plik: oferty.csv",
             "3",
             "2",
             "1"
           ]

    view |> element("#import-another") |> render_click()

    assert has_element?(view, "#import-form")
    refute has_element?(view, "#import-done")
  end

  test "the done message uses the Polish plural forms", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, name: "Park", total_area_m2: 900_000})

    rows = Enum.map_join(1..5, fn index -> "Park;M#{index};100;Dostępne;;;\n" end)
    errors = Enum.map_join(1..2, fn _index -> "Park;;;Dostępne;;;\n" end)

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    upload_csv(view, "piec.csv", @header <> rows <> errors)
    view |> element("#confirm-import") |> render_click()

    assert text(view, "#import-done-counts") ==
             "Dodano 5#{@nbsp}modułów, zmieniono 0, pominięto 2#{@nbsp}wiersze z błędami."

    view |> element("#import-another") |> render_click()
    upload_csv(view, "jeden.csv", @header <> "Park;N1;100;Dostępne;;;\n")
    view |> element("#confirm-import") |> render_click()

    assert text(view, "#import-done-counts") == "Dodano 1#{@nbsp}moduł, zmieniono 0."
  end

  test "cancelling the preview writes nothing and goes back to the upload", %{conn: conn} do
    owner = owner_fixture()
    park = property_fixture(%{owner: owner, name: "Park"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    upload_csv(view, "oferty.csv", @header <> "Park;A1;100;Dostępne;;;\n")
    view |> element("#cancel-import") |> render_click()

    assert has_element?(view, "#import-form")
    refute has_element?(view, "#import-preview")
    assert unit_rows(park) == []
    assert Repo.aggregate(Import, :count) == 0
  end

  test "a file over 10 MB or of another type is refused before uploading", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    too_large =
      file_input(view, "#import-form", :file, [
        %{name: "duzy.csv", content: :binary.copy("a", 10 * 1024 * 1024 + 1), type: "text/csv"}
      ])

    assert {:error, [[_ref, :too_large]]} = render_upload(too_large, "duzy.csv")
    assert texts(view, "[data-role='entry-error']") == ["Plik jest za duży (do 10#{@nbsp}MB)."]

    view |> element("#pending-file button[id^='cancel-upload-']") |> render_click()

    not_accepted =
      file_input(view, "#import-form", :file, [
        %{name: "oferty.pdf", content: "%PDF", type: "application/pdf"}
      ])

    assert {:error, [[_not_accepted_ref, :not_accepted]]} =
             render_upload(not_accepted, "oferty.pdf")

    assert texts(view, "[data-role='entry-error']") == ["Wgraj plik .csv albo .xlsx."]
  end

  @tag :tmp_dir
  test "the same rows in an xlsx file give the same preview as in a CSV", %{conn: conn} do
    owner = owner_fixture()
    park = property_fixture(%{owner: owner, name: "Park Łódź"})
    unit_fixture(%{property: park, label: "A1", area_m2: 1_000})
    conn = log_in_user(conn, user_fixture(%{owner: owner}))

    {:ok, csv_view, _html} = live(conn, @path)

    upload_csv(
      csv_view,
      "oferty.csv",
      @header <>
        "Park Łódź;A1;1200;Wynajęte;;;\nPark Łódź;A2;2380;Dostępne;;;4,5\nObcy;A9;10;Dostępne;;;\n"
    )

    xlsx =
      rows_xlsx_binary([
        String.split(String.trim(@header), ";"),
        ["Park Łódź", "A1", 1200, "Wynajęte"],
        ["Park Łódź", "A2", 2380.0, "Dostępne", nil, nil, 4.5],
        ["Obcy", "A9", 10, "Dostępne"]
      ])

    {:ok, xlsx_view, _html} = live(conn, @path)

    xlsx_view
    |> file_input("#import-form", :file, [
      %{
        name: "oferty.xlsx",
        content: xlsx,
        type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
      }
    ])
    |> render_upload("oferty.xlsx")

    xlsx_view |> form("#import-form") |> render_submit()

    for selector <- ["#count-add", "#count-change", "#count-errors", "#import-errors"] do
      assert text(xlsx_view, selector) == text(csv_view, selector)
    end

    assert selected_mapping(xlsx_view) == selected_mapping(csv_view)
    assert text(xlsx_view, "#count-add") == "Do dodania: 1"
    assert text(xlsx_view, "#count-change") == "Do zmiany: 1"
    assert text(xlsx_view, "#import-file [data-role='name']") == "oferty.xlsx"
  end

  test "the history lists only the Owner's own imports, newest first, or says there were none", %{
    conn: conn
  } do
    owner = owner_fixture()
    other_owner = owner_fixture()

    insert_import(%{
      owner_id: other_owner.id,
      filename: "obcy.csv",
      inserted_at: ~U[2026-11-20 08:00:00Z]
    })

    {:ok, empty_view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert text(empty_view, "#no-imports") == "Nie było jeszcze żadnego importu."
    assert texts(empty_view, "#imports tr[id^='imports-']") == []

    older =
      insert_import(%{
        owner_id: owner.id,
        filename: "<b>stary.csv",
        inserted_at: ~U[2026-11-02 08:00:00Z]
      })

    newer =
      insert_import(%{owner_id: owner.id, source: :api, inserted_at: ~U[2026-11-05 08:00:00Z]})

    {:ok, view, _html} = build_conn() |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    assert ids(view, "#imports tr[id^='imports-']") == [
             "imports-#{newer.id}",
             "imports-#{older.id}"
           ]

    assert texts(view, "#imports-#{newer.id} td") == ["05.11.2026", "API", "4", "2", "1"]

    assert texts(view, "#imports-#{older.id} td") == [
             "02.11.2026",
             "Plik: <b>stary.csv",
             "4",
             "2",
             "1"
           ]

    refute has_element?(view, "#imports-#{older.id} b")
  end

  test "a Property name of another Owner is an error row and nothing of theirs leaks or changes",
       %{
         conn: conn
       } do
    owner = owner_fixture()
    other_owner = owner_fixture()
    foreign = property_fixture(%{owner: other_owner, name: "Obcy Park"})
    foreign_unit = unit_fixture(%{property: foreign, label: "A1", area_m2: 700})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    upload_csv(view, "oferty.csv", @header <> "Obcy Park;A1;100;Dostępne;;;\n")

    assert texts(view, "#import-errors li") == [
             "Wiersz 2: nie znaleziono nieruchomości o tej nazwie. Ten wiersz zostanie pominięty."
           ]

    assert has_element?(view, "#confirm-import[disabled]")

    render_click(view, "confirm_import", %{})

    assert Repo.reload!(foreign_unit).area_m2 == 700
    assert Repo.aggregate(Import, :count) == 0
  end

  @tag :tmp_dir
  test "hostile files show a Polish error and never crash", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@path)

    doctype_xlsx =
      "<!DOCTYPE x [<!ENTITY a \"a\">]><worksheet/>"
      |> workbook_entries()
      |> xlsx_binary()

    for {name, content, message} <- [
          {"oferty.xlsx", <<0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1>>,
           "Plik nie jest w kodowaniu UTF-8."},
          {"bomba.xlsx", doctype_xlsx, "Plik zawiera niedozwolone elementy XML."},
          {"smieci.csv", <<0, 255, 254, 1, 2, 3>>, "Plik nie jest w kodowaniu UTF-8."},
          {"cp1250.csv", "Nieruchomo\xB6\xE6;Modu\xB3\n", "Plik nie jest w kodowaniu UTF-8."},
          {"pusty.csv", "\n \r\n", "Plik jest pusty."},
          {"zip.csv", "PK\x03\x04junk", "Plik nie jest prawidłowym plikiem .xlsx."}
        ] do
      view
      |> file_input("#import-form", :file, [%{name: name, content: content, type: "text/csv"}])
      |> render_upload(name)

      view |> form("#import-form") |> render_submit()

      assert text(view, "#file-error") == message
      refute has_element?(view, "#import-preview")
    end
  end

  test "hostile mapping, confirm and cancel events change nothing they should not", %{conn: conn} do
    owner = owner_fixture()
    park = property_fixture(%{owner: owner, name: "Park"})

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@path)

    render_change(view, "change_mapping", %{"mapping" => %{"0" => "property"}})
    render_click(view, "confirm_import", %{})
    render_click(view, "cancel_upload", %{"ref" => "unknown"})
    render_click(view, "start_over", %{"anything" => ["x"]})

    upload_csv(view, "oferty.csv", @header <> "Park;A1;100;Dostępne;;;\n")

    for payload <- [
          %{},
          %{"mapping" => "junk"},
          %{"mapping" => ["property"]},
          %{"mapping" => %{"0" => ["property"], "1" => %{"a" => "b"}}},
          %{"mapping" => %{"99" => "property", "-1" => "status", "abc" => "area_m2"}},
          %{"mapping" => %{"2" => "owner_id", "3" => "String.to_atom"}}
        ] do
      render_change(view, "change_mapping", payload)
    end

    assert selected_mapping(view) == [
             "skip",
             "skip",
             "skip",
             "skip",
             "tenant_name",
             "lease_end",
             "base_rent"
           ]

    assert texts(view, "#import-errors li") == [
             "Wskaż kolumny: Nieruchomość, Powierzchnia m2, Status."
           ]

    assert unit_rows(park) == []
  end

  test "a visitor who is not signed in is sent to the sign-in page", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/logowanie"}}} = live(conn, @path)
  end

  defp upload_csv(view, name, content) do
    view
    |> file_input("#import-form", :file, [%{name: name, content: content, type: "text/csv"}])
    |> render_upload(name)

    view |> form("#import-form") |> render_submit()
  end

  defp insert_import(attrs) do
    %{
      owner_id: attrs.owner_id,
      source: Map.get(attrs, :source, :file),
      filename: Map.get(attrs, :filename),
      added_count: 4,
      changed_count: 2,
      error_count: 1
    }
    |> Import.create_changeset()
    |> Ecto.Changeset.put_change(:inserted_at, attrs.inserted_at)
    |> Repo.insert!()
  end

  defp unit_rows(%Property{id: property_id}) do
    Unit
    |> from(as: :unit)
    |> where([unit: unit], unit.property_id == ^property_id)
    |> order_by([unit: unit], asc: unit.position, asc: unit.id)
    |> select([unit: unit], %{label: unit.label, area_m2: unit.area_m2, status: unit.status})
    |> Repo.all()
  end

  defp selected_mapping(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#column-mapping select option[selected]")
    |> LazyHTML.attribute("value")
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
    |> String.split(~r/[ \t\n\r]+/)
    |> Enum.reject(&(&1 == ""))
    |> Enum.join(" ")
  end
end
