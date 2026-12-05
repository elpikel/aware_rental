defmodule AwareRentalWeb.Plugs.NoIndex do
  @moduledoc """
  Tells search engines not to index the response, for addresses that are not
  pages, such as the panel's exports and the API.
  """
  @behaviour Plug

  import Plug.Conn

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _opts), do: put_resp_header(conn, "x-robots-tag", "noindex")
end
