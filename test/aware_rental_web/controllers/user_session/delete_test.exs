defmodule AwareRentalWeb.Controllers.UserSession.DeleteTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures

  alias AwareRental.Accounts

  test "signing out ends the session and the panel asks to sign in again", %{conn: conn} do
    user = user_fixture()
    conn = log_in_user(conn, user)
    token = get_session(conn, :user_token)

    conn = delete(conn, ~p"/wyloguj")

    assert redirected_to(conn) == "/"
    assert get_session(conn, :user_token) == nil
    assert Accounts.get_user_by_session_token(token) == nil

    conn = conn |> recycle() |> get(~p"/panel")

    assert redirected_to(conn) == "/logowanie"
  end

  test "signing out without a session goes to the home page", %{conn: conn} do
    conn = delete(conn, ~p"/wyloguj")

    assert redirected_to(conn) == "/"
    assert get_session(conn, :user_token) == nil
  end
end
