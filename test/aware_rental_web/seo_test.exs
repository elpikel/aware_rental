defmodule AwareRentalWeb.SEOTest do
  use ExUnit.Case, async: true

  alias AwareRentalWeb.SEO

  test "a description of at most 160 characters is kept as it is" do
    description = String.duplicate("a", 159) <> "ą"

    assert SEO.page(%{title: "Tytuł", description: description}).description == description
  end

  test "a longer description is cut after its last whole word and ends with an ellipsis" do
    description = String.duplicate("słowo ", 30)

    assert SEO.page(%{title: "Tytuł", description: description}).description ==
             String.trim_trailing(String.duplicate("słowo ", 26)) <> "…"
  end

  test "a description cut right before a space keeps its last word whole" do
    description = String.duplicate("a", 159) <> " dalej"

    assert SEO.page(%{title: "Tytuł", description: description}).description ==
             String.duplicate("a", 159) <> "…"
  end

  test "a cut description drops a trailing comma before the ellipsis" do
    description = String.duplicate("a", 150) <> ", bbbbbbbbbbbbbbb"

    assert SEO.page(%{title: "Tytuł", description: description}).description ==
             String.duplicate("a", 150) <> "…"
  end

  test "a single word longer than 160 characters is cut to 159 characters and an ellipsis" do
    assert SEO.page(%{title: "Tytuł", description: String.duplicate("a", 200)}).description ==
             String.duplicate("a", 159) <> "…"
  end

  test "absolute addresses are built on the endpoint's configured host" do
    assert SEO.absolute_url("/magazyny/mazowieckie") ==
             "http://localhost:#{AwareRentalWeb.Endpoint.config(:http)[:port]}/magazyny/mazowieckie"
  end
end
