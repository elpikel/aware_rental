defmodule AwareRentalWeb.Controllers.Robots.ShowTest do
  use AwareRentalWeb.ConnCase, async: true

  test "robots.txt allows the public pages, keeps crawlers out of the panel, sign-in, password pages and API, and names the sitemap",
       %{conn: conn} do
    conn = get(conn, "/robots.txt")

    assert response(conn, 200) == """
           User-agent: *
           Disallow: /panel
           Disallow: /logowanie
           Disallow: /haslo
           Disallow: /api
           Allow: /

           Sitemap: #{AwareRentalWeb.Endpoint.url()}/sitemap.xml
           """

    assert get_resp_header(conn, "content-type") == ["text/plain; charset=utf-8"]
  end
end
