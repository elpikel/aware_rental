defmodule AwareRentalWeb.UserLive.LoginTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import Phoenix.LiveViewTest

  test "the sign-in page shows the Owner sign-in card", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/logowanie")

    assert text(view, "#login h1") == "Logowanie właściciela"

    assert text(view, "#login-subtitle") ==
             "Panel jest dla właścicieli obiektów. Najemcy korzystają z wyszukiwarki bez konta."

    assert texts(view, "#login-form label") == ["E-mail służbowy", "Hasło"]
    assert attribute(view, "#user_email", "type") == "email"
    assert attribute(view, "#user_password", "type") == "password"
    assert text(view, "#login-submit") == "Zaloguj"
    assert page_title(view) == "Logowanie właściciela · AwareRental"
  end

  test "the sign-in form posts to the sign-in address", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/logowanie")

    assert attribute(view, "#login-form", "action") == "/logowanie"
  end

  test "Nie pamiętam hasła links to the password reset page", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/logowanie")

    assert text(view, "#forgot-password-link") == "Nie pamiętam hasła"
    assert attribute(view, "#forgot-password-link", "href") == "/haslo/nowe"
  end

  test "the sign-in card links visitors without an account to the Owner registration form", %{
    conn: conn
  } do
    {:ok, view, _html} = live(conn, ~p"/logowanie")

    assert text(view, "#owner-account-hint") == "Nie masz konta? Załóż konto właściciela"
    assert text(view, "#register-link") == "Załóż konto właściciela"
    assert attribute(view, "#register-link", "href") == "/dla-wlascicieli#rejestracja"
  end

  test "the registration link opens the page for owners", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/logowanie")

    {:ok, for_owners_view, _html} =
      view
      |> element("#register-link")
      |> render_click()
      |> follow_redirect(conn, "/dla-wlascicieli#rejestracja")

    assert has_element?(for_owners_view, "#rejestracja #owner-registration-form")
  end

  test "submitting the form hands the email and password to the sign-in address", %{conn: conn} do
    user = user_fixture()
    {:ok, view, _html} = live(conn, ~p"/logowanie")

    form =
      form(view, "#login-form", user: %{email: user.email, password: valid_user_password()})

    render_submit(form)

    conn = follow_trigger_action(form, conn)

    assert redirected_to(conn) == "/panel"
  end

  test "after a failed sign-in the email is filled in again", %{conn: conn} do
    conn =
      post(conn, ~p"/logowanie", %{
        "user" => %{"email" => "anna@firma.pl", "password" => "złe hasło 12345"}
      })

    {:ok, view, _html} = live(recycle(conn), ~p"/logowanie")

    assert attribute(view, "#user_email", "value") == "anna@firma.pl"
    assert attribute(view, "#user_password", "value") == nil
    assert text(view, "#flash-error") == "Nieprawidłowy e-mail lub hasło."
  end

  test "a signed-in Owner opening the sign-in page is sent to the panel", %{conn: conn} do
    user = user_fixture()

    assert {:error, {:redirect, %{to: "/panel"}}} =
             conn |> log_in_user(user) |> live(~p"/logowanie")
  end

  test "the header of the sign-in page shows the Owner sign-in link", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/logowanie")

    assert attribute(view, "#owner-login-link", "href") == "/logowanie"
    refute has_element?(view, "#panel-link")
    refute has_element?(view, "#logout-link")
  end

  test "the sign-in page is marked noindex for search engines", %{conn: conn} do
    tags = conn |> get(~p"/logowanie") |> html_response(200) |> AwareRentalWeb.HeadTags.read()

    assert tags.robots == "noindex, nofollow"
    assert tags.canonical == nil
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
