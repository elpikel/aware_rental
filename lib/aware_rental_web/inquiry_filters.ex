defmodule AwareRentalWeb.InquiryFilters do
  @moduledoc false

  alias AwareRental.Inquiries

  def from_query(params, owner_property_ids) when is_map(params) do
    filters =
      Inquiries.filter_from_params(%{
        "status" => params["status"],
        "property_id" => params["nieruchomosc"],
        "kind" => params["zrodlo"]
      })

    if filters.property_id in owner_property_ids,
      do: filters,
      else: %{filters | property_id: nil}
  end

  def to_query(%{status: status, property_id: property_id, kind: kind}) do
    [status: status, nieruchomosc: property_id, zrodlo: kind]
    |> Enum.reject(fn {_key, value} -> is_nil(value) end)
    |> Map.new(fn {key, value} -> {key, to_string(value)} end)
  end
end
