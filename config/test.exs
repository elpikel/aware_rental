import Config

# Only in tests, remove the complexity from the password hashing algorithm
config :bcrypt_elixir, :log_rounds, 1

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :aware_rental, AwareRental.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "aware_rental_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :aware_rental, AwareRentalWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "KhVqsgRFKJzOjX9mnUJ07mwpzMKraCTQxJA+auouI+MXJdaDKVBLroS6CwSqZqNQ",
  server: false

# Uploaded photos go to a temporary directory, unique per run and removed after the suite
config :aware_rental,
       :uploads_dir,
       Path.join(
         System.tmp_dir!(),
         "aware_rental_uploads_#{System.get_env("MIX_TEST_PARTITION")}_#{System.os_time(:nanosecond)}"
       )

# Seeds may insert example data only in dev and test
config :aware_rental, :seed_examples, true

# The seed script would copy every example photo on each of its many test runs;
# AwareRental.ExampleProperties.attach_photos/0 is tested on its own
config :aware_rental, :seed_example_photos, false

config :aware_rental, :approve_owner_command, "mix aware_rental.approve_owner"

# Jobs are only inserted; tests run them with Oban.Testing
config :aware_rental, Oban, testing: :manual

# In test we don't send emails
config :aware_rental, AwareRental.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true
