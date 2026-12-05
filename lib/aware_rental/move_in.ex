defmodule AwareRental.MoveIn do
  @moduledoc false

  @values [:now, :within_6_months, :within_12_months, :later]

  def values, do: @values

  def label(:now), do: "Od zaraz"
  def label(:within_6_months), do: "W ciągu 6 miesięcy"
  def label(:within_12_months), do: "W ciągu 12 miesięcy"
  def label(:later), do: "Później"
end
