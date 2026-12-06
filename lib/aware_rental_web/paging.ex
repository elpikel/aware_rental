defmodule AwareRentalWeb.Paging do
  @moduledoc false

  def split(rows, page_size) when is_list(rows) and is_integer(page_size) and page_size > 0 do
    %{rows: Enum.take(rows, page_size), more?: length(rows) > page_size}
  end
end
