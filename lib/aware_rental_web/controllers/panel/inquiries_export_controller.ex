defmodule AwareRentalWeb.Panel.InquiriesExportController do
  use AwareRentalWeb, :controller

  import AwareRentalWeb.PropertyComponents, only: [format_date: 1]

  alias AwareRental.CSV
  alias AwareRental.Inquiries
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.MoveIn
  alias AwareRental.Properties
  alias AwareRentalWeb.InquiryFilters

  @batch_size 500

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
    filters = InquiryFilters.from_query(params, property_ids)

    conn =
      conn
      |> put_resp_content_type("text/csv")
      |> put_resp_header(
        "content-disposition",
        ~s(attachment; filename="zapytania-#{Date.to_iso8601(Date.utc_today())}.csv")
      )
      |> send_chunked(200)

    case chunk(conn, CSV.encode([@header])) do
      {:ok, conn} -> send_batches(conn, %{scope: scope, filters: filters, after: nil})
      {:error, _reason} -> conn
    end
  end

  defp send_batches(conn, %{scope: scope, filters: filters, after: after_row} = position) do
    batch =
      Inquiries.list_owner_inquiries(scope, filters, %{limit: @batch_size, after: after_row})

    send_batch(conn, batch, position)
  end

  defp send_batch(conn, [], _position), do: conn

  defp send_batch(conn, batch, position) do
    case chunk(conn, batch |> Enum.map(&inquiry_row/1) |> CSV.encode_rows()) do
      {:ok, conn} when length(batch) == @batch_size ->
        send_batches(conn, %{position | after: List.last(batch)})

      {:ok, conn} ->
        conn

      {:error, _reason} ->
        conn
    end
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
