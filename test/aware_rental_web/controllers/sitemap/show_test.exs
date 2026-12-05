defmodule AwareRentalWeb.Controllers.Sitemap.ShowTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.PropertiesFixtures

  alias AwareRental.Repo

  test "the sitemap lists the public pages, the 16 Voivodeship pages and every published Property's address with its last change, newest first",
       %{conn: conn} do
    older = property_fixture(%{name: "Park Łódź & Hala"})
    newer = property_fixture(%{name: "Panattoni Park Pruszków VI"})
    draft_property_fixture(%{name: "Szkic"})
    older |> Ecto.Changeset.change(updated_at: ~U[2026-10-01 08:00:00Z]) |> Repo.update!()
    newer |> Ecto.Changeset.change(updated_at: ~U[2026-11-15 23:30:00Z]) |> Repo.update!()

    conn = get(conn, ~p"/sitemap.xml")
    base = AwareRentalWeb.Endpoint.url()

    voivodeship_entries =
      Enum.map_join(
        ~w(dolnoslaskie kujawsko-pomorskie lubelskie lubuskie lodzkie malopolskie mazowieckie opolskie podkarpackie podlaskie pomorskie slaskie swietokrzyskie warminsko-mazurskie wielkopolskie zachodniopomorskie),
        &"<url><loc>#{base}/magazyny/#{&1}</loc></url>\n"
      )

    assert response(conn, 200) ==
             ~s(<?xml version="1.0" encoding="UTF-8"?>\n) <>
               ~s(<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n) <>
               "<url><loc>#{base}/</loc></url>\n" <>
               "<url><loc>#{base}/zapotrzebowanie</loc></url>\n" <>
               "<url><loc>#{base}/dla-wlascicieli</loc></url>\n" <>
               voivodeship_entries <>
               "<url><loc>#{base}/nieruchomosci/#{newer.id}-panattoni-park-pruszkow-vi</loc><lastmod>2026-11-15</lastmod></url>\n" <>
               "<url><loc>#{base}/nieruchomosci/#{older.id}-park-lodz-hala</loc><lastmod>2026-10-01</lastmod></url>\n" <>
               "</urlset>\n"

    assert get_resp_header(conn, "content-type") == ["application/xml; charset=utf-8"]
    assert get_resp_header(conn, "cache-control") == ["public, max-age=3600"]
  end

  test "without published Properties the sitemap still lists the public and Voivodeship pages", %{
    conn: conn
  } do
    draft_property_fixture()

    body = conn |> get(~p"/sitemap.xml") |> response(200)

    assert length(String.split(body, "<loc>")) - 1 == 19
    refute body =~ "/nieruchomosci/"
  end
end
