defmodule AwareRentalWeb.Panel.DemandLive do
  @moduledoc false
  use AwareRentalWeb, :live_view

  import AwareRentalWeb.DemandComponents
  import AwareRentalWeb.FormComponents
  import AwareRentalWeb.PagingComponents

  alias AwareRental.Inquiries
  alias AwareRental.SpaceRequests
  alias AwareRental.Voivodeships
  alias AwareRentalWeb.Paging

  @matched_requests_page_size 50

  @group_cards [
    %{key: :voivodeship, id: "demand-voivodeship", title: "Według województwa"},
    %{key: :area, id: "demand-area", title: "Według powierzchni"},
    %{key: :move_in, id: "demand-move-in", title: "Według terminu"},
    %{key: :requirement, id: "demand-requirement", title: "Według wymagań"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Popyt")
     |> assign(:matched_requests_page_size, @matched_requests_page_size)
     |> stream_configure(:matched_requests, dom_id: &"matched-request-#{&1.inquiry_id}")}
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
     |> assign(:group_cards, group_cards(demand))
     |> load_matched_requests(filters.voivodeship)}
  end

  @impl true
  def handle_event("filter", %{"filters" => filter_params}, socket) when is_map(filter_params) do
    {:noreply, push_patch(socket, to: demand_path(filters_from_query(filter_params)))}
  end

  def handle_event("filter", _params, socket), do: {:noreply, socket}

  def handle_event("show_more_matched_requests", _params, socket) do
    page = matched_requests_page(socket.assigns, socket.assigns.last_matched_request)

    {:noreply,
     socket
     |> update(:matched_requests_loaded, &(&1 + length(page.rows)))
     |> assign_matched_requests_end(page)
     |> assign(
       :focus_matched_request_id,
       if(page.more?, do: nil, else: first_inquiry_id(page.rows))
     )
     |> stream(:matched_requests, page.rows)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.panel flash={@flash} current_scope={@current_scope} current={:demand}>
      <div class="flex-1 bg-ground text-ink">
        <div class="mx-auto max-w-[1376px] px-4 py-6 sm:px-8 lg:py-10">
          <div class="flex flex-wrap items-end justify-between gap-4">
            <div class="max-w-2xl">
              <p id="owner-name" class="text-sm font-semibold text-muted">
                {@current_scope.owner.name}
              </p>
              <h1 class="mt-1 text-3xl font-extrabold leading-tight sm:text-4xl">
                Czego szukają najemcy
              </h1>
              <p id="demand-intro" class="mt-3 text-[15px] leading-relaxed text-muted">
                Udział w zapotrzebowaniach z wybranego okresu. Jedno zapotrzebowanie może trafić do kilku kategorii.
              </p>
            </div>

            <.form
              for={@filter_form}
              id="demand-filters"
              phx-change="filter"
              class="flex w-full flex-col gap-3 sm:w-auto sm:flex-row"
            >
              <.select_field
                field={@filter_form[:woj]}
                label="Województwo"
                label_hidden
                options={voivodeship_options()}
                class="sm:w-auto"
              />
              <.select_field
                field={@filter_form[:okres]}
                label="Okres"
                label_hidden
                options={period_options()}
                class="sm:w-auto"
              />
            </.form>
          </div>

          <p id="demand-total" class="mt-6 text-sm font-semibold text-muted">
            Zapotrzebowań w tym okresie: {@demand_total}
          </p>

          <p
            :if={@demand_total == 0}
            id="demand-empty"
            class="mt-3 rounded-xl bg-white p-6 text-center text-[15px] text-muted ring-1 ring-line"
          >
            W tym okresie nie było zapotrzebowań.
          </p>

          <p
            :if={@demand_total > 0 and not @demand_enough?}
            id="demand-too-few"
            class="mt-3 rounded-xl bg-white p-6 text-center text-[15px] text-muted ring-1 ring-line"
          >
            Za mało zapotrzebowań w tym okresie, żeby pokazać udziały.
          </p>

          <div :if={@demand_enough?} class="mt-3 grid grid-cols-1 gap-6 md:grid-cols-2">
            <section
              :for={card <- @group_cards}
              id={card.id}
              aria-labelledby={"#{card.id}-heading"}
              class="rounded-xl bg-white p-6 shadow-sm ring-1 ring-line"
            >
              <h2 id={"#{card.id}-heading"} class="text-xl font-extrabold tracking-tight">
                {card.title}
              </h2>
              <ul class="mt-3">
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
              <h2 id="matched-requests-heading" class="text-xl font-extrabold tracking-tight">
                Zapotrzebowania pasujące do Twoich wolnych modułów
              </h2>
              <p id="matched-requests-count" class="text-sm font-semibold text-muted">
                Wyniki: {@matched_request_count}
              </p>
            </div>
            <p
              :if={@matched_request_count == 0}
              id="no-matched-requests"
              class="py-4 text-[15px] text-muted"
            >
              {@no_matched_requests_text}
            </p>
            <ul id="matched-requests-list" phx-update="stream" class="mt-2 divide-y divide-line">
              <.matched_request
                :for={{dom_id, request} <- @streams.matched_requests}
                id={dom_id}
                request={request}
                focus={@focus_matched_request_id == request.inquiry_id}
              />
            </ul>
            <.load_more
              id="show-more-matched-requests"
              event="show_more_matched_requests"
              loaded={@matched_requests_loaded}
              total={@matched_request_count}
              page_size={@matched_requests_page_size}
              more={@more_matched_requests?}
              class="mt-2 border-t border-line pt-4"
            />
          </section>
        </div>
      </div>
    </Layouts.panel>
    """
  end

  defp load_matched_requests(socket, voivodeship) do
    socket = assign(socket, :matched_requests_voivodeship, voivodeship)
    page = matched_requests_page(socket.assigns, nil)

    socket
    |> assign(
      :matched_request_count,
      Inquiries.count_owner_matched_requests(socket.assigns.current_scope, %{
        voivodeship: voivodeship
      })
    )
    |> assign(:matched_requests_loaded, length(page.rows))
    |> assign(:last_matched_request, nil)
    |> assign(:focus_matched_request_id, nil)
    |> assign_matched_requests_end(page)
    |> assign(:no_matched_requests_text, no_matched_requests_text(voivodeship))
    |> stream(:matched_requests, page.rows, reset: true)
  end

  defp matched_requests_page(assigns, last_row) do
    assigns.current_scope
    |> Inquiries.list_owner_matched_requests(%{
      voivodeship: assigns.matched_requests_voivodeship,
      limit: @matched_requests_page_size + 1,
      after: last_row
    })
    |> Paging.split(@matched_requests_page_size)
  end

  defp assign_matched_requests_end(socket, %{rows: rows, more?: more?}) do
    socket
    |> assign(:more_matched_requests?, more?)
    |> update(:last_matched_request, &(List.last(rows) || &1))
  end

  defp first_inquiry_id([]), do: nil
  defp first_inquiry_id([%{inquiry_id: inquiry_id} | _rows]), do: inquiry_id

  defp no_matched_requests_text(nil), do: "Brak pasujących zapotrzebowań."

  defp no_matched_requests_text(_voivodeship),
    do: "Brak pasujących zapotrzebowań w tym województwie."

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
