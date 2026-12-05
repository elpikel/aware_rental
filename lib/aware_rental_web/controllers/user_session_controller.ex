defmodule AwareRentalWeb.UserSessionController do
  use AwareRentalWeb, :controller

  alias AwareRental.Accounts
  alias AwareRental.Validations
  alias AwareRentalWeb.UserAuth

  def create(conn, %{"user" => %{"email" => email, "password" => password}})
      when is_binary(email) and is_binary(password) do
    case Accounts.get_user_by_email_and_password(email, password) do
      %Accounts.User{} = user -> UserAuth.log_in_user(conn, user)
      nil -> reject_sign_in(conn, email)
    end
  end

  def create(conn, _params), do: reject_sign_in(conn, "")

  def delete(conn, _params), do: UserAuth.log_out_user(conn)

  defp reject_sign_in(conn, email) do
    conn
    |> put_flash(:error, "Nieprawidłowy e-mail lub hasło.")
    |> put_flash(:email, String.slice(email, 0, Validations.max_email_length()))
    |> redirect(to: ~p"/logowanie")
  end
end
