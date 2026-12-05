defmodule AwareRentalWeb.Controllers.UserSession.CreateTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures

  alias AwareRental.Accounts

  @rejected %{
    redirected_to: "/logowanie",
    error: "Nieprawidłowy e-mail lub hasło.",
    session_token: nil
  }

  test "an approved Owner with the right email and password lands on the Owner panel", %{
    conn: conn
  } do
    user = user_fixture()

    conn = post(conn, ~p"/logowanie", sign_in_params(user.email, valid_user_password()))

    assert redirected_to(conn) == "/panel"
    assert %{user: %{id: user_id}} = conn |> get_session(:user_token) |> session_user()
    assert user_id == user.id
  end

  test "a wrong password signs nobody in and shows the wrong-details message", %{conn: conn} do
    user = user_fixture()

    conn = post(conn, ~p"/logowanie", sign_in_params(user.email, "złe hasło 12345"))

    assert sign_in_outcome(conn) == @rejected
  end

  test "an unknown email signs nobody in and shows the same message as a wrong password", %{
    conn: conn
  } do
    conn = post(conn, ~p"/logowanie", sign_in_params("nikt@firma.pl", valid_user_password()))

    assert sign_in_outcome(conn) == @rejected
  end

  test "an unapproved account signs nobody in and shows the same message", %{conn: conn} do
    user = unapproved_user_fixture()

    conn = post(conn, ~p"/logowanie", sign_in_params(user.email, valid_user_password()))

    assert sign_in_outcome(conn) == @rejected
  end

  test "a failed sign-in remembers the email for the form, cut to the email length limit", %{
    conn: conn
  } do
    long_email = String.duplicate("a", 300) <> "@firma.pl"

    conn = post(conn, ~p"/logowanie", sign_in_params(long_email, "złe hasło 12345"))

    assert Phoenix.Flash.get(conn.assigns.flash, :email) == String.slice(long_email, 0, 160)
  end

  test "hostile sign-in payloads sign nobody in and do not crash", %{conn: conn} do
    for params <- [
          %{},
          %{"user" => "anna@firma.pl"},
          %{"user" => %{"email" => ["anna@firma.pl"], "password" => "x"}},
          %{"user" => %{"email" => "anna@firma.pl", "password" => %{"x" => "y"}}},
          %{"user" => %{"email" => "anna@firma.pl"}}
        ] do
      conn = post(conn, ~p"/logowanie", params)

      assert sign_in_outcome(conn) == @rejected
    end
  end

  defp sign_in_params(email, password),
    do: %{"user" => %{"email" => email, "password" => password}}

  defp session_user(nil), do: nil
  defp session_user(token), do: Accounts.get_user_by_session_token(token)

  defp sign_in_outcome(conn) do
    %{
      redirected_to: redirected_to(conn),
      error: Phoenix.Flash.get(conn.assigns.flash, :error),
      session_token: get_session(conn, :user_token)
    }
  end
end
