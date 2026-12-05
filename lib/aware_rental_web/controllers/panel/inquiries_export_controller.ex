defmodule AwareRentalWeb.Panel.InquiriesExportController do
  use AwareRentalWeb, :controller

  import AwareRentalWeb.PropertyComponents, only: [format_date: 1]

  alias AwareRental.CSV
  alias AwareRental.Inquiries
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.MoveIn
  alias AwareRental.Properties
  alias AwareRentalWeb.InquiryFilters

  @header [
    "Data",
    "Nieruchomość",
    "Źródło",
    "Status",
    "Powierzchnia m²",
    "Termin",
    "Firma",
    "Osoba",
    "E-mail",
    "E-mail doradcy"
  ]

  def show(conn, params) do
    scope = conn.assigns.current_scope
    property_ids = scope |> Properties.list_owner_offers() |> Enum.map(& &1.id)

    inquiries =
      Inquiries.list_owner_inquiries(scope, InquiryFilters.from_query(params, property_ids))

    conn
    |> put_resp_content_type("text/csv")
    |> put_resp_header(
      "content-disposition",
      ~s(attachment; filename="zapytania-#{Date.to_iso8601(Date.utc_today())}.csv")
    )
    |> send_resp(200, CSV.encode([@header | Enum.map(inquiries, &inquiry_row/1)]))
  end

  defp inquiry_row(%Inquiry{} = inquiry) do
    contact = Inquiry.tenant_contact(inquiry)

    [
      format_date(DateTime.to_date(inquiry.inserted_at)),
      inquiry.property.name,
      Inquiry.source_label(inquiry.kind),
      Inquiry.status_label(inquiry.status),
      inquiry.area_needed_m2,
      MoveIn.label(inquiry.move_in),
      Inquiry.tenant_label(inquiry),
      contact && contact.name,
      contact && contact.email,
      contact && contact.advisor_email
    ]
  end
end
