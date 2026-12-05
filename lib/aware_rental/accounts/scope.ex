defmodule AwareRental.Accounts.Scope do
  @moduledoc false

  alias AwareRental.Accounts.User
  alias AwareRental.Owners.Owner

  defstruct user: nil, owner: nil

  def for_user(%User{owner: %Owner{} = owner} = user), do: %__MODULE__{user: user, owner: owner}

  def for_owner(%Owner{} = owner), do: %__MODULE__{user: nil, owner: owner}
end
