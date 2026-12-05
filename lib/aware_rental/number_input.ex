defmodule AwareRental.NumberInput do
  @moduledoc false

  @max_input_length 32
  @thousands_separators [" ", " ", " "]
  @plain_number ~r/\A\d+(?:\.\d+)?\z/
  @point_before_three_digits ~r/\A\d+\.\d{3}\z/

  def parse_decimal(text) when is_binary(text) and byte_size(text) <= @max_input_length do
    digits =
      text
      |> String.trim()
      |> String.replace(@thousands_separators, "")

    number = String.replace(digits, ",", ".")

    if Regex.match?(@plain_number, number) and
         not Regex.match?(@point_before_three_digits, digits),
       do: {:ok, Decimal.new(number)},
       else: :error
  end

  def parse_decimal(_text), do: :error
end
