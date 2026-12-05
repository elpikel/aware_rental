defmodule AwareRentalWeb.Plugs.Uploads do
  @moduledoc """
  Serves stored uploads under `/uploads` from the directory configured as
  `:uploads_dir`, read on each request so a release can set it at runtime.
  Every file is sent with `x-content-type-options: nosniff` and cached for a
  year: storage keys are random and never reused, so a file never changes.
  Requests outside `/uploads` pass through untouched.
  """
  @behaviour Plug

  @impl Plug
  def init(options), do: options

  @impl Plug
  def call(%Plug.Conn{path_info: ["uploads" | _path]} = conn, _options) do
    Plug.Static.call(conn, static_options())
  end

  def call(%Plug.Conn{} = conn, _options), do: conn

  defp static_options do
    Plug.Static.init(
      at: "/uploads",
      from: Application.fetch_env!(:aware_rental, :uploads_dir),
      cache_control_for_etags: "public, max-age=31536000, immutable",
      headers: %{"x-content-type-options" => "nosniff"}
    )
  end
end
