defmodule AwareRentalWeb.ErrorHTMLTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.PropertiesFixtures
  import Phoenix.Template, only: [render_to_string: 4]

  alias AwareRental.Properties.Property
  alias AwareRental.Repo

  test "the 404 page is in Polish, links to the search and is not indexed" do
    page =
      AwareRentalWeb.ErrorHTML |> render_to_string("404", "html", []) |> LazyHTML.from_document()

    assert page |> LazyHTML.query("html") |> LazyHTML.attribute("lang") == ["pl"]

    assert page |> LazyHTML.query("meta[name='robots']") |> LazyHTML.attribute("content") == [
             "noindex"
           ]

    assert page |> LazyHTML.query("title") |> LazyHTML.text() ==
             "Nie znaleziono strony · AwareRental"

    assert page |> LazyHTML.query("h1") |> LazyHTML.text() == "Nie znaleziono strony"

    assert page |> LazyHTML.query("#error-message") |> LazyHTML.text() |> String.trim() ==
             "Ta strona nie istnieje albo została usunięta."

    assert page |> LazyHTML.query("#error-search-link") |> LazyHTML.attribute("href") == ["/"]

    assert page |> LazyHTML.query("#error-search-link") |> LazyHTML.text() |> String.trim() ==
             "Szukaj powierzchni"

    assert page |> LazyHTML.query("link[rel='stylesheet']") |> LazyHTML.attribute("href") ==
             ["/assets/css/app.css"]
  end

  test "the 500 page is in Polish, asks to try again and is not indexed" do
    page =
      AwareRentalWeb.ErrorHTML |> render_to_string("500", "html", []) |> LazyHTML.from_document()

    assert page |> LazyHTML.query("meta[name='robots']") |> LazyHTML.attribute("content") == [
             "noindex"
           ]

    assert page |> LazyHTML.query("h1") |> LazyHTML.text() == "Coś poszło nie tak"

    assert page |> LazyHTML.query("#error-message") |> LazyHTML.text() ==
             "Spróbuj ponownie za chwilę."
  end

  test "an unknown address answers 404 with the Polish page", %{conn: conn} do
    page = conn |> get("/nie-ma-takiej-strony") |> html_response(404) |> LazyHTML.from_document()

    assert page |> LazyHTML.query("h1") |> LazyHTML.text() == "Nie znaleziono strony"
    assert page |> LazyHTML.query("#error-search-link") |> LazyHTML.attribute("href") == ["/"]

    assert page |> LazyHTML.query("meta[name='robots']") |> LazyHTML.attribute("content") == [
             "noindex"
           ]
  end

  test "an unknown Property answers 404 with the Polish page", %{conn: conn} do
    property = property_fixture(%{name: "Park Nieistniejący"})
    unknown_id = Repo.aggregate(Property, :max, :id) + 1

    unknown_slug =
      String.replace_prefix(Property.slug(property), "#{property.id}", "#{unknown_id}")

    {_status, _headers, body} =
      assert_error_sent 404, fn -> get(conn, "/nieruchomosci/#{unknown_slug}") end

    assert body |> LazyHTML.from_document() |> LazyHTML.query("h1") |> LazyHTML.text() ==
             "Nie znaleziono strony"
  end
end
