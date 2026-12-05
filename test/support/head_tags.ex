defmodule AwareRentalWeb.HeadTags do
  @moduledoc """
  Reads the search and social tags from a page's head in its first,
  server-rendered response, where LiveView's `render/1` does not reach.
  """

  def read(html) when is_binary(html) do
    document = LazyHTML.from_document(html)

    %{
      title: document |> LazyHTML.query("title") |> LazyHTML.text(),
      description: attribute(document, "meta[name='description']", "content"),
      canonical: attribute(document, "link[rel='canonical']", "href"),
      robots: attribute(document, "meta[name='robots']", "content"),
      open_graph:
        document
        |> LazyHTML.query("meta[property^='og:']")
        |> Map.new(
          &{hd(LazyHTML.attribute(&1, "property")), hd(LazyHTML.attribute(&1, "content"))}
        ),
      twitter_card: attribute(document, "meta[name='twitter:card']", "content")
    }
  end

  def json_ld(html) when is_binary(html) do
    html
    |> LazyHTML.from_document()
    |> LazyHTML.query("script[type='application/ld+json']")
    |> Enum.map(&(&1 |> LazyHTML.text() |> Jason.decode!()))
  end

  defp attribute(document, selector, name) do
    case document |> LazyHTML.query(selector) |> LazyHTML.attribute(name) do
      [] -> nil
      [value] -> value
      values -> values
    end
  end
end
