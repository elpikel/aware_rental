defmodule AwareRentalWeb.Plugs.CanonicalPropertyPath do
  @moduledoc """
  Sends a Property page opened by its bare id or an outdated slug to its
  current address with a permanent redirect, keeping the query string. An
  unknown, malformed or unpublished id passes on to the page, which answers
  not found.
  """
  @behaviour Plug

  import Plug.Conn

  alias AwareRental.Properties
  alias AwareRental.Properties.Property
  alias AwareRentalWeb.PropertyComponents

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(%Plug.Conn{path_params: %{"slug" => slug}} = conn, _opts) do
    with id when is_integer(id) <- Property.id_from_slug(slug),
         %Property{} = property <- Properties.get_property_for_path(id),
         false <- Property.slug(property) == slug do
      conn
      |> put_resp_header("location", canonical_location(property, conn.query_string))
      |> send_resp(:moved_permanently, "")
      |> halt()
    else
      _canonical_or_unknown -> conn
    end
  end

  def call(conn, _opts), do: conn

  defp canonical_location(property, ""), do: PropertyComponents.property_path(property)

  defp canonical_location(property, query_string),
    do: PropertyComponents.property_path(property) <> "?" <> query_string
end
