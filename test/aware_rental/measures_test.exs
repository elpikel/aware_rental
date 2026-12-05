defmodule AwareRental.MeasuresTest do
  use ExUnit.Case, async: true

  alias AwareRental.Measures

  @nbsp " "

  test "square metres group thousands and join the unit with non-breaking spaces" do
    assert Measures.square_metres(46_751) == "46#{@nbsp}751#{@nbsp}m²"
    assert Measures.square_metres(173) == "173#{@nbsp}m²"
    assert Measures.square_metres(10_000_000) == "10#{@nbsp}000#{@nbsp}000#{@nbsp}m²"
  end

  test "a whole number groups thousands with non-breaking spaces" do
    assert Measures.whole_number(1_234_567) == "1#{@nbsp}234#{@nbsp}567"
    assert Measures.whole_number(999) == "999"
    assert Measures.whole_number(0) == "0"
  end

  test "megabytes are whole mebibytes joined to MB with a non-breaking space" do
    assert Measures.megabytes(8 * 1024 * 1024) == "8#{@nbsp}MB"
    assert Measures.megabytes(10 * 1024 * 1024) == "10#{@nbsp}MB"
  end

  test "a count takes the Polish plural form of its noun" do
    forms = %{one: "moduł", few: "moduły", many: "modułów"}

    assert Measures.counted(1, forms) == "1#{@nbsp}moduł"
    assert Measures.counted(2, forms) == "2#{@nbsp}moduły"
    assert Measures.counted(4, forms) == "4#{@nbsp}moduły"
    assert Measures.counted(5, forms) == "5#{@nbsp}modułów"
    assert Measures.counted(0, forms) == "0#{@nbsp}modułów"
    assert Measures.counted(12, forms) == "12#{@nbsp}modułów"
    assert Measures.counted(14, forms) == "14#{@nbsp}modułów"
    assert Measures.counted(22, forms) == "22#{@nbsp}moduły"
    assert Measures.counted(111, forms) == "111#{@nbsp}modułów"
    assert Measures.counted(1_002, forms) == "1#{@nbsp}002#{@nbsp}moduły"
  end

  test "hours join the abbreviated unit with a non-breaking space" do
    assert Measures.hours(24) == "24#{@nbsp}godz."
    assert Measures.hours(1) == "1#{@nbsp}godz."
  end

  test "metres from a whole number or a decimal use a decimal comma and a non-breaking space" do
    assert Measures.metres(12) == "12#{@nbsp}m"
    assert Measures.metres(Decimal.new("12.5")) == "12,5#{@nbsp}m"
    assert Measures.metres(Decimal.new("10.00")) == "10#{@nbsp}m"
  end

  test "a decimal drops trailing zeros and uses a decimal comma" do
    assert Measures.decimal(Decimal.new("5.50")) == "5,5"
    assert Measures.decimal(Decimal.new("5")) == "5"
  end

  test "money is rounded to two decimals with a decimal comma" do
    assert Measures.money(Decimal.new("4.5")) == "4,50"
    assert Measures.money(Decimal.new("6.199")) == "6,20"
  end

  test "an amount is joined to its unit with a non-breaking space" do
    assert Measures.with_unit("4,50", "€") == "4,50#{@nbsp}€"
  end
end
