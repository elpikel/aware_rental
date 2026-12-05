defmodule AwareRentalWeb.Controllers.MapPoints.IndexTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.PropertiesFixtures

  test "the map points are a GeoJSON collection of every published Property with its id, name and status",
       %{conn: conn} do
    first =
      property_fixture(%{
        name: "Alfa Park",
        status: :under_construction,
        latitude: 51.11,
        longitude: 17.03
      })

    second =
      property_fixture(%{name: "Beta Park", status: :planned, latitude: 50.26, longitude: 19.02})

    draft_property_fixture()

    conn = get(conn, ~p"/mapa/punkty.json")

    assert Jason.decode!(response(conn, 200)) == %{
             "type" => "FeatureCollection",
             "features" => [
               %{
                 "type" => "Feature",
                 "geometry" => %{"type" => "Point", "coordinates" => [17.03, 51.11]},
                 "properties" => %{
                   "id" => first.id,
                   "name" => "Alfa Park",
                   "status" => "under_construction"
                 }
               },
               %{
                 "type" => "Feature",
                 "geometry" => %{"type" => "Point", "coordinates" => [19.02, 50.26]},
                 "properties" => %{
                   "id" => second.id,
                   "name" => "Beta Park",
                   "status" => "planned"
                 }
               }
             ]
           }

    assert get_resp_header(conn, "content-type") == ["application/geo+json; charset=utf-8"]
  end

  test "the map points honour the Search filters", %{conn: conn} do
    match = property_fixture(%{voivodeship: :mazowieckie, heating: true})
    property_fixture(%{voivodeship: :mazowieckie, heating: false})
    property_fixture(%{voivodeship: :slaskie, heating: true})

    conn = get(conn, "/mapa/punkty.json?woj=mazowieckie&ogrzewanie=true&sort=rent")

    assert conn |> response(200) |> Jason.decode!() |> feature_ids() == [match.id]
  end

  test "hostile filter values fall back to the defaults", %{conn: conn} do
    first = property_fixture()
    second = property_fixture()

    conn = get(conn, "/mapa/punkty.json?woj=nope&pow[]=x&czynsz=maybe&termin=%00")

    assert conn |> response(200) |> Jason.decode!() |> feature_ids() == [first.id, second.id]
  end

  test "the map points are cacheable for a minute, carry a weak entity tag so they can be compressed, and are not indexed",
       %{conn: conn} do
    property_fixture()

    conn = get(conn, ~p"/mapa/punkty.json")
    body = response(conn, 200)
    digest = :sha256 |> :crypto.hash(body) |> Base.url_encode64(padding: false)

    assert get_resp_header(conn, "cache-control") == ["public, max-age=60"]
    assert get_resp_header(conn, "etag") == [~s(W/"#{digest}")]
    assert get_resp_header(conn, "x-robots-tag") == ["noindex"]
  end

  test "asking again with the weak or the strong form of the entity tag, or with any tag, answers 304 with no body",
       %{conn: conn} do
    property_fixture()

    [etag] = conn |> get(~p"/mapa/punkty.json") |> get_resp_header("etag")
    "W/" <> strong_etag = etag

    for requested <- [etag, strong_etag, ~s("other", #{etag}), "*"] do
      not_modified =
        build_conn()
        |> put_req_header("if-none-match", requested)
        |> get(~p"/mapa/punkty.json")

      assert response(not_modified, 304) == ""
      assert get_resp_header(not_modified, "etag") == [etag]
    end

    stale =
      build_conn() |> put_req_header("if-none-match", ~s("other")) |> get(~p"/mapa/punkty.json")

    assert stale |> response(200) |> Jason.decode!() |> feature_ids() |> length() == 1
  end

  test "the map points need no session or sign-in", %{conn: conn} do
    conn = get(conn, ~p"/mapa/punkty.json")

    assert Jason.decode!(response(conn, 200)) == %{
             "type" => "FeatureCollection",
             "features" => []
           }

    assert get_resp_header(conn, "set-cookie") == []
  end

  defp feature_ids(collection),
    do: Enum.map(collection["features"], & &1["properties"]["id"])
end
