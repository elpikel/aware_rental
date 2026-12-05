defmodule AwareRentalWeb.UserLive.SetPasswordTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import Phoenix.LiveViewTest

  alias AwareRental.Accounts

  @new_password "nowe hasło właściciela"
  @invalid_link_page %{
    title: "Ten link jest nieprawidłowy lub wygasł.",
    new_link_text: "Wyślij nowy link",
    new_link_href: "/haslo/nowe",
    form_shown: false
  }

  test "a valid link shows the set-password form", %{conn: conn} do
    token = user_fixture() |> set_password_token_fixture()

    {:ok, view, _html} = live(conn, ~p"/haslo/#{token}")

    assert text(view, "#set-password h1") == "Ustaw hasło"
    assert texts(view, "#set-password-form label") == ["Nowe hasło", "Powtórz hasło"]
    assert attribute(view, "#user_password", "type") == "password"
    assert attribute(view, "#user_password_confirmation", "type") == "password"
    assert text(view, "#set-password-submit") == "Ustaw hasło"
  end

  test "setting a password stores it, ends the link and sends the Owner to sign in", %{
    conn: conn
  } do
    user = user_fixture()
    token = set_password_token_fixture(user)
    {:ok, view, _html} = live(conn, ~p"/haslo/#{token}")

    {:ok, login_view, _html} =
      view
      |> submit_passwords(@new_password, @new_password)
      |> follow_redirect(conn, ~p"/logowanie")

    assert text(login_view, "#flash-info") == "Hasło ustawione. Zaloguj się."
    assert %{id: user_id} = Accounts.get_user_by_email_and_password(user.email, @new_password)
    assert user_id == user.id
    assert Accounts.get_user_by_set_password_token(token) == nil
  end

  test "after setting a password the Owner can sign in with it", %{conn: conn} do
    user = user_fixture()
    token = set_password_token_fixture(user)
    {:ok, view, _html} = live(conn, ~p"/haslo/#{token}")
    submit_passwords(view, @new_password, @new_password)

    conn =
      post(build_conn(), ~p"/logowanie", %{
        "user" => %{"email" => user.email, "password" => @new_password}
      })

    assert redirected_to(conn) == "/panel"
  end

  test "setting a password signs out every session of that user", %{conn: conn} do
    user = user_fixture()
    session_token = Accounts.generate_user_session_token(user)
    token = set_password_token_fixture(user)
    {:ok, view, _html} = live(conn, ~p"/haslo/#{token}")

    submit_passwords(view, @new_password, @new_password)

    assert Accounts.get_user_by_session_token(session_token) == nil
    assert user_token_count(user) == 0
  end

  test "a used link is no longer valid", %{conn: conn} do
    token = user_fixture() |> set_password_token_fixture()
    {:ok, view, _html} = live(conn, ~p"/haslo/#{token}")
    submit_passwords(view, @new_password, @new_password)

    {:ok, view, _html} = live(build_conn(), ~p"/haslo/#{token}")

    assert invalid_link_page(view) == @invalid_link_page
  end

  test "a link used in another tab cannot set the password again", %{conn: conn} do
    user = user_fixture()
    token = set_password_token_fixture(user)
    {:ok, first_tab, _html} = live(conn, ~p"/haslo/#{token}")
    {:ok, second_tab, _html} = live(build_conn(), ~p"/haslo/#{token}")
    submit_passwords(first_tab, @new_password, @new_password)

    submit_passwords(second_tab, "jeszcze inne hasło", "jeszcze inne hasło")

    assert invalid_link_page(second_tab) == @invalid_link_page
    assert Accounts.get_user_by_email_and_password(user.email, "jeszcze inne hasło") == nil
  end

  test "an expired link says it is not valid and offers a new one", %{conn: conn} do
    user = user_fixture()
    token = set_password_token_fixture(user)
    age_user_tokens(user, 25)

    {:ok, view, _html} = live(conn, ~p"/haslo/#{token}")

    assert invalid_link_page(view) == @invalid_link_page
  end

  test "a made-up link says it is not valid", %{conn: conn} do
    for token <- ["zmyslony-token", Base.url_encode64("x", padding: false), "%%%"] do
      {:ok, view, _html} = live(conn, "/haslo/" <> URI.encode_www_form(token))

      assert invalid_link_page(view) == @invalid_link_page
    end
  end

  test "a too short password shows an error and stores nothing", %{conn: conn} do
    user = user_fixture()
    token = set_password_token_fixture(user)
    {:ok, view, _html} = live(conn, ~p"/haslo/#{token}")

    submit_passwords(view, "krótkie", "krótkie")

    assert text(view, "#user_password-error") == "Hasło musi mieć co najmniej 12 znaków"
    assert %{} = Accounts.get_user_by_email_and_password(user.email, valid_user_password())
    assert %{} = Accounts.get_user_by_set_password_token(token)
  end

  test "a mismatched confirmation shows an error and stores nothing", %{conn: conn} do
    user = user_fixture()
    token = set_password_token_fixture(user)
    {:ok, view, _html} = live(conn, ~p"/haslo/#{token}")

    submit_passwords(view, @new_password, "inne hasło właściciela")

    assert text(view, "#user_password_confirmation-error") == "Hasła się nie zgadzają"
    assert %{} = Accounts.get_user_by_email_and_password(user.email, valid_user_password())
  end

  test "typing a too short password shows the error before sending", %{conn: conn} do
    token = user_fixture() |> set_password_token_fixture()
    {:ok, view, _html} = live(conn, ~p"/haslo/#{token}")

    view
    |> form("#set-password-form", user: %{password: "krótkie", password_confirmation: ""})
    |> render_change()

    assert text(view, "#user_password-error") == "Hasło musi mieć co najmniej 12 znaków"
  end

  test "hostile set-password payloads do not crash the page", %{conn: conn} do
    user = user_fixture()
    token = set_password_token_fixture(user)
    {:ok, view, _html} = live(conn, ~p"/haslo/#{token}")

    render_change(view, "validate", %{})
    render_change(view, "validate", %{"user" => "x"})
    render_submit(view, "save", %{"user" => %{"password" => %{"x" => "y"}}})
    render_submit(view, "save", %{"user" => ["x"]})

    assert has_element?(view, "#set-password-form")
    assert %{} = Accounts.get_user_by_email_and_password(user.email, valid_user_password())
  end

  test "the set-password page is marked noindex for search engines", %{conn: conn} do
    token = user_fixture() |> set_password_token_fixture()

    tags = conn |> get("/haslo/#{token}") |> html_response(200) |> AwareRentalWeb.HeadTags.read()

    assert tags.robots == "noindex, nofollow"
    assert tags.canonical == nil
  end

  defp submit_passwords(view, password, confirmation) do
    view
    |> form("#set-password-form",
      user: %{password: password, password_confirmation: confirmation}
    )
    |> render_submit()
  end

  defp invalid_link_page(view) do
    %{
      title: text(view, "#invalid-link h1"),
      new_link_text: text(view, "#request-new-link"),
      new_link_href: attribute(view, "#request-new-link", "href"),
      form_shown: has_element?(view, "#set-password-form")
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
