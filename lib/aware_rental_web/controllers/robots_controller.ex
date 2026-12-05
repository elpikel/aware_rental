defmodule AwareRentalWeb.RobotsController do
  @moduledoc """
  The crawling rules: everything public is allowed, the Owner panel, the
  sign-in and password pages and the API are not, and the sitemap is named.
  """
  use AwareRentalWeb, :controller

  alias AwareRentalWeb.SEO

  def show(conn, _params) do
    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(200, """
    User-agent: *
    Disallow: /panel
    Disallow: /logowanie
    Disallow: /haslo
    Disallow: /api
    Allow: /

    Sitemap: #{SEO.absolute_url(~p"/sitemap.xml")}
    """)
  end
end
