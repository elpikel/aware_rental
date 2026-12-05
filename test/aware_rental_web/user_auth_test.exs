defmodule AwareRentalWeb.UserAuthTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures

  alias AwareRental.Accounts
  alias AwareRental.Accounts.Scope
  alias AwareRentalWeb.UserAuth
  alias Phoenix.LiveView

  test "signing in stores a session token and lands on the Owner panel", %{conn: conn} do
    user = user_fixture()

    conn = conn |> session_conn() |> UserAuth.log_in_user(user)

    token = get_session(conn, :user_token)
    assert get_session(conn, :live_socket_id) == "users_sessions:#{Base.url_encode64(token)}"
    assert redirected_to(conn) == "/panel"
    assert %{user: %{id: user_id}} = Accounts.get_user_by_session_token(token)
    assert user_id == user.id
  end

  test "signing in clears what the session held before", %{conn: conn} do
    user = user_fixture()

    conn =
      conn
      |> session_conn()
      |> put_session(:to_be_removed, "value")
      |> UserAuth.log_in_user(user)

    assert get_session(conn, :to_be_removed) == nil
  end

  test "signing out deletes the session token and goes to the home page", %{conn: conn} do
    user = user_fixture()
    token = Accounts.generate_user_session_token(user)

    conn =
      conn
      |> session_conn()
      |> put_session(:user_token, token)
      |> UserAuth.log_out_user()

    assert get_session(conn, :user_token) == nil
    assert redirected_to(conn) == "/"
    assert Accounts.get_user_by_session_token(token) == nil
  end

  test "signing out disconnects the session's live views", %{conn: conn} do
    live_socket_id = "users_sessions:abcdef-token"
    AwareRentalWeb.Endpoint.subscribe(live_socket_id)

    conn
    |> session_conn()
    |> put_session(:live_socket_id, live_socket_id)
    |> UserAuth.log_out_user()

    assert_receive %Phoenix.Socket.Broadcast{event: "disconnect", topic: ^live_socket_id}
  end

  test "signing out without a session still goes to the home page", %{conn: conn} do
    conn = conn |> session_conn() |> UserAuth.log_out_user()

    assert get_session(conn, :user_token) == nil
    assert redirected_to(conn) == "/"
  end

  test "the current scope is read from the session token with the user's Owner", %{conn: conn} do
    user = user_fixture()
    token = Accounts.generate_user_session_token(user)

    conn =
      conn
      |> session_conn()
      |> put_session(:user_token, token)
      |> UserAuth.fetch_current_scope_for_user([])

    assert %Scope{user: %{id: user_id}, owner: %{id: owner_id}} = conn.assigns.current_scope
    assert user_id == user.id
    assert owner_id == user.owner_id
    assert get_session(conn, :user_token) == token
  end

  test "without a session token the current scope is empty", %{conn: conn} do
    user_fixture() |> Accounts.generate_user_session_token()

    conn = conn |> session_conn() |> UserAuth.fetch_current_scope_for_user([])

    assert conn.assigns.current_scope == nil
  end

  test "a session of a user whose approval was withdrawn gives an empty scope", %{conn: conn} do
    user = user_fixture()
    token = Accounts.generate_user_session_token(user)
    user |> Ecto.Changeset.change(approved_at: nil) |> AwareRental.Repo.update!()

    conn =
      conn
      |> session_conn()
      |> put_session(:user_token, token)
      |> UserAuth.fetch_current_scope_for_user([])

    assert conn.assigns.current_scope == nil
  end

  test "a session token older than seven days is reissued", %{conn: conn} do
    user = user_fixture()
    token = Accounts.generate_user_session_token(user)
    age_user_tokens(user, 8 * 24)

    conn =
      conn
      |> session_conn()
      |> put_session(:user_token, token)
      |> UserAuth.fetch_current_scope_for_user([])

    new_token = get_session(conn, :user_token)
    assert conn.assigns.current_scope.user.id == user.id
    assert is_binary(new_token)
    assert new_token != token
  end

  test "mounting a live view assigns the scope of a valid session token" do
    user = user_fixture()
    token = Accounts.generate_user_session_token(user)

    {:cont, socket} =
      UserAuth.on_mount(:mount_current_scope, %{}, %{"user_token" => token}, %LiveView.Socket{})

    assert socket.assigns.current_scope.user.id == user.id
    assert socket.assigns.current_scope.owner.id == user.owner_id
  end

  test "mounting a live view without a valid session token assigns an empty scope" do
    for session <- [%{}, %{"user_token" => "invalid_token"}, %{"user_token" => %{"x" => 1}}] do
      {:cont, socket} =
        UserAuth.on_mount(:mount_current_scope, %{}, session, %LiveView.Socket{})

      assert socket.assigns.current_scope == nil
    end
  end

  test "a live view that requires sign-in continues for a signed-in user" do
    user = user_fixture()
    token = Accounts.generate_user_session_token(user)

    assert {:cont, socket} =
             UserAuth.on_mount(
               :require_authenticated,
               %{},
               %{"user_token" => token},
               %LiveView.Socket{}
             )

    assert socket.assigns.current_scope.user.id == user.id
  end

  test "a live view that requires sign-in sends a visitor to the sign-in page" do
    socket = %LiveView.Socket{
      endpoint: AwareRentalWeb.Endpoint,
      assigns: %{__changed__: %{}, flash: %{}}
    }

    assert {:halt, socket} = UserAuth.on_mount(:require_authenticated, %{}, %{}, socket)

    assert socket.redirected == {:redirect, %{to: "/logowanie", status: 302}}
    assert socket.assigns.flash == %{"error" => "Zaloguj się, żeby otworzyć panel."}
  end

  test "the sign-in plug sends a visitor to the sign-in page and remembers the page", %{
    conn: conn
  } do
    conn =
      %{session_conn(conn) | path_info: ["panel"], query_string: ""}
      |> assign(:current_scope, nil)
      |> fetch_flash()
      |> UserAuth.require_authenticated_user([])

    assert conn.halted
    assert redirected_to(conn) == "/logowanie"
    assert Phoenix.Flash.get(conn.assigns.flash, :error) == "Zaloguj się, żeby otworzyć panel."
    assert get_session(conn, :user_return_to) == "/panel"
  end

  test "the sign-in plug lets a signed-in user through", %{conn: conn} do
    user = user_fixture()

    conn =
      conn
      |> session_conn()
      |> assign(:current_scope, Scope.for_user(user))
      |> UserAuth.require_authenticated_user([])

    refute conn.halted
    assert conn.status == nil
  end

  test "disconnecting sessions broadcasts to each session's live views" do
    for token <- ["token1", "token2"] do
      AwareRentalWeb.Endpoint.subscribe("users_sessions:#{Base.url_encode64(token)}")
    end

    UserAuth.disconnect_sessions(["token1", "token2"])

    assert_receive %Phoenix.Socket.Broadcast{
      event: "disconnect",
      topic: "users_sessions:dG9rZW4x"
    }

    assert_receive %Phoenix.Socket.Broadcast{
      event: "disconnect",
      topic: "users_sessions:dG9rZW4y"
    }
  end

  defp session_conn(conn) do
    conn
    |> Map.replace!(:secret_key_base, AwareRentalWeb.Endpoint.config(:secret_key_base))
    |> init_test_session(%{})
    |> assign(:current_scope, nil)
  end
end
