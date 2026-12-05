defmodule AwareRentalWeb.Plugs.UploadsTest do
  use AwareRentalWeb.ConnCase, async: true

  alias AwareRental.PhotoFixtures
  alias AwareRental.Storage
  alias AwareRentalWeb.Plugs.Uploads

  @tag :tmp_dir
  test "a stored photo is served from the uploads directory with its content type and nosniff",
       %{conn: conn, tmp_dir: tmp_dir} do
    source = PhotoFixtures.jpeg_file_fixture(tmp_dir)
    key = "properties/#{System.unique_integer([:positive])}/photo.jpg"
    :ok = Storage.store(source, key)

    conn = get(conn, Storage.url(key))

    assert conn.status == 200
    assert conn.resp_body == File.read!(source)
    assert get_resp_header(conn, "content-type") == ["image/jpeg"]
    assert get_resp_header(conn, "x-content-type-options") == ["nosniff"]
  end

  @tag :tmp_dir
  test "a stored photo is cached for a year as immutable", %{conn: conn, tmp_dir: tmp_dir} do
    source = PhotoFixtures.jpeg_file_fixture(tmp_dir)
    key = "properties/#{System.unique_integer([:positive])}/photo.jpg"
    :ok = Storage.store(source, key)

    conn = get(conn, Storage.url(key))

    assert get_resp_header(conn, "cache-control") == ["public, max-age=31536000, immutable"]
  end

  test "a request outside /uploads passes through the plug untouched" do
    for path <- ["/", "/nieruchomosci/1", "/uploadsx/photo.jpg", "/panel/uploads/photo.jpg"] do
      conn = Plug.Test.conn(:get, path)

      assert Uploads.call(conn, Uploads.init([])) == conn
    end
  end

  test "a path leaving the uploads directory is refused", %{conn: conn} do
    assert_error_sent 400, fn -> get(conn, "/uploads/properties/%2E%2E/%2E%2E/mix.exs") end
    assert_error_sent 400, fn -> get(conn, "/uploads/..%2F..%2Fmix.exs") end
  end

  test "an unknown upload is not found", %{conn: conn} do
    assert get(conn, "/uploads/properties/1/missing.jpg").status == 404
  end
end
