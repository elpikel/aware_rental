defmodule AwareRentalWeb.Panel.ImportTemplateController do
  use AwareRentalWeb, :controller

  alias AwareRental.CSV
  alias AwareRental.Imports.Columns

  @example_property "Przykład: Park Testowy (usuń ten wiersz)"
  @example_rows [
    [@example_property, "A1", "2380", "Dostępne", "", "", "4,50"],
    [@example_property, "A2", "1200", "Wynajęte", "Firma Logistyczna sp. z o.o.", "03.2029", ""]
  ]

  def show(conn, _params) do
    conn
    |> put_resp_content_type("text/csv")
    |> put_resp_header("content-disposition", ~s(attachment; filename="szablon-importu.csv"))
    |> send_resp(200, CSV.encode([Columns.template_header() | @example_rows]))
  end
end
