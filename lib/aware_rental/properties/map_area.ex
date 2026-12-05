defmodule AwareRental.Properties.MapArea do
  @moduledoc false

  @enforce_keys [:west, :south, :east, :north]
  defstruct @enforce_keys

  @longitude_range %{lowest: -180.0, highest: 180.0}
  @latitude_range %{lowest: -90.0, highest: 90.0}

  def new(%{west: west, south: south, east: east, north: north})
      when is_number(west) and is_number(south) and is_number(east) and is_number(north) do
    area = %__MODULE__{
      west: clamp(west, @longitude_range),
      south: clamp(south, @latitude_range),
      east: clamp(east, @longitude_range),
      north: clamp(north, @latitude_range)
    }

    if area.west < area.east and area.south < area.north, do: area
  end

  def new(_area), do: nil

  defp clamp(value, %{lowest: lowest, highest: highest}) do
    value
    |> max(lowest)
    |> min(highest)
    |> Kernel.*(1.0)
  end
end
