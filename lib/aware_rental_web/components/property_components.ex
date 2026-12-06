defmodule AwareRentalWeb.PropertyComponents do
  @moduledoc false
  use Phoenix.Component

  use AwareRentalWeb, :verified_routes

  alias AwareRental.Measures
  alias AwareRental.Properties.Filter
  alias AwareRental.Properties.Photo
  alias AwareRental.Properties.Property
  alias AwareRental.Storage

  attr :status, :atom, required: true

  def status_pill(assigns) do
    ~H"""
    <span
      data-role="status"
      class={[
        "inline-block rounded-full px-2.5 py-0.5 text-xs font-semibold",
        status_classes(@status)
      ]}
    >
      {status_label(@status)}
    </span>
    """
  end

  attr :property, Property, required: true
  attr :id, :string, default: nil
  attr :alt, :string, default: nil, doc: "defaults to the Property name and zdjęcie główne"
  attr :class, :any, default: nil
  attr :rest, :global, include: ~w(loading width height fetchpriority)

  def main_photo_image(assigns) do
    assigns = assign(assigns, :photo, main_photo(assigns.property))

    ~H"""
    <img
      :if={@photo}
      id={@id}
      src={Storage.url(@photo.storage_key)}
      alt={@alt || "#{@property.name}: zdjęcie główne"}
      class={@class}
      {@rest}
    />
    """
  end

  def property_path(%Property{} = property, query \\ %{}) when is_map(query),
    do: ~p"/nieruchomosci/#{Property.slug(property)}?#{query}"

  def main_photo(%Property{photos: [%Photo{} = photo | _photos]}), do: photo
  def main_photo(%Property{}), do: nil

  def status_label(:available), do: "Dostępne od zaraz"
  def status_label(:under_construction), do: "W budowie"
  def status_label(:planned), do: "Planowane"

  def min_lease_label(:months_12), do: "12 miesięcy"
  def min_lease_label(:years_3), do: "3 lata"
  def min_lease_label(:years_5), do: "5 lat"

  def format_area(nil), do: "Na zapytanie"

  def format_area(square_metres) when is_integer(square_metres),
    do: Measures.square_metres(square_metres)

  def format_date(%Date{} = date), do: Calendar.strftime(date, "%d.%m.%Y")

  def format_month(%Date{} = date), do: Calendar.strftime(date, "%m.%Y")

  def push_map_points(socket, %{filter: %Filter{} = filter, bounding_box: bounding_box} = view) do
    Phoenix.LiveView.push_event(socket, "points_changed", %{
      url: points_path(filter),
      points: nil,
      bbox: bbox(bounding_box),
      selected: Map.get_lazy(view, :selected_point, fn -> map_point_or_nil(view.selected) end),
      refit: view.refit
    })
  end

  def push_map_points(socket, %{property: %Property{} = property}) do
    point = map_point(property)

    Phoenix.LiveView.push_event(socket, "points_changed", %{
      url: nil,
      points: [point],
      bbox: [point.lng, point.lat, point.lng, point.lat],
      selected: point
    })
  end

  def points_path(%Filter{} = filter) do
    query =
      %{filter | sort: %Filter{}.sort}
      |> Filter.to_params()
      |> Enum.sort()

    ~p"/mapa/punkty.json?#{query}"
  end

  def map_point(%Property{} = property) do
    %{
      id: property.id,
      name: property.name,
      status: property.status,
      lat: property.latitude,
      lng: property.longitude
    }
  end

  defp map_point_or_nil(nil), do: nil
  defp map_point_or_nil(%Property{} = property), do: map_point(property)

  defp bbox(nil), do: nil
  defp bbox(%{west: west, south: south, east: east, north: north}), do: [west, south, east, north]

  defp status_classes(:available), do: "bg-status-available-bg text-status-available-text"

  defp status_classes(:under_construction),
    do: "bg-hatched border border-status-construction-border text-ink"

  defp status_classes(:planned),
    do: "bg-status-planned-bg border border-dashed border-status-planned-border text-ink"
end
