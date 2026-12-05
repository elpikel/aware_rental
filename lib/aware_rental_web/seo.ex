defmodule AwareRentalWeb.SEO do
  @moduledoc """
  A page's search and social metadata: its title, description, canonical
  address, robots rule, Open Graph type and image, and structured data. Each
  page assigns one with `put/2`; the root layout renders it.
  """

  alias AwareRentalWeb.Endpoint

  @site_name "AwareRental"
  @home_title "Magazyny i hale do wynajęcia w Polsce"
  @home_description "Powierzchnie magazynowe i produkcyjne na mapie. Sprawdź dostępność i napisz bezpośrednio do właściciela, bez pośrednika."
  @max_description_length 160
  @ellipsis "…"

  defstruct title: nil,
            description: nil,
            canonical_path: nil,
            robots: :index,
            og_type: "website",
            image_url: nil,
            json_ld: nil

  def site_name, do: @site_name

  def default, do: page(%{title: @home_title, description: @home_description})

  def home(canonical_path, robots) when robots in [:index, :noindex] do
    page(%{
      title: @home_title,
      description: @home_description,
      canonical_path: canonical_path,
      robots: robots
    })
  end

  def on_mount(:noindex, _params, _session, socket),
    do: {:cont, Phoenix.Component.assign(socket, :seo, %__MODULE__{robots: :noindex})}

  def page(%{title: title, description: description} = attrs)
      when is_binary(title) and is_binary(description) do
    struct!(__MODULE__, %{attrs | description: truncate_description(description)})
  end

  def put(socket, %__MODULE__{title: title} = seo) do
    socket
    |> Phoenix.Component.assign(:seo, seo)
    |> Phoenix.Component.assign(:page_title, title)
  end

  def absolute_url(path) when is_binary(path), do: Endpoint.url() <> path

  defp truncate_description(description) when is_binary(description) do
    if String.length(description) <= @max_description_length do
      description
    else
      kept_length = @max_description_length - String.length(@ellipsis)
      kept = String.slice(description, 0, kept_length)

      kept
      |> whole_words(String.at(description, kept_length))
      |> String.trim_trailing()
      |> String.trim_trailing(",")
      |> Kernel.<>(@ellipsis)
    end
  end

  defp whole_words(kept, " "), do: kept

  defp whole_words(kept, _next_character) do
    case String.split(kept, " ") do
      [_single_word] -> kept
      words -> words |> Enum.drop(-1) |> Enum.join(" ")
    end
  end
end
