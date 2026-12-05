defmodule AwareRental.FailingMailAdapter do
  @moduledoc """
  A Swoosh adapter whose every delivery fails as if the mail provider were unreachable.
  Tests switch `AwareRental.Mailer` to it in a module that is not async and restore the config on exit.
  """

  use Swoosh.Adapter

  def deliver(_email, _config), do: {:error, :econnrefused}
end
