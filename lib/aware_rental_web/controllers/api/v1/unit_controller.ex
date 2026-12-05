defmodule AwareRentalWeb.Api.V1.UnitController do
  use AwareRentalWeb, :controller

  alias AwareRental.Imports
  alias AwareRentalWeb.ErrorJSON

  @max_units 5_000
  @invalid_request "Send a JSON object with a \"units\" list of 1 to #{@max_units} units."

  def create(%Plug.Conn{body_params: %{"units" => [_first | _rest] = units}} = conn, _params)
      when length(units) <= @max_units do
    case Imports.apply_units(conn.assigns.current_scope, units) do
      {:ok, result} ->
        json(conn, %{
          added: result.added,
          changed: result.changed,
          errors: Enum.map(result.errors, &%{index: &1.row, code: &1.code, message: &1.message})
        })

      {:error, _reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(
          ErrorJSON.error("internal_server_error", "The units could not be saved. Try again.")
        )
    end
  end

  def create(conn, _params) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(ErrorJSON.error("invalid_request", @invalid_request))
  end
end
