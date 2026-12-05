defmodule AwareRental.Measures do
  @moduledoc false

  @non_breaking_space "\u00A0"
  @bytes_per_megabyte 1024 * 1024

  def square_metres(square_metres) when is_integer(square_metres) do
    square_metres
    |> group_digits()
    |> with_unit("m²")
  end

  def megabytes(bytes) when is_integer(bytes) do
    bytes
    |> div(@bytes_per_megabyte)
    |> group_digits()
    |> with_unit("MB")
  end

  def whole_number(number) when is_integer(number), do: group_digits(number)

  def counted(count, %{one: _one, few: _few, many: _many} = forms) when is_integer(count) do
    count
    |> group_digits()
    |> with_unit(plural_form(count, forms))
  end

  def metres(metres) when is_integer(metres) do
    metres
    |> group_digits()
    |> with_unit("m")
  end

  def metres(%Decimal{} = metres) do
    metres
    |> decimal()
    |> with_unit("m")
  end

  def decimal(%Decimal{} = decimal) do
    decimal
    |> Decimal.normalize()
    |> Decimal.to_string(:normal)
    |> String.replace(".", ",")
  end

  def hours(hours) when is_integer(hours) do
    hours
    |> group_digits()
    |> with_unit("godz.")
  end

  def money(%Decimal{} = amount) do
    amount
    |> Decimal.round(2)
    |> Decimal.to_string(:normal)
    |> String.replace(".", ",")
  end

  def with_unit(amount, unit) when is_binary(amount), do: amount <> @non_breaking_space <> unit

  defp plural_form(1, %{one: one}), do: one

  defp plural_form(count, %{few: few, many: many}) do
    if rem(count, 10) in 2..4 and rem(count, 100) not in 12..14, do: few, else: many
  end

  defp group_digits(number) do
    number
    |> Integer.to_string()
    |> String.reverse()
    |> String.graphemes()
    |> Enum.chunk_every(3)
    |> Enum.map_join(@non_breaking_space, &Enum.join/1)
    |> String.reverse()
  end
end
