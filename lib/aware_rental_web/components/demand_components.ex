defmodule AwareRentalWeb.DemandComponents do
  @moduledoc false
  use Phoenix.Component

  use AwareRentalWeb, :verified_routes

  import AwareRentalWeb.FormComponents, only: [button_link: 1]

  alias AwareRental.Measures
  alias AwareRental.MoveIn
  alias AwareRental.SpaceRequests.SpaceRequest
  alias Phoenix.LiveView.JS

  @nbsp " "

  attr :id, :string, required: true
  attr :group, :atom, required: true, values: [:voivodeship, :area, :move_in, :requirement]
  attr :row, :map, required: true, doc: "a demand row with :label_key and :percent"

  def demand_row(assigns) do
    ~H"""
    <li id={@id} data-role="row" class="py-[7px]">
      <div class="flex items-baseline justify-between gap-3 text-[15px]">
        <span data-role="label" class="min-w-0 truncate">{row_label(@group, @row.label_key)}</span>
        <span data-role="percent" class="shrink-0 font-bold">{@row.percent}%</span>
      </div>
      <div aria-hidden="true" class="mt-1.5 h-2 overflow-hidden rounded-full bg-line">
        <div data-role="bar" class="h-full rounded-full bg-ink" style={"width: #{@row.percent}%"}>
        </div>
      </div>
    </li>
    """
  end

  attr :id, :string, required: true
  attr :request, :map, required: true, doc: "a matched request summary from Inquiries"
  attr :focus, :boolean, default: false, doc: "moves focus to the reply link once shown"

  def matched_request(assigns) do
    ~H"""
    <li id={@id} class="flex flex-wrap items-center justify-between gap-x-4 gap-y-3 py-4">
      <div class="min-w-0 flex-[1_1_220px]">
        <p data-role="title" class="text-[15px] font-bold">{matched_request_title(@request)}</p>
        <p class="mt-1 text-[13px] text-muted">
          <%= if @request.requirements != [] do %>
            <span data-role="requirements">
              {Enum.map_join(@request.requirements, " · ", &SpaceRequest.requirement_label/1)}
            </span>
            <span aria-hidden="true">·</span>
          <% end %>
          <span data-role="property">Pasuje do: {@request.property_name}</span>
        </p>
      </div>
      <.button_link
        id={"#{@id}-reply"}
        phx-mounted={@focus && JS.focus()}
        navigate={~p"/panel/zapytania?#{%{z: @request.inquiry_id}}"}
        variant={:secondary}
        size={:small}
        class="shrink-0"
      >
        Odpowiedz
      </.button_link>
    </li>
    """
  end

  defp matched_request_title(request) do
    Enum.join(
      [
        Measures.square_metres(request.area_min_m2),
        SpaceRequest.place_label(request.voivodeship),
        request.move_in |> MoveIn.label() |> String.downcase()
      ],
      ", "
    )
  end

  defp row_label(:voivodeship, :other), do: "Pozostałe województwa"
  defp row_label(:voivodeship, :nationwide), do: "Dowolna lokalizacja"
  defp row_label(:voivodeship, voivodeship), do: SpaceRequest.place_label(voivodeship)
  defp row_label(:area, :under_2000), do: "do 2#{@nbsp}tys.#{@nbsp}m²"
  defp row_label(:area, :from_2000_to_4999), do: "2–5#{@nbsp}tys.#{@nbsp}m²"
  defp row_label(:area, :from_5000_to_9999), do: "5–10#{@nbsp}tys.#{@nbsp}m²"
  defp row_label(:area, :from_10000), do: "ponad 10#{@nbsp}tys.#{@nbsp}m²"
  defp row_label(:move_in, move_in), do: MoveIn.label(move_in)
  defp row_label(:requirement, requirement), do: SpaceRequest.requirement_label(requirement)
end
