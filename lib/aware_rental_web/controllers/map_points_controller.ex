defmodule AwareRentalWeb.MapPointsController do
  @moduledoc """
  Every Property matching the Search filters as GeoJSON points, fetched by the
  Search map. Cacheable for a minute and answered with 304 when unchanged. The entity tag
  is weak because Bandit compresses no response that carries a strong one.
  """
  use AwareRentalWeb, :controller

  alias AwareRental.Properties
  alias AwareRental.Properties.Filter

  def index(conn, params) do
    body =
      params
      |> Filter.new()
      |> Properties.list_map_points()
      |> feature_collection()
      |> Jason.encode!()

    etag = entity_tag(body)

    conn
    |> put_resp_header("cache-control", "public, max-age=60")
    |> put_resp_header("etag", etag)
    |> send_points(%{body: body, etag: etag})
  end

  defp send_points(conn, %{body: body, etag: etag}) do
    requested = requested_entity_tags(conn)

    if "*" in requested or opaque_tag(etag) in requested do
      send_resp(conn, 304, "")
    else
      conn
      |> put_resp_content_type("application/geo+json")
      |> send_resp(200, body)
    end
  end

  defp feature_collection(points) do
    %{type: "FeatureCollection", features: Enum.map(points, &feature/1)}
  end

  defp feature(point) do
    %{
      type: "Feature",
      geometry: %{type: "Point", coordinates: [point.longitude, point.latitude]},
      properties: %{id: point.id, name: point.name, status: point.status}
    }
  end

  defp entity_tag(body) do
    digest = :sha256 |> :crypto.hash(body) |> Base.url_encode64(padding: false)
    ~s(W/"#{digest}")
  end

  defp requested_entity_tags(conn) do
    conn
    |> get_req_header("if-none-match")
    |> Enum.flat_map(&String.split(&1, ","))
    |> Enum.map(&(&1 |> String.trim() |> opaque_tag()))
  end

  defp opaque_tag(entity_tag), do: String.replace_prefix(entity_tag, "W/", "")
end
