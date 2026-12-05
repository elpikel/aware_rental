defmodule AwareRentalWeb.Panel.OffersExportController do
  use AwareRentalWeb, :controller

  import AwareRentalWeb.PropertyComponents, only: [status_label: 1]

  alias AwareRental.CSV
  alias AwareRental.Measures
  alias AwareRental.Properties
  alias AwareRental.Properties.Property
  alias AwareRental.Voivodeships

  @header [
    "Nieruchomość",
    "Miejscowość",
    "Województwo",
    "Całkowita m²",
    "Dostępne m²",
    "Czynsz bazowy €/m²",
    "Status"
  ]

  def show(conn, params) do
    status = Property.status_from_param(params["status"])
    offers = Properties.list_owner_offers(conn.assigns.current_scope, status)

    conn
    |> put_resp_content_type("text/csv")
    |> put_resp_header(
      "content-disposition",
      ~s(attachment; filename="oferty-#{Date.to_iso8601(Date.utc_today())}.csv")
    )
    |> send_resp(200, CSV.encode([@header | Enum.map(offers, &offer_row/1)]))
  end

  defp offer_row(%Property{} = offer) do
    [
      offer.name,
      offer.town,
      Voivodeships.name(offer.voivodeship),
      offer.total_area_m2,
      offer.available_area_m2,
      offer.base_rent_eur_m2 && Measures.money(offer.base_rent_eur_m2),
      status_label(offer.status)
    ]
  end
end
