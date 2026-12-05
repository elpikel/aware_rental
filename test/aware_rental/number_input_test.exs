defmodule AwareRental.NumberInputTest do
  use ExUnit.Case, async: true

  alias AwareRental.NumberInput

  test "a number with a decimal comma or point, thousands spaces or surrounding spaces is parsed" do
    for {text, number} <- [
          {"4,50", "4.50"},
          {"4.5", "4.5"},
          {" 12 ", "12"},
          {"2 380", "2380"},
          {"2 380", "2380"},
          {"2 380,5", "2380.5"}
        ] do
      assert {:ok, decimal} = NumberInput.parse_decimal(text)
      assert Decimal.equal?(decimal, number)
    end
  end

  test "signs, exponents, junk, a point before three digits, overlong text and non-text are not numbers" do
    for value <- [
          "-4",
          "+4",
          "1e3",
          "NaN",
          "4,5,0",
          "4.500",
          "",
          "abc",
          String.duplicate("1", 33),
          nil,
          4,
          ["4"]
        ] do
      assert NumberInput.parse_decimal(value) == :error
    end
  end
end
