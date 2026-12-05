defmodule AwareRentalWeb.UserAuth do
  @moduledoc false
  use AwareRentalWeb, :verified_routes

  import Phoenix.Controller
  import Plug.Conn

  alias AwareRental.Accounts
  alias AwareRental.Accounts.Scope

  @session_reissue_age_in_days 7
  @sign_in_required_message "Zaloguj się, żeby otworzyć panel."

  def signed_in_path, do: ~p"/panel"

  def log_in_user(conn, user) do
    user_return_to = get_session(conn, :user_return_to)

    conn
    |> create_or_extend_session(user)
    |> delete_session(:user_return_to)
    |> redirect(to: user_return_to || signed_in_path())
  end

  def log_out_user(conn) do
    user_token = get_session(conn, :user_token)
    user_token && Accounts.delete_user_session_token(user_token)

    if live_socket_id = get_session(conn, :live_socket_id) do
      AwareRentalWeb.Endpoint.broadcast(live_socket_id, "disconnect", %{})
    end

    conn
    |> renew_session(nil)
    |> redirect(to: ~p"/")
  end

  def fetch_current_scope_for_user(conn, _options) do
    with token when is_binary(token) <- get_session(conn, :user_token),
         %{user: user, inserted_at: token_inserted_at} <-
           Accounts.get_user_by_session_token(token) do
      conn
      |> assign(:current_scope, Scope.for_user(user))
      |> maybe_reissue_user_session_token(user, token_inserted_at)
    else
      _no_session -> assign(conn, :current_scope, nil)
    end
  end

  def require_authenticated_user(conn, _options) do
    if signed_in?(conn.assigns.current_scope) do
      conn
    else
      conn
      |> put_flash(:error, @sign_in_required_message)
      |> maybe_store_return_to()
      |> redirect(to: ~p"/logowanie")
      |> halt()
    end
  end

  def disconnect_sessions(tokens) when is_list(tokens) do
    Enum.each(tokens, fn token ->
      AwareRentalWeb.Endpoint.broadcast(user_session_topic(token), "disconnect", %{})
    end)
  end

  def on_mount(:mount_current_scope, _params, session, socket) do
    {:cont, mount_current_scope(socket, session)}
  end

  def on_mount(:require_authenticated, _params, session, socket) do
    socket = mount_current_scope(socket, session)

    if signed_in?(socket.assigns.current_scope) do
      {:cont, socket}
    else
      {:halt,
       socket
       |> Phoenix.LiveView.put_flash(:error, @sign_in_required_message)
       |> Phoenix.LiveView.redirect(to: ~p"/logowanie")}
    end
  end

  defp mount_current_scope(socket, session) do
    Phoenix.Component.assign_new(socket, :current_scope, fn ->
      session
      |> Map.get("user_token")
      |> scope_for_session_token()
    end)
  end

  defp scope_for_session_token(token) when is_binary(token) do
    case Accounts.get_user_by_session_token(token) do
      %{user: user} -> Scope.for_user(user)
      nil -> nil
    end
  end

  defp scope_for_session_token(_token), do: nil

  defp signed_in?(%Scope{user: %Accounts.User{}}), do: true
  defp signed_in?(_scope), do: false

  defp maybe_reissue_user_session_token(conn, user, token_inserted_at) do
    token_age = DateTime.diff(DateTime.utc_now(:second), token_inserted_at, :day)

    if token_age >= @session_reissue_age_in_days,
      do: create_or_extend_session(conn, user),
      else: conn
  end

  defp create_or_extend_session(conn, user) do
    token = Accounts.generate_user_session_token(user)

    conn
    |> renew_session(user)
    |> put_token_in_session(token)
  end

  defp renew_session(conn, user) when conn.assigns.current_scope.user.id == user.id, do: conn

  defp renew_session(conn, _user) do
    delete_csrf_token()

    conn
    |> configure_session(renew: true)
    |> clear_session()
  end

  defp put_token_in_session(conn, token) do
    conn
    |> put_session(:user_token, token)
    |> put_session(:live_socket_id, user_session_topic(token))
  end

  defp user_session_topic(token), do: "users_sessions:#{Base.url_encode64(token)}"

  defp maybe_store_return_to(%{method: "GET"} = conn) do
    put_session(conn, :user_return_to, current_path(conn))
  end

  defp maybe_store_return_to(conn), do: conn
end
