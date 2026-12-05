defmodule AwareRental.Properties.MapAreaTest do
  use ExUnit.Case, async: true

  alias AwareRental.Properties.MapArea

  test "a map area is made from four numbers, as floats" do
    assert MapArea.new(%{west: 14, south: 49.5, east: 24, north: 55}) ==
             %MapArea{west: 14.0, south: 49.5, east: 24.0, north: 55.0}
  end

  test "a map area beyond the world is clamped to it" do
    assert MapArea.new(%{west: -1.0e300, south: -400, east: 10 ** 400, north: 95.5}) ==
             %MapArea{west: -180.0, south: -90.0, east: 180.0, north: 90.0}
  end

  test "a map area with its sides swapped, empty, missing, not numbers or not a map is none" do
    for area <- [
          %{west: 24.0, south: 49.5, east: 14.0, north: 55.0},
          %{west: 14.0, south: 55.0, east: 24.0, north: 49.5},
          %{west: 14.0, south: 49.5, east: 14.0, north: 55.0},
          %{west: 200.0, south: 49.5, east: 300.0, north: 55.0},
          %{west: "14", south: 49.5, east: 24.0, north: 55.0},
          %{west: nil, south: 49.5, east: 24.0, north: 55.0},
          %{south: 49.5, east: 24.0, north: 55.0},
          [14.0, 49.5, 24.0, 55.0],
          nil
        ] do
      assert MapArea.new(area) == nil
    end
  end
end
