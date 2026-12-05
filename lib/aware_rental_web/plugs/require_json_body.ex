defmodule AwareRentalWeb.Plugs.RequireJsonBody do
  @moduledoc false
  @behaviour Plug

  import Phoenix.Controller, only: [json: 2]
  import Plug.Conn

  alias AwareRentalWeb.ErrorJSON

  @methods_with_body ["POST", "PUT", "PATCH"]

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(%Plug.Conn{method: method} = conn, _opts) when method in @methods_with_body do
    case get_req_header(conn, "content-type") do
      [content_type] -> if json?(content_type), do: conn, else: refuse(conn)
      _missing_or_several -> refuse(conn)
    end
  end

  def call(conn, _opts), do: conn

  defp json?(content_type) do
    case Plug.Conn.Utils.media_type(content_type) do
      {:ok, "application", "json", _params} -> true
      _other -> false
    end
  end

  defp refuse(conn) do
    conn
    |> put_status(:unsupported_media_type)
    |> json(ErrorJSON.error("unsupported_media_type", "Send the body as application/json."))
    |> halt()
  end
end
