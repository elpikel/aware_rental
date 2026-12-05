defmodule AwareRental.Repo do
  use Ecto.Repo,
    otp_app: :aware_rental,
    adapter: Ecto.Adapters.Postgres
end
