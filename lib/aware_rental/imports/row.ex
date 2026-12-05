defmodule AwareRental.Imports.Row do
  @moduledoc false

  alias AwareRental.NumberInput
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit

  @spaces [" ", " ", " "]
  @whole_number ~r/\A[0-9]{1,9}\z/
  @whole_number_with_zero_fraction ~r/\A([0-9]{1,9})[.,]0+\z/
  @month_and_year ~r/\A([0-9]{1,2})[.\/]([0-9]{4})\z/
  @day_month_and_year ~r/\A[0-9]{1,2}[.\/]([0-9]{1,2})[.\/]([0-9]{4})\z/
  @year_and_month ~r/\A([0-9]{4})-([0-9]{1,2})(?:-[0-9]{1,2})?\z/
  @unit_error_codes %{
    area_m2: :invalid_area,
    status: :unknown_status,
    label: :invalid_label,
    tenant_name: :invalid_tenant,
    lease_end: :invalid_lease_end
  }
  @invalid_value_codes %{
    property: :invalid_property,
    unit_label: :invalid_label,
    area_m2: :invalid_area,
    status: :unknown_status,
    tenant_name: :invalid_tenant,
    lease_end: :invalid_lease_end,
    base_rent: :invalid_rent
  }

  def parse(cells, columns) when is_list(cells) and is_map(columns) do
    with :ok <- check_text_cells(cells, columns),
         {:ok, property_name} <- property_name(cells, columns),
         {:ok, area_m2} <- area(cell(cells, columns, :area_m2)),
         {:ok, status} <- status(cell(cells, columns, :status)),
         {:ok, lease_end} <- lease_end(cell(cells, columns, :lease_end)),
         {:ok, base_rent} <- base_rent(cell(cells, columns, :base_rent)) do
      {:ok,
       %{
         property_name: property_name,
         label: cell(cells, columns, :unit_label),
         unit_attrs:
           %{area_m2: area_m2, status: status}
           |> put_when_mapped(columns, :tenant_name, cell(cells, columns, :tenant_name))
           |> put_when_mapped(columns, :lease_end, lease_end),
         base_rent: base_rent
       }}
    end
  end

  def parse(_not_cells, _columns), do: {:error, :invalid_unit}

  def blank?(cells) when is_list(cells),
    do: Enum.all?(cells, &(is_binary(&1) and String.trim(&1) == ""))

  def unit_error_code(field), do: Map.fetch!(@unit_error_codes, field)

  defp check_text_cells(cells, columns) do
    Enum.find_value(columns, :ok, fn {field, index} ->
      case Enum.at(cells, index) do
        cell when is_binary(cell) or is_nil(cell) -> nil
        _not_text -> {:error, Map.fetch!(@invalid_value_codes, field)}
      end
    end)
  end

  defp cell(cells, columns, field) do
    with index when is_integer(index) <- Map.get(columns, field),
         text when is_binary(text) <- Enum.at(cells, index),
         trimmed when trimmed != "" <- String.trim(text) do
      trimmed
    else
      _empty -> nil
    end
  end

  defp put_when_mapped(attrs, columns, field, value) do
    if Map.has_key?(columns, field), do: Map.put(attrs, field, value), else: attrs
  end

  defp property_name(cells, columns) do
    case cell(cells, columns, :property) do
      nil -> {:error, :missing_property}
      name -> {:ok, name}
    end
  end

  defp area(nil), do: {:error, :missing_area}

  defp area(text) do
    digits = String.replace(text, @spaces, "")

    cond do
      Regex.match?(@whole_number, digits) -> positive_area(String.to_integer(digits))
      match = Regex.run(@whole_number_with_zero_fraction, digits) -> positive_area(match)
      true -> {:error, :invalid_area}
    end
  end

  defp positive_area([_text, digits]), do: positive_area(String.to_integer(digits))
  defp positive_area(area_m2) when area_m2 > 0, do: {:ok, area_m2}
  defp positive_area(_area_m2), do: {:error, :invalid_area}

  defp status(nil), do: {:error, :missing_status}

  defp status(text) do
    case Enum.find(Unit.statuses(), &status_word?(&1, String.downcase(text))) do
      nil -> {:error, :unknown_status}
      status -> {:ok, status}
    end
  end

  defp status_word?(status, word),
    do: word in [Atom.to_string(status), status |> Unit.status_label() |> String.downcase()]

  defp lease_end(nil), do: {:ok, nil}

  defp lease_end(text) do
    month =
      cond do
        match = Regex.run(@month_and_year, text) ->
          month(Enum.at(match, 2), Enum.at(match, 1))

        match = Regex.run(@day_month_and_year, text) ->
          month(Enum.at(match, 2), Enum.at(match, 1))

        match = Regex.run(@year_and_month, text) ->
          month(Enum.at(match, 1), Enum.at(match, 2))

        true ->
          :error
      end

    case month do
      {:ok, date} -> {:ok, date}
      _not_a_month -> {:error, :invalid_lease_end}
    end
  end

  defp month(year, month), do: Date.new(String.to_integer(year), String.to_integer(month), 1)

  defp base_rent(nil), do: {:ok, nil}

  defp base_rent(text) do
    with {:ok, rent} <- NumberInput.parse_decimal(text),
         %Ecto.Changeset{valid?: true} <-
           Property.base_rent_changeset(%Property{}, %{base_rent_eur_m2: rent}) do
      {:ok, rent}
    else
      _invalid -> {:error, :invalid_rent}
    end
  end
end
