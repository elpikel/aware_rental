defmodule AwareRental.Properties.Month do
  @moduledoc false
  use Ecto.Type

  @year_and_month ~r/\A\d{4}-\d{2}\z/

  def type, do: :date

  def cast(%Date{} = date), do: {:ok, Date.beginning_of_month(date)}

  def cast(year_and_month) when is_binary(year_and_month) do
    with true <- Regex.match?(@year_and_month, year_and_month),
         {:ok, date} <- Date.from_iso8601(year_and_month <> "-01") do
      {:ok, date}
    else
      _not_a_month -> :error
    end
  end

  def cast(_value), do: :error

  def load(value), do: Ecto.Type.load(:date, value)

  def dump(%Date{} = date), do: Ecto.Type.dump(:date, Date.beginning_of_month(date))
  def dump(_value), do: :error
end
