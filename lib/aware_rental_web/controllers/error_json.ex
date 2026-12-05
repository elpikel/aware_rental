defmodule AwareRentalWeb.ErrorJSON do
  @moduledoc """
  Renders JSON errors in the API's shape: `{"error": {"code": ..., "message": ...}}`.
  Used by the endpoint for JSON requests and by the API plugs and controllers.
  """

  def render(template, _assigns) do
    message = Phoenix.Controller.status_message_from_template(template)
    error(code(message), message)
  end

  def error(code, message) when is_binary(code) and is_binary(message),
    do: %{error: %{code: code, message: message}}

  defp code(message) do
    message
    |> String.downcase()
    |> String.replace(~r/[^a-z]+/, "_")
    |> String.trim("_")
  end
end
