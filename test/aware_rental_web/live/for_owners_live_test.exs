defmodule AwareRentalWeb.ForOwnersLiveTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import Phoenix.LiveViewTest
  import Swoosh.TestAssertions

  alias AwareRental.Accounts.CallRequest
  alias AwareRental.Accounts.User
  alias AwareRental.Owners.Owner
  alias AwareRental.Repo

  test "the page shows what an Owner gets, the three steps, the price and the registration form",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    assert page_title(view) == "Dla właścicieli magazynów · AwareRental"
    assert text(view, "h1") == "Zapytania o najem prosto do Twojego działu najmu"

    assert text(view, "#for-owners-intro") ==
             "Wystaw wolne moduły i obiekty w budowie. Najemcy znajdują je na mapie i piszą do Ciebie, bez pośrednika po drodze."

    assert texts(view, "#benefits h3") == [
             "Zapytania bez pośrednika",
             "Zajętość parków w jednym widoku",
             "Popyt najemców w regionie"
           ]

    assert texts(view, "#benefits p") == [
             "Formularz ze strony nieruchomości trafia do Twojego działu najmu. Widzisz firmę, potrzebną powierzchnię i termin.",
             "Każdy park to pasek, każdy moduł to blok: wynajęte, w negocjacjach, wolne, w przygotowaniu. Z datami końca umów.",
             "Widzisz, jakiej powierzchni, gdzie i na kiedy szukają najemcy, oraz zapotrzebowania pasujące do Twoich wolnych modułów."
           ]

    assert texts(view, "#how-it-works li > span") == ["1", "2", "3"]

    assert texts(view, "#how-it-works h3") == [
             "Dodaj oferty",
             "Potwierdzaj dostępność",
             "Odpowiadaj na zapytania"
           ]

    assert texts(view, "#how-it-works p") == [
             "Ręcznie, plikiem CSV lub Excel albo przez API z Twojego systemu.",
             "Jedno kliknięcie na park. Najemca widzi datę ostatniego potwierdzenia.",
             "Wszystkie zapytania i prośby o wizytę w jednej liście, ze statusem."
           ]

    assert text(view, "#rejestracja h2") == "Załóż konto właściciela"

    assert text(view, "#rejestracja-intro") ==
             "Konta weryfikujemy ręcznie, żeby oferty wystawiali tylko faktyczni właściciele obiektów."

    assert texts(view, "#owner-registration-form label") == [
             "Firma",
             "Imię i nazwisko",
             "E-mail służbowy",
             "Telefon"
           ]

    assert text(view, "#register-submit") == "Załóż konto"
    assert text(view, "#call-submit") == "Umów rozmowę"
  end

  test "the hero offers registration on this page and sign-in", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    assert text(view, "#hero-register") == "Załóż konto właściciela"
    assert attribute(view, "#hero-register", "href") == "#rejestracja"
    assert text(view, "#hero-login") == "Zaloguj się"
    assert attribute(view, "#hero-login", "href") == "/logowanie"
  end

  test "the header links Dla właścicieli to the page, marked as current there", %{conn: conn} do
    {:ok, search_view, _html} = live(conn, ~p"/")
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    assert text(search_view, "#nav-for-owners") == "Dla właścicieli"
    assert attribute(search_view, "#nav-for-owners", "href") == "/dla-wlascicieli"
    assert has_element?(view, "#nav-for-owners[aria-current='page']")
  end

  test "the price section shows the fee as a placeholder and that the Tenant pays nothing", %{
    conn: conn
  } do
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    assert text(view, "#pricing h2") == "Ile to kosztuje"
    assert text(view, "#pricing-fee") == "Rozliczenie: [MODEL OPŁAT]."

    assert text(view, "#pricing-tenant") ==
             "Najemca nie płaci nic. Wystawienie oferty i panel są w cenie."
  end

  test "asking for an account stores an unapproved user and their Owner, confirms and signs nobody in",
       %{conn: conn} do
    email = unique_user_email()
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    view
    |> registration_form(%{email: email})
    |> put_submitter("#register-submit")
    |> render_submit()

    user = User |> Repo.get_by!(email: email) |> Repo.preload(:owner)
    assert user.approved_at == nil
    assert user.owner.name == "Magazyny Nowak Sp. z o.o."

    assert text(view, "#registration-done h3") == "Zgłoszenie przyjęte"

    assert text(view, "#registration-done [data-role='done-message']") ==
             "Zweryfikujemy firmę i wyślemy link do ustawienia hasła."

    assert attribute(view, "#registration-done", "role") == "status"
    refute has_element?(view, "#owner-registration-form")
    refute has_element?(view, "#panel-link")
    assert has_element?(view, "#owner-login-link")

    assert_no_email_sent()
    Oban.drain_queue(queue: :mailers)

    assert_email_sent(
      to: [{"", "zespol@awarerental.example"}],
      subject: "Nowe zgłoszenie właściciela"
    )
  end

  test "pressing Enter without choosing a button asks for an account", %{conn: conn} do
    email = unique_user_email()
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    view
    |> registration_form(%{email: email})
    |> render_submit()

    assert has_element?(view, "#registration-done")
    assert %User{} = Repo.get_by(User, email: email)
  end

  test "Wróć do formularza shows an empty form again", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")
    view |> registration_form(%{}) |> render_submit()

    view |> element("#back-to-form") |> render_click()

    refute has_element?(view, "#registration-done")
    assert attribute(view, "#owner_registration_company", "value") == nil
  end

  test "each missing field shows an error and nothing is stored", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    view
    |> form("#owner-registration-form",
      owner_registration: %{company: "", name: "", email: "", phone: ""}
    )
    |> render_submit()

    for field <- ["company", "name", "email", "phone"] do
      assert text(view, "#owner_registration_#{field}-error") == "Uzupełnij to pole"
    end

    refute has_element?(view, "#registration-done")
    assert Repo.aggregate(User, :count) == 0
    assert Repo.aggregate(Owner, :count) == 0
    refute_email_sent()
  end

  test "a malformed email shows an error while typing and when sent", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    view |> registration_form(%{email: "anna@firma"}) |> render_change()

    assert text(view, "#owner_registration_email-error") ==
             "Podaj adres e-mail, np. jan@firma.pl"

    view |> registration_form(%{email: "anna@firma"}) |> render_submit()

    assert text(view, "#owner_registration_email-error") ==
             "Podaj adres e-mail, np. jan@firma.pl"

    assert Repo.aggregate(User, :count) == 0
  end

  test "an email with shell metacharacters is refused, nothing is stored and the team gets no email",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    for email <- [
          "a`id`@firma.pl",
          "a$(id)@firma.pl",
          "a&&id@firma.pl",
          "a|id@firma.pl",
          "a'b@firma.pl"
        ] do
      view |> registration_form(%{email: email}) |> render_submit()

      assert text(view, "#owner_registration_email-error") ==
               "Podaj adres e-mail, np. jan@firma.pl"
    end

    assert Repo.aggregate(User, :count) == 0
    assert Repo.aggregate(Owner, :count) == 0
    refute_email_sent()
  end

  test "a name with control characters is refused", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    view |> registration_form(%{name: "Anna\r\nBcc: x@y.z"}) |> render_submit()

    assert text(view, "#owner_registration_name-error") == "Usuń niedozwolone znaki"
    assert Repo.aggregate(User, :count) == 0
    refute_email_sent()
  end

  test "an email that already has an account gets the same confirmation and nothing is stored",
       %{conn: conn} do
    user_fixture(%{email: "anna@firma.pl"})
    user_count = Repo.aggregate(User, :count)
    owner_count = Repo.aggregate(Owner, :count)
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    view |> registration_form(%{email: "anna@firma.pl"}) |> render_submit()

    assert text(view, "#registration-done h3") == "Zgłoszenie przyjęte"

    assert text(view, "#registration-done [data-role='done-message']") ==
             "Zweryfikujemy firmę i wyślemy link do ustawienia hasła."

    assert Repo.aggregate(User, :count) == user_count
    assert Repo.aggregate(Owner, :count) == owner_count
    refute_email_sent()
  end

  test "asking for a call stores a call request, emails the team and confirms", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    view
    |> registration_form(%{email: "anna@firma.pl"})
    |> put_submitter("#call-submit")
    |> render_submit()

    assert %CallRequest{company: "Magazyny Nowak Sp. z o.o.", email: "anna@firma.pl"} =
             Repo.one!(CallRequest)

    assert text(view, "#call-done h3") == "Prośba o rozmowę wysłana"
    assert text(view, "#call-done [data-role='done-message']") == "Oddzwonimy na podany numer."
    assert attribute(view, "#call-done", "role") == "status"
    assert Repo.aggregate(User, :count) == 0
    assert_no_email_sent()
    Oban.drain_queue(queue: :mailers)
    assert_email_sent(to: [{"", "zespol@awarerental.example"}], subject: "Prośba o rozmowę")
  end

  test "an invalid call request shows the errors and stores nothing", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    view
    |> registration_form(%{phone: "abc"})
    |> put_submitter("#call-submit")
    |> render_submit()

    assert text(view, "#owner_registration_phone-error") ==
             "Podaj numer telefonu, np. +48 600 100 200"

    assert Repo.aggregate(CallRequest, :count) == 0
    refute_email_sent()
  end

  test "hostile payloads show errors or the form and store nothing", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/dla-wlascicieli")

    render_change(view, "validate", %{})
    render_change(view, "validate", %{"owner_registration" => "x"})
    render_submit(view, "submit", %{"owner_registration" => ["x"], "intent" => %{"x" => "y"}})

    render_submit(view, "submit", %{
      "owner_registration" => %{"company" => %{"x" => "y"}, "email" => ["a@b.pl"]},
      "intent" => "call"
    })

    assert has_element?(view, "#owner-registration-form")
    assert Repo.aggregate(User, :count) == 0
    assert Repo.aggregate(CallRequest, :count) == 0
    refute_email_sent()
  end

  test "the page for Owners has its own title, description and canonical address", %{conn: conn} do
    tags =
      conn |> get(~p"/dla-wlascicieli") |> html_response(200) |> AwareRentalWeb.HeadTags.read()

    description =
      "Pokaż swoje magazyny i hale na mapie AwareRental. Zapytania od najemców trafiają prosto do Twojego działu najmu, bez pośrednika."

    assert tags == %{
             title: "Dla właścicieli magazynów · AwareRental",
             description: description,
             canonical: AwareRentalWeb.Endpoint.url() <> "/dla-wlascicieli",
             robots: nil,
             open_graph: %{
               "og:title" => "Dla właścicieli magazynów",
               "og:description" => description,
               "og:url" => AwareRentalWeb.Endpoint.url() <> "/dla-wlascicieli",
               "og:site_name" => "AwareRental",
               "og:type" => "website",
               "og:locale" => "pl_PL"
             },
             twitter_card: "summary"
           }
  end

  defp registration_form(view, overrides) do
    form(view, "#owner-registration-form",
      owner_registration:
        Map.merge(
          %{
            company: "Magazyny Nowak Sp. z o.o.",
            name: "Anna Nowak",
            email: unique_user_email(),
            phone: "+48 600 100 200"
          },
          overrides
        )
    )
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
