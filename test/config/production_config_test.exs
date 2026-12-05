defmodule AwareRental.ProductionConfigTest do
  use ExUnit.Case, async: false

  @read_variables ~w(DATABASE_URL SECRET_KEY_BASE PHX_HOST BREVO_API_KEY MAIL_FROM TEAM_EMAIL UPLOADS_DIR PORT POOL_SIZE ECTO_IPV6)
  @required %{
    "DATABASE_URL" => "ecto://user:password@db.internal/aware_rental",
    "SECRET_KEY_BASE" => String.duplicate("s", 64),
    "BREVO_API_KEY" => "brevo-test-key",
    "TEAM_EMAIL" => "zespol@awarerental.com"
  }

  test "production serves awarerental.com over https by default and PHX_HOST changes the host" do
    default = read_production_config(@required)
    changed = read_production_config(Map.put(@required, "PHX_HOST", "staging.awarerental.com"))

    assert endpoint(default)[:url] == [host: "awarerental.com", port: 443, scheme: "https"]
    assert endpoint(changed)[:url][:host] == "staging.awarerental.com"
  end

  test "production accepts LiveView connections from the bare domain and its www address only" do
    config = read_production_config(@required)

    assert endpoint(config)[:check_origin] == [
             "https://awarerental.com",
             "https://www.awarerental.com"
           ]
  end

  test "production sends email through Brevo with the key from BREVO_API_KEY" do
    config = read_production_config(@required)

    assert config[:aware_rental][AwareRental.Mailer] == [
             adapter: Swoosh.Adapters.Brevo,
             api_key: "brevo-test-key"
           ]
  end

  test "production mails from kontakt@awarerental.com unless MAIL_FROM says otherwise" do
    default = read_production_config(@required)
    changed = read_production_config(Map.put(@required, "MAIL_FROM", "biuro@awarerental.com"))

    assert default[:aware_rental][:mail_from] == "kontakt@awarerental.com"
    assert changed[:aware_rental][:mail_from] == "biuro@awarerental.com"
  end

  test "production sends team emails to TEAM_EMAIL" do
    config = read_production_config(@required)

    assert config[:aware_rental][:team_email] == "zespol@awarerental.com"
  end

  test "production refuses to start without BREVO_API_KEY or TEAM_EMAIL" do
    for missing <- ["BREVO_API_KEY", "TEAM_EMAIL"] do
      assert_raise RuntimeError, ~r/environment variable #{missing} is missing/, fn ->
        @required |> Map.delete(missing) |> read_production_config()
      end
    end
  end

  test "production stores uploaded photos in UPLOADS_DIR" do
    config = read_production_config(Map.put(@required, "UPLOADS_DIR", "/app/uploads"))

    assert config[:aware_rental][:uploads_dir] == "/app/uploads"
  end

  test "production redirects to https from the proxy's header, except the health check" do
    force_ssl =
      "config/prod.exs"
      |> Config.Reader.read!(env: :prod)
      |> endpoint()
      |> Keyword.fetch!(:force_ssl)

    assert force_ssl[:rewrite_on] == [:x_forwarded_proto]
    assert force_ssl[:exclude][:paths] == ["/up"]
  end

  test "production shows the release command for approving an Owner" do
    config = Config.Reader.read!("config/prod.exs", env: :prod)

    assert config[:aware_rental][:approve_owner_command] == "/app/bin/approve_owner"
  end

  test "production never seeds example data and has no development routes" do
    config = Config.Reader.read!("config/config.exs", env: :prod)

    refute Keyword.has_key?(config[:aware_rental], :seed_examples)
    refute Keyword.has_key?(config[:aware_rental], :dev_routes)
  end

  defp endpoint(config), do: config[:aware_rental][AwareRentalWeb.Endpoint]

  defp read_production_config(variables) do
    previous = Map.new(@read_variables, &{&1, System.get_env(&1)})

    try do
      Enum.each(@read_variables, &System.delete_env/1)
      System.put_env(variables)
      Config.Reader.read!("config/runtime.exs", env: :prod, target: :host)
    after
      Enum.each(previous, &restore_variable/1)
    end
  end

  defp restore_variable({name, nil}), do: System.delete_env(name)
  defp restore_variable({name, value}), do: System.put_env(name, value)
end
