defmodule AwareRentalWeb.SearchLiveMapStyleTest do
  use AwareRentalWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  test "the map element carries the configured map style URL", %{conn: conn} do
    original = Application.fetch_env!(:aware_rental, :map_style_url)
    on_exit(fn -> Application.put_env(:aware_rental, :map_style_url, original) end)
    Application.put_env(:aware_rental, :map_style_url, "https://tiles.example.test/styles/light")

    {:ok, view, _html} = live(conn, ~p"/")

    assert view
           |> element("#property-map")
           |> render()
           |> LazyHTML.from_fragment()
           |> LazyHTML.attribute("data-style-url") == ["https://tiles.example.test/styles/light"]
  end
end
