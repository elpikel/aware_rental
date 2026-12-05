defmodule AwareRentalWeb.UserLive.ForgotPasswordTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import Phoenix.LiveViewTest
  import Swoosh.TestAssertions

  @sent_confirmation %{
    title: "Sprawdź skrzynkę",
    message:
      "Jeśli konto z tym adresem istnieje, wysłaliśmy na nie link do ustawienia hasła. Link jest ważny przez 24\u00A0godz.",
    form_shown: false
  }

  test "the password reset page asks for the account's email", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/haslo/nowe")

    assert text(view, "#forgot-password h1") == "Ustaw nowe hasło"

    assert text(view, "#forgot-password-subtitle") ==
             "Podaj e-mail konta. Wyślemy link do ustawienia nowego hasła."

    assert text(view, "#forgot-password-form label") == "E-mail służbowy"
    assert text(view, "#send-reset-link") == "Wyślij link"
    assert text(view, "#back-to-login") == "Wróć do logowania"
    assert attribute(view, "#back-to-login", "href") == "/logowanie"
  end

  test "an approved account gets a set-password link and the page confirms", %{conn: conn} do
    user = user_fixture(%{email: "anna@firma.pl"})
    {:ok, view, _html} = live(conn, ~p"/haslo/nowe")

    send_email(view, user.email)

    assert sent_confirmation(view) == @sent_confirmation
    assert_email_sent(to: [{"", "anna@firma.pl"}], subject: "Ustaw hasło do AwareRental")
  end

  test "the emailed link opens the set-password page", %{conn: conn} do
    user = user_fixture()
    {:ok, view, _html} = live(conn, ~p"/haslo/nowe")

    send_email(view, user.email)

    assert_email_sent(fn email ->
      [link] = Regex.run(~r{http://[^\s]+/haslo/[A-Za-z0-9_-]+}, email.text_body)
      path = URI.parse(link).path

      {:ok, set_password_view, _html} = live(build_conn(), path)

      assert has_element?(set_password_view, "#set-password-form")
    end)
  end

  test "an unknown email gets the same confirmation and no email is sent", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/haslo/nowe")

    send_email(view, "nikt@firma.pl")

    assert sent_confirmation(view) == @sent_confirmation
    refute_email_sent()
  end

  test "an unapproved account gets the same confirmation and no email is sent", %{conn: conn} do
    user = unapproved_user_fixture()
    {:ok, view, _html} = live(conn, ~p"/haslo/nowe")

    send_email(view, user.email)

    assert sent_confirmation(view) == @sent_confirmation
    refute_email_sent()
  end

  test "hostile reset payloads get the same confirmation and send nothing", %{conn: conn} do
    for params <- [%{}, %{"user" => "x"}, %{"user" => %{"email" => ["anna@firma.pl"]}}] do
      {:ok, view, _html} = live(conn, ~p"/haslo/nowe")

      render_submit(view, "send", params)

      assert sent_confirmation(view) == @sent_confirmation
    end

    refute_email_sent()
  end

  test "the password reset page is marked noindex for search engines", %{conn: conn} do
    tags = conn |> get(~p"/haslo/nowe") |> html_response(200) |> AwareRentalWeb.HeadTags.read()

    assert tags.robots == "noindex, nofollow"
    assert tags.canonical == nil
  end

  defp send_email(view, email) do
    view
    |> form("#forgot-password-form", user: %{email: email})
    |> render_submit()
  end

  defp sent_confirmation(view) do
    %{
      title: text(view, "#reset-sent h1"),
      message: text(view, "#reset-sent-subtitle"),
      form_shown: has_element?(view, "#forgot-password-form")
    }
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
end
