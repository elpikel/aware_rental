defmodule AwareRentalWeb.Panel.DemandLive do
  @moduledoc false
  use AwareRentalWeb, :live_view

  import AwareRentalWeb.DemandComponents
  import AwareRentalWeb.FormComponents

  alias AwareRental.Inquiries
  alias AwareRental.SpaceRequests
  alias AwareRental.Voivodeships

  @group_cards [
    %{key: :voivodeship, id: "demand-voivodeship", title: "Według województwa"},
    %{key: :area, id: "demand-area", title: "Według powierzchni"},
    %{key: :move_in, id: "demand-move-in", title: "Według terminu"},
    %{key: :requirement, id: "demand-requirement", title: "Według wymagań"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    matched_requests = Inquiries.list_owner_matched_requests(socket.assigns.current_scope, %{})

    {:ok,
     socket
     |> assign(:page_title, "Popyt")
     |> assign(:matched_request_count, length(matched_requests))
     |> stream_configure(:matched_requests, dom_id: &"matched-request-#{&1.inquiry_id}")
     |> stream(:matched_requests, matched_requests)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    filters = filters_from_query(params)
    demand = SpaceRequests.demand_summary(filters)

    {:noreply,
     socket
     |> assign(:filter_form, filter_form(filters))
     |> assign(:demand_total, demand.total)
     |> assign(:demand_enough?, demand.enough?)
     |> assign(:group_cards, group_cards(demand))}
  end

  @impl true
  def handle_event("filter", %{"filters" => filter_params}, socket) when is_map(filter_params) do
    {:noreply, push_patch(socket, to: demand_path(filters_from_query(filter_params)))}
  end

  def handle_event("filter", _params, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.panel flash={@flash} current_scope={@current_scope} current={:demand}>
      <div class="flex-1 bg-ground text-ink">
        <div class="mx-auto max-w-6xl px-4 py-6 sm:px-8 lg:py-10">
          <p id="owner-name" class="text-sm font-semibold text-muted">
            {@current_scope.owner.name}
          </p>
          <h1 class="mt-1 text-3xl font-extrabold leading-tight sm:text-4xl">
            Czego szukają najemcy
          </h1>
          <p id="demand-intro" class="mt-3 max-w-2xl leading-relaxed text-muted">
            Udział w zapotrzebowaniach z wybranego okresu. Jedno zapotrzebowanie może trafić do kilku kategorii.
          </p>

          <.form
            for={@filter_form}
            id="demand-filters"
            phx-change="filter"
            class="mt-6 grid grid-cols-1 gap-3 sm:max-w-xl sm:grid-cols-2"
          >
            <.select_field
              field={@filter_form[:woj]}
              label="Województwo"
              options={voivodeship_options()}
            />
            <.select_field field={@filter_form[:okres]} label="Okres" options={period_options()} />
          </.form>

          <p id="demand-total" class="mt-4 text-sm font-semibold text-muted">
            Zapotrzebowań w tym okresie: {@demand_total}
          </p>

          <p
            :if={@demand_total == 0}
            id="demand-empty"
            class="mt-3 rounded-xl bg-white p-6 text-center text-sm text-muted ring-1 ring-line"
          >
            W tym okresie nie było zapotrzebowań.
          </p>

          <p
            :if={@demand_total > 0 and not @demand_enough?}
            id="demand-too-few"
            class="mt-3 rounded-xl bg-white p-6 text-center text-sm text-muted ring-1 ring-line"
          >
            Za mało zapotrzebowań w tym okresie, żeby pokazać udziały.
          </p>

          <div :if={@demand_enough?} class="mt-3 grid grid-cols-1 gap-4 md:grid-cols-2">
            <section
              :for={card <- @group_cards}
              id={card.id}
              aria-labelledby={"#{card.id}-heading"}
              class="rounded-xl bg-white p-5 shadow-sm ring-1 ring-line"
            >
              <h2 id={"#{card.id}-heading"} class="font-bold">{card.title}</h2>
              <ul class="mt-2">
                <.demand_row
                  :for={row <- card.rows}
                  id={"#{card.id}-#{row.label_key}"}
                  group={card.key}
                  row={row}
                />
              </ul>
            </section>
          </div>

          <section
            id="matched-requests"
            aria-labelledby="matched-requests-heading"
            class="mt-10 scroll-mt-6 rounded-xl bg-white p-5 shadow-sm ring-1 ring-line sm:p-6"
          >
            <div class="flex flex-wrap items-baseline justify-between gap-2">
              <h2 id="matched-requests-heading" class="text-xl font-extrabold">
                Zapotrzebowania pasujące do Twoich wolnych modułów
              </h2>
              <p id="matched-requests-count" class="text-sm font-semibold text-muted">
                Wyniki: {@matched_request_count}
              </p>
            </div>
            <ul id="matched-requests-list" phx-update="stream" class="mt-2 divide-y divide-line">
              <li id="no-matched-requests" class="hidden py-4 text-sm text-muted only:block">
                Brak pasujących zapotrzebowań.
              </li>
              <.matched_request
                :for={{dom_id, request} <- @streams.matched_requests}
                id={dom_id}
                request={request}
              />
            </ul>
          </section>
        </div>
      </div>
    </Layouts.panel>
    """
  end

  defp group_cards(%{groups: groups}) do
    rows_by_group = Map.new(groups, &{&1.key, &1.rows})
    Enum.map(@group_cards, &Map.put(&1, :rows, Map.get(rows_by_group, &1.key, [])))
  end

  defp filters_from_query(params) do
    %{
      voivodeship: SpaceRequests.voivodeship_from_param(params["woj"]),
      period: SpaceRequests.period_from_param(params["okres"])
    }
  end

  defp filter_form(%{voivodeship: voivodeship, period: period}) do
    to_form(%{"woj" => to_string(voivodeship), "okres" => Atom.to_string(period)}, as: :filters)
  end

  defp demand_path(%{voivodeship: voivodeship, period: period}) do
    query =
      [woj: voivodeship, okres: period]
      |> Enum.reject(fn {_key, value} -> is_nil(value) end)
      |> Map.new(fn {key, value} -> {key, Atom.to_string(value)} end)

    ~p"/panel/popyt?#{query}"
  end

  defp voivodeship_options do
    [
      %{value: "", label: "Cała Polska"}
      | Enum.map(Voivodeships.all(), &%{value: &1.slug, label: &1.name})
    ]
  end

  defp period_options do
    Enum.map(SpaceRequests.periods(), &%{value: &1, label: period_label(&1)})
  end

  defp period_label(:days_30), do: "Ostatnie 30 dni"
  defp period_label(:days_90), do: "Ostatnie 90 dni"
  defp period_label(:months_12), do: "Ostatnie 12 miesięcy"
end
