defmodule AwareRental.ApiKeys.Secret do
  @moduledoc false

  @derive {Inspect, except: [:value]}
  @enforce_keys [:value]
  defstruct [:value]
end
