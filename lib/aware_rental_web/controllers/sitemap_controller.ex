defmodule AwareRentalWeb.SitemapController do
  @moduledoc """
  The sitemap for search engines: the public pages, the Voivodeship landing
  pages and every published Property's canonical address, newest change first,
  within the sitemap protocol's limit of 50 000 addresses.
  """
  use AwareRentalWeb, :controller

  alias AwareRental.Properties
  alias AwareRental.Voivodeships
  alias AwareRentalWeb.PropertyComponents
  alias AwareRentalWeb.SEO

  @max_urls 50_000

  def show(conn, _params) do
    page_paths =
      [~p"/", ~p"/zapotrzebowanie", ~p"/dla-wlascicieli"] ++
        Enum.map(Voivodeships.slugs(), &~p"/magazyny/#{Voivodeships.path_slug(&1)}")

    property_entries =
      @max_urls
      |> Kernel.-(length(page_paths))
      |> Properties.list_sitemap_entries()
      |> Enum.map(
        &url_entry(PropertyComponents.property_path(&1), DateTime.to_date(&1.updated_at))
      )

    conn
    |> put_resp_content_type("application/xml")
    |> put_resp_header("cache-control", "public, max-age=3600")
    |> send_resp(200, [
      ~s(<?xml version="1.0" encoding="UTF-8"?>\n),
      ~s(<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n),
      Enum.map(page_paths, &url_entry(&1, nil)),
      property_entries,
      "</urlset>\n"
    ])
  end

  defp url_entry(path, nil), do: ["<url><loc>", location(path), "</loc></url>\n"]

  defp url_entry(path, %Date{} = last_modified) do
    [
      "<url><loc>",
      location(path),
      "</loc><lastmod>",
      Date.to_iso8601(last_modified),
      "</lastmod></url>\n"
    ]
  end

  defp location(path) do
    path
    |> SEO.absolute_url()
    |> Phoenix.HTML.html_escape()
    |> Phoenix.HTML.safe_to_string()
  end
end
