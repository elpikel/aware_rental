defmodule AwareRental.Properties.Rate do
  @moduledoc false
  use Ecto.Type

  alias AwareRental.NumberInput

  def type, do: :decimal

  def cast(rate) when is_binary(rate), do: NumberInput.parse_decimal(rate)

  def cast(rate) when is_struct(rate, Decimal) or is_number(rate),
    do: Ecto.Type.cast(:decimal, rate)

  def cast(_rate), do: :error

  def load(rate), do: Ecto.Type.load(:decimal, rate)

  def dump(rate), do: Ecto.Type.dump(:decimal, rate)
end
