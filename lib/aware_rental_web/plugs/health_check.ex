defmodule AwareRentalWeb.Plugs.HealthCheck do
  @moduledoc """
  Answers `GET /up` with `200 ok` in plain text before any session, router or
  LiveView work, for the hosting platform's health check. It does not query the
  database: it says the app is up and serving HTTP. Other requests pass through.
  """
  @behaviour Plug

  import Plug.Conn

  @impl Plug
  def init(options), do: options

  @impl Plug
  def call(%Plug.Conn{method: "GET", path_info: ["up"]} = conn, _options) do
    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(200, "ok")
    |> halt()
  end

  def call(%Plug.Conn{} = conn, _options), do: conn
end
