defmodule AwareRentalWeb.PageController do
  use AwareRentalWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
