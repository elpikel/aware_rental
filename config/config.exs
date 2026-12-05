# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :aware_rental,
  ecto_repos: [AwareRental.Repo],
  generators: [timestamp_type: :utc_datetime]

config :aware_rental, :map_style_url, "https://tiles.openfreemap.org/styles/positron"

# Configure the endpoint
config :aware_rental, AwareRentalWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: AwareRentalWeb.ErrorHTML, json: AwareRentalWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: AwareRental.PubSub,
  live_view: [signing_salt: "t27rO+qP"]

# Configure LiveView
config :phoenix_live_view,
  # the attribute set on all root tags. Used for Phoenix.LiveView.ColocatedCSS.
  root_tag_attribute: "phx-r"

# Configure the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :aware_rental, AwareRental.Mailer, adapter: Swoosh.Adapters.Local

config :aware_rental, Oban,
  repo: AwareRental.Repo,
  queues: [mailers: 5, matching: 2],
  plugins: [
    {Oban.Plugins.Pruner, max_age: 7 * 24 * 60 * 60},
    {Oban.Plugins.Lifeline, rescue_after: :timer.minutes(30)}
  ]

config :aware_rental, :mail_from, "kontakt@awarerental.example"

config :aware_rental, :team_email, "zespol@awarerental.example"

config :aware_rental, :password_link_validity_hours, 24

config :aware_rental, :availability_stale_after_days, 14

config :aware_rental, AwareRental.Imports,
  reader_max_heap_bytes: 256 * 1024 * 1024,
  reader_timeout_ms: 15_000

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  aware_rental: [
    args:
      ~w(js/app.js --bundle --format=esm --splitting --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.3.3",
  aware_rental: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
