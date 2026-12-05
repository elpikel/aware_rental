defmodule AwareRental.Imports.Columns do
  @moduledoc false

  @fields [:property, :unit_label, :area_m2, :status, :tenant_name, :lease_end, :base_rent]
  @required_fields [:property, :area_m2, :status]
  @labels %{
    property: "Nieruchomość",
    unit_label: "Moduł",
    area_m2: "Powierzchnia m2",
    status: "Status",
    tenant_name: "Najemca",
    lease_end: "Koniec umowy",
    base_rent: "Czynsz bazowy"
  }
  @header_synonyms %{
    "nieruchomosc" => :property,
    "park" => :property,
    "obiekt" => :property,
    "modul" => :unit_label,
    "oznaczenie" => :unit_label,
    "oznaczenie modulu" => :unit_label,
    "nr modulu" => :unit_label,
    "powierzchnia m2" => :area_m2,
    "powierzchnia" => :area_m2,
    "pow" => :area_m2,
    "pow m2" => :area_m2,
    "status" => :status,
    "najemca" => :tenant_name,
    "koniec umowy" => :lease_end,
    "do" => :lease_end,
    "czynsz bazowy" => :base_rent,
    "czynsz" => :base_rent,
    "stawka" => :base_rent
  }
  @letters_without_decomposition %{"ł" => "l", "²" => "2", "³" => "3"}

  def fields, do: @fields

  def required_fields, do: @required_fields

  def label(field) when field in @fields, do: Map.fetch!(@labels, field)

  def template_header, do: Enum.map(@fields, &label/1)

  def field_from_param(param) when is_binary(param),
    do: Enum.find(@fields, &(Atom.to_string(&1) == param))

  def field_from_param(_param), do: nil

  def guess_mapping(header_row) when is_list(header_row) do
    header_row
    |> Enum.with_index()
    |> Enum.map_reduce(MapSet.new(), fn {header, index}, taken ->
      field = Map.get(@header_synonyms, normalise(header))

      if is_nil(field) or MapSet.member?(taken, field),
        do: {{index, nil}, taken},
        else: {{index, field}, MapSet.put(taken, field)}
    end)
    |> elem(0)
    |> Map.new()
  end

  def field_columns(mapping) when is_map(mapping) do
    mapping
    |> Enum.filter(fn {index, field} -> is_integer(index) and field in @fields end)
    |> Enum.sort()
    |> Enum.reduce(%{}, fn {index, field}, columns -> Map.put_new(columns, field, index) end)
  end

  defp normalise(header) when is_binary(header) do
    header
    |> String.downcase()
    |> String.replace(
      Map.keys(@letters_without_decomposition),
      &@letters_without_decomposition[&1]
    )
    |> :unicode.characters_to_nfd_binary()
    |> String.replace(~r/\p{Mn}/u, "")
    |> String.replace(~r/[^a-z0-9]+/u, " ")
    |> String.trim()
  end

  defp normalise(_header), do: ""
end
