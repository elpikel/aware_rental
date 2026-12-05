defmodule AwareRentalWeb.Plugs.HealthCheckTest do
  use AwareRentalWeb.ConnCase, async: true

  test "the health check answers 200 ok in plain text without a session cookie", %{conn: conn} do
    conn = get(conn, "/up")

    assert conn.status == 200
    assert conn.resp_body == "ok"
    assert get_resp_header(conn, "content-type") == ["text/plain; charset=utf-8"]
    assert get_resp_header(conn, "set-cookie") == []
  end

  test "the health check needs no sign-in and no browser headers", %{conn: conn} do
    conn = conn |> put_req_header("accept", "application/json") |> get("/up")

    assert conn.status == 200
  end

  test "other paths are not answered by the health check", %{conn: conn} do
    conn = get(conn, "/up/more")

    assert conn.status == 404
  end
end
