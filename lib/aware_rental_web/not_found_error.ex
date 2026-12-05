defmodule AwareRentalWeb.NotFoundError do
  @moduledoc """
  Raised for an address whose path names nothing that exists, such as an
  unknown Voivodeship; answered with the 404 page.
  """
  defexception message: "Not found", plug_status: 404
end
