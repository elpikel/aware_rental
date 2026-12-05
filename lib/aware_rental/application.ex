defmodule AwareRental.Application do
  # See https://elixir.hexdocs.pm/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      AwareRentalWeb.Telemetry,
      AwareRental.Repo,
      {Oban, Application.fetch_env!(:aware_rental, Oban)},
      {DNSCluster, query: Application.get_env(:aware_rental, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: AwareRental.PubSub},
      {Task.Supervisor, name: AwareRental.Imports.ReaderSupervisor, max_children: 4},
      # Start to serve requests, typically the last entry
      AwareRentalWeb.Endpoint
    ]

    # See https://elixir.hexdocs.pm/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: AwareRental.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    AwareRentalWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
