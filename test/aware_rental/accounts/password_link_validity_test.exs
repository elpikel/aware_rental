defmodule AwareRental.Accounts.PasswordLinkValidityTest do
  use AwareRentalWeb.ConnCase, async: false

  import AwareRental.AccountsFixtures
  import Phoenix.LiveViewTest

  alias AwareRental.Accounts

  test "the configured link validity sets both the link expiry and the email's wording" do
    use_link_validity_hours(2)
    user = user_fixture()

    {:ok, email} =
      Accounts.deliver_set_password_instructions(user, &"https://example.com/haslo/#{&1}")

    [token] = Regex.run(~r{(?<=/haslo/)[A-Za-z0-9_-]+}, email.text_body)

    assert Accounts.password_link_validity_hours() == 2
    assert email.text_body =~ "Link jest ważny przez 2 godz. i działa tylko raz."
    assert %Accounts.User{} = Accounts.get_user_by_set_password_token(token)

    age_user_tokens(user, 3)

    assert Accounts.get_user_by_set_password_token(token) == nil
  end

  test "the password reset confirmation states the configured link validity", %{conn: conn} do
    use_link_validity_hours(2)
    {:ok, view, _html} = live(conn, ~p"/haslo/nowe")

    view
    |> form("#forgot-password-form", user: %{email: "nikt@firma.pl"})
    |> render_submit()

    assert view |> element("#reset-sent-subtitle") |> render() =~
             "Link jest ważny przez 2 godz."
  end

  defp use_link_validity_hours(hours) do
    original_hours = Application.fetch_env!(:aware_rental, :password_link_validity_hours)
    Application.put_env(:aware_rental, :password_link_validity_hours, hours)

    on_exit(fn ->
      Application.put_env(:aware_rental, :password_link_validity_hours, original_hours)
    end)
  end
end
