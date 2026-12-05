defmodule AwareRentalWeb.ErrorJSONTest do
  use AwareRentalWeb.ConnCase, async: true

  alias AwareRentalWeb.ErrorJSON

  test "errors render in the API's shape with a code taken from the status" do
    assert ErrorJSON.render("404.json", %{}) ==
             %{error: %{code: "not_found", message: "Not Found"}}

    assert ErrorJSON.render("413.json", %{}) ==
             %{error: %{code: "request_entity_too_large", message: "Request Entity Too Large"}}

    assert ErrorJSON.render("415.json", %{}) ==
             %{error: %{code: "unsupported_media_type", message: "Unsupported Media Type"}}

    assert ErrorJSON.render("500.json", %{}) ==
             %{error: %{code: "internal_server_error", message: "Internal Server Error"}}
  end

  test "an unknown API path answers 404 in JSON whatever the client accepts", %{conn: conn} do
    conn = get(conn, "/api/v1/nothing-here")

    assert json_response(conn, 404) ==
             %{"error" => %{"code" => "not_found", "message" => "Not Found"}}
  end

  test "malformed JSON sent to the API answers 400 in JSON", %{conn: conn} do
    assert {400, _headers, body} =
             assert_error_sent(400, fn ->
               conn
               |> put_req_header("content-type", "application/json")
               |> post("/api/v1/units", "{not json")
             end)

    assert Jason.decode!(body) ==
             %{"error" => %{"code" => "bad_request", "message" => "Bad Request"}}
  end
end
