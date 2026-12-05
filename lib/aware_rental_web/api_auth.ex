defmodule AwareRentalWeb.ApiAuth do
  @moduledoc false
  @behaviour Plug

  import Phoenix.Controller, only: [json: 2]
  import Plug.Conn

  alias AwareRental.ApiKeys
  alias AwareRentalWeb.ErrorJSON

  @scheme "bearer "

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _opts) do
    with [authorization] <- get_req_header(conn, "authorization"),
         {:ok, token} <- bearer_token(authorization),
         {:ok, scope} <- ApiKeys.authenticate(token) do
      assign(conn, :current_scope, scope)
    else
      _unauthorized ->
        conn
        |> put_resp_header("www-authenticate", "Bearer")
        |> put_status(:unauthorized)
        |> json(ErrorJSON.error("unauthorized", "Missing or invalid API key."))
        |> halt()
    end
  end

  defp bearer_token(<<scheme::binary-size(byte_size(@scheme)), token::binary>>) do
    if String.downcase(scheme) == @scheme, do: {:ok, String.trim(token)}, else: :error
  end

  defp bearer_token(_authorization), do: :error
end
