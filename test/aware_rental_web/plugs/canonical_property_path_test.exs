defmodule AwareRentalWeb.Plugs.CanonicalPropertyPathTest do
  use AwareRentalWeb.ConnCase, async: true

  alias AwareRentalWeb.Plugs.CanonicalPropertyPath

  test "a request without a Property slug passes through untouched", %{conn: conn} do
    conn = %{conn | path_params: %{}}

    assert CanonicalPropertyPath.call(conn, CanonicalPropertyPath.init([])) == conn
  end
end
