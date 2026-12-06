defmodule AwareRentalWeb.SearchLive do
  @moduledoc false
  use AwareRentalWeb, :live_view

  import AwareRentalWeb.FormComponents
  import AwareRentalWeb.PropertyComponents

  alias AwareRental.Measures
  alias AwareRental.MoveIn
  alias AwareRental.Properties
  alias AwareRental.Properties.Filter
  alias AwareRental.Properties.MapArea
  alias AwareRental.Properties.Photo
  alias AwareRental.Properties.Property
  alias AwareRental.Storage
  alias AwareRental.Voivodeships
  alias AwareRentalWeb.SEO

  @page_size 50
  @rows_above_revealed 10
  @automatic_load_limit 200

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:map_style_url, Application.fetch_env!(:aware_rental, :map_style_url))
     |> assign(:selected, nil)
     |> assign(:filter, nil)
     |> assign(:bounds, nil)
     |> assign(:clearing?, false)
     |> assign(:window_start, 0)
     |> assign(:loaded, 0)
     |> stream_configure(:properties, dom_id: &row_dom_id/1)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    landing_voivodeship = landing_voivodeship(socket.assigns.live_action, params)
    filter = search_filter(landing_voivodeship, params)
    change = filter_change(socket.assigns, filter)

    if change == :same and selection_in_address?(socket.assigns.selected, params) do
      # the address only caught up with a selection already shown (select_property patches it)
      {:noreply, put_search_seo(socket, landing_voivodeship, params)}
    else
      apply_address(
        socket,
        %{landing: landing_voivodeship, filter: filter, change: change},
        params
      )
    end
  end

  defp apply_address(
         socket,
         %{landing: landing_voivodeship, filter: filter, change: change},
         params
       ) do
    previous_selected = socket.assigns.selected

    socket =
      socket
      |> assign(:filter, filter)
      |> assign(:clearing?, false)
      |> assign(:bounds, if(change in [:same, :new_order], do: socket.assigns.bounds))
      |> assign(:total_count, Properties.count_properties(filter, %{}))
      |> assign_view_count()

    # A selection the address merely carries along through a filter change keeps its place rules
    # (stays if it still matches, the list starts at the top); only a new one moves the list to it.
    requested_id =
      if selection_in_address?(previous_selected, params), do: nil, else: params["nieruchomosc"]

    placement = list_placement(socket.assigns, requested_id, change)

    {:noreply,
     socket
     |> assign(:selected, placement.selected)
     |> show_window(placement.window_start)
     |> put_search_seo(landing_voivodeship, params)
     |> assign(:landing_voivodeship, landing_voivodeship)
     |> assign(:advanced_open, Filter.advanced?(filter))
     |> assign(:form, filter |> Filter.changeset(%{}) |> to_form())
     |> assign(:sort_form, to_form(%{"sort" => to_string(filter.sort)}, as: :list_sort))
     |> tell_map_points_changed(change, previous_selected)
     |> tell_list_window_reset(change, placement.revealed)
     |> reveal_row(placement.revealed)}
  end

  @impl true
  def handle_event("filter", %{"filter" => form_params}, socket) when is_map(form_params) do
    {:noreply, patch_to_filter(socket, Filter.from_form(form_params))}
  end

  def handle_event("filter", _params, socket) do
    {:noreply, patch_to_filter(socket, %Filter{})}
  end

  def handle_event("clear", _params, socket) do
    {:noreply,
     socket
     |> assign(:clearing?, true)
     |> assign(:selected, nil)
     |> push_patch(to: ~p"/")}
  end

  def handle_event("sort", %{"list_sort" => %{"sort" => sort}}, socket) do
    filter =
      socket.assigns.filter
      |> Filter.changeset(%{"sort" => sort})
      |> Ecto.Changeset.apply_changes()

    {:noreply, patch_to_filter(socket, filter)}
  end

  def handle_event("select_property", params, socket) do
    case Properties.get_published_property(params["id"]) do
      nil ->
        {:noreply, socket}

      property ->
        {:noreply,
         socket
         |> select(property, params["from"])
         |> push_patch(to: search_path(socket.assigns.filter, property), replace: true)}
    end
  end

  def handle_event("load_more", %{"from" => "button"}, socket),
    do: {:noreply, load_rows_after(socket)}

  def handle_event("load_more", _params, %{assigns: %{loaded: loaded}} = socket)
      when loaded < @automatic_load_limit,
      do: {:noreply, load_rows_after(socket)}

  def handle_event("load_more", _params, socket), do: {:noreply, socket}

  def handle_event("load_previous", %{"from" => "button"} = params, socket),
    do: {:noreply, load_rows_before(socket, params)}

  def handle_event("load_previous", params, %{assigns: %{loaded: loaded}} = socket)
      when loaded < @automatic_load_limit,
      do: {:noreply, load_rows_before(socket, params)}

  def handle_event("load_previous", _params, socket), do: {:noreply, socket}

  def handle_event("map_moved", params, socket) do
    case map_area(params) do
      nil ->
        {:noreply, socket}

      area ->
        {:noreply,
         socket
         |> assign(:bounds, area)
         |> assign_view_count()
         |> show_window(0)
         |> push_event("list_reset", %{})}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} current={:search}>
      <%!-- Below lg the sidebar's boxes dissolve (contents) so the page reads filters, map, list --%>
      <div
        id="search-layout"
        class="flex flex-1 flex-col bg-white text-ink lg:min-h-0 lg:flex-row lg:bg-ground"
      >
        <aside class="flex flex-col border-line bg-white max-lg:contents lg:min-h-0 lg:w-[440px] lg:shrink-0 lg:border-r">
          <div
            id="list-scroll"
            class="flex flex-1 flex-col max-lg:contents lg:min-h-0 lg:overflow-y-auto"
          >
            <header
              id="filter-bar"
              phx-hook="FilterBar"
              data-scroller-id="list-scroll"
              data-list-top-id="search-layout"
              class={[
                "z-10 grid shrink-0 gap-x-3 gap-y-4 border-b border-line bg-ground max-lg:order-[-2]",
                "px-4 pt-5 pb-4 sm:px-6 sm:pt-6 motion-safe:transition-shadow motion-safe:duration-150"
              ]}
            >
              <h1 id="search-heading" class="self-start text-lg font-bold leading-snug">
                {heading(@landing_voivodeship)}
              </h1>
              <button
                type="button"
                id="toggle-filters"
                aria-controls="filters-panel"
                aria-expanded="true"
                class={[
                  "-mr-2 -mt-1.5 inline-flex min-h-11 shrink-0 items-center gap-1.5 self-start rounded-lg px-2",
                  "text-sm font-semibold text-brand-strong transition-colors duration-150",
                  "hover:bg-brand-soft/60 focus-visible:outline-2 focus-visible:outline-brand"
                ]}
              >
                <.icon name="hero-funnel" class="size-4" />
                <span id="toggle-filters-hide-label">Ukryj filtry</span>
                <span id="toggle-filters-show-label" class="hidden">Pokaż filtry</span>
                <span id="toggle-filters-compact-label" class="hidden">Filtry</span>
                <span
                  :if={active_filter_count(@filter) > 0}
                  id="active-filter-count"
                  class="inline-flex min-w-5 items-center justify-center rounded-full bg-ink px-1.5 text-xs font-bold text-white"
                >
                  {active_filter_count(@filter)}
                </span>
              </button>

              <.form for={@form} id="filters" phx-change="filter" class="contents">
                <div id="filters-panel" class="rounded-xl bg-white p-4 shadow-sm ring-1 ring-line">
                  <div class="grid grid-cols-1 gap-3 sm:grid-cols-2">
                    <.select_field
                      field={@form[:voivodeship]}
                      label="Lokalizacja"
                      options={voivodeship_options()}
                    />
                    <.select_field field={@form[:area]} label="Powierzchnia" options={area_options()} />
                    <.select_field
                      field={@form[:availability]}
                      label="Kiedy potrzebujesz powierzchni"
                      options={availability_options()}
                      class="sm:col-span-2"
                    />
                  </div>

                  <div class="mt-3 flex items-center justify-between gap-3">
                    <button
                      type="button"
                      id="toggle-advanced"
                      aria-controls="advanced-filters"
                      aria-expanded={to_string(@advanced_open)}
                      phx-click={toggle_advanced_filters()}
                      class={[
                        "inline-flex min-h-11 items-center gap-1.5 rounded-lg px-2 -ml-2 text-sm font-semibold text-brand-strong",
                        "transition-colors duration-150 hover:bg-brand-soft/60",
                        "focus-visible:outline-2 focus-visible:outline-brand"
                      ]}
                    >
                      <.icon name="hero-adjustments-horizontal" class="size-4" />
                      <span
                        id="toggle-advanced-show-label"
                        class={[@advanced_open && "hidden"]}
                      >
                        Filtry zaawansowane
                      </span>
                      <span
                        id="toggle-advanced-hide-label"
                        class={[!@advanced_open && "hidden"]}
                      >
                        Ukryj zaawansowane
                      </span>
                    </button>

                    <button
                      type="button"
                      id="clear-filters"
                      phx-click="clear"
                      class={[
                        "inline-flex min-h-11 items-center rounded-lg px-2 -mr-2 text-sm font-semibold text-muted",
                        "transition-colors duration-150 hover:bg-ground hover:text-ink",
                        "focus-visible:outline-2 focus-visible:outline-brand"
                      ]}
                    >
                      Wyczyść
                    </button>
                  </div>

                  <div
                    id="advanced-filters"
                    class={[
                      "mt-3 border-t border-line pt-4",
                      !@advanced_open && "hidden"
                    ]}
                  >
                    <div class="grid grid-cols-1 gap-3 sm:grid-cols-2">
                      <.select_field
                        field={@form[:property_type]}
                        label="Typ obiektu"
                        options={property_type_options()}
                      />
                      <.select_field
                        field={@form[:clear_height]}
                        label="Wysokość składowania"
                        options={clear_height_options()}
                      />
                    </div>
                    <div class="mt-3 flex flex-wrap gap-x-5 gap-y-1">
                      <.checkbox_field field={@form[:cold_storage]} label="Chłodnia" />
                      <.checkbox_field field={@form[:heating]} label="Ogrzewanie" />
                      <.checkbox_field field={@form[:with_rent]} label="Tylko z podanym czynszem" />
                    </div>
                  </div>
                </div>

                <.results_count view_count={@view_count} />
                <div id="sort-field" class="w-44 self-end sm:w-60">
                  <.select_field field={@form[:sort]} label="Sortowanie" options={sort_options()} />
                </div>
              </.form>
            </header>

            <%!-- Below lg the map sits between the filter bar and the list, and sorting orders only the
                 list, so the count and the sort select head the list instead of the bar --%>
            <div
              id="list-header"
              class="flex items-center justify-between gap-3 border-b border-line px-4 py-3 sm:px-6 lg:hidden"
            >
              <.results_count
                id="list-results-count"
                live={false}
                view_count={@view_count}
                class="min-w-0 truncate text-sm font-semibold text-muted"
              />
              <.form
                for={@sort_form}
                id="list-sort"
                phx-change="sort"
                class="w-40 shrink-0 sm:w-52"
              >
                <.select_field
                  field={@sort_form[:sort]}
                  label="Sortowanie"
                  label_hidden
                  options={sort_options()}
                />
              </.form>
            </div>

            <p :if={@view_count == 0} id="properties-empty" class="px-6 py-8 text-sm text-muted">
              {empty_message(@filter, @total_count)}
            </p>

            <div
              :if={@window_start > 0}
              class="shrink-0 border-b border-line px-4 py-4 sm:px-6"
            >
              <button
                type="button"
                id="load-previous"
                phx-click={JS.push("load_previous", value: %{from: "button"})}
                class={[
                  "inline-flex min-h-11 w-full items-center justify-center gap-1.5 rounded-lg bg-white px-4",
                  "text-sm font-semibold text-ink ring-1 ring-line transition-colors duration-150",
                  "hover:bg-ground focus-visible:outline-2 focus-visible:outline-brand",
                  "phx-click-loading:opacity-60"
                ]}
              >
                Pokaż wcześniejsze <.icon name="hero-chevron-up" class="size-4" />
              </button>
            </div>

            <div
              id="properties"
              phx-update="stream"
              phx-viewport-top={loads_previous_on_scroll?(@window_start, @loaded) && "load_previous"}
              phx-viewport-bottom={
                loads_more_on_scroll?(@window_start, @loaded, @view_count) && "load_more"
              }
              class="shrink-0"
            >
              <div
                :for={{dom_id, property} <- @streams.properties}
                id={dom_id}
                data-selected={selected?(property, @selected)}
                class={[
                  "relative flex border-b border-line transition-colors duration-150",
                  if(selected?(property, @selected),
                    do: "bg-brand-soft/60 shadow-[inset_3px_0_0_var(--color-brand)]",
                    else: "hover:bg-ground"
                  )
                ]}
              >
                <button
                  type="button"
                  id={"select-" <> dom_id}
                  phx-click="select_property"
                  phx-value-id={property.id}
                  aria-pressed={to_string(selected?(property, @selected))}
                  class={[
                    "min-w-0 flex-1 py-4 pl-6 pr-2 text-left",
                    "focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-brand"
                  ]}
                >
                  <.property_details property={property} />
                </button>
                <.link
                  navigate={property_path(property, search_params(@filter))}
                  id={"view-" <> dom_id}
                  aria-label={"Zobacz nieruchomość: " <> property.name}
                  class={
                    [
                      "flex w-12 shrink-0 items-center justify-center text-muted transition-colors duration-150",
                      # below lg the map is under the list, so the whole row opens the Property
                      "max-lg:after:absolute max-lg:after:inset-0 max-lg:after:content-['']",
                      "hover:bg-brand-soft hover:text-ink",
                      "focus-visible:text-ink focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-brand"
                    ]
                  }
                >
                  <.icon name="hero-chevron-right" class="size-5" />
                </.link>
              </div>
            </div>

            <div
              :if={@window_start + @loaded < @view_count}
              class="shrink-0 border-b border-line px-4 py-4 sm:px-6"
            >
              <p id="loaded-count" class="mb-3 text-center text-sm text-muted">
                {loaded_count_text(@window_start, @loaded, @view_count)}
              </p>
              <button
                type="button"
                id="load-more"
                phx-click={JS.push("load_more", value: %{from: "button"})}
                class={[
                  "inline-flex min-h-11 w-full items-center justify-center gap-1.5 rounded-lg bg-white px-4",
                  "text-sm font-semibold text-ink ring-1 ring-line transition-colors duration-150",
                  "hover:bg-ground focus-visible:outline-2 focus-visible:outline-brand",
                  "phx-click-loading:opacity-60"
                ]}
              >
                Pokaż kolejne {Measures.whole_number(
                  next_page_size(@window_start, @loaded, @view_count)
                )}
                <.icon name="hero-chevron-down" class="size-4" />
              </button>
            </div>

            <div
              id="space-request-banner"
              class="mt-auto flex shrink-0 flex-wrap items-center justify-between gap-x-4 gap-y-2 border-t border-line bg-brand-soft px-4 py-4 sm:px-6"
            >
              <p class="text-sm font-bold">Nie ma tu tego, czego szukasz?</p>
              <.button_link
                id="space-request-link"
                navigate={~p"/zapotrzebowanie?#{space_request_params(@filter)}"}
                variant={:dark}
                size={:small}
                class="shrink-0"
              >
                Zgłoś zapotrzebowanie <.icon name="hero-arrow-right" class="size-4" />
              </.button_link>
            </div>
          </div>
        </aside>

        <section
          id="map-panel"
          aria-label="Mapa"
          class="bg-hatched relative h-[62svh] shrink-0 max-lg:order-[-1] lg:h-auto lg:min-h-0 lg:flex-1"
        >
          <div class="absolute inset-0">
            <div
              id="property-map"
              phx-hook="PropertyMap"
              phx-update="ignore"
              data-style-url={@map_style_url}
              data-selectable
              data-reports-moves
              class="h-full w-full"
            >
            </div>
          </div>

          <ul
            id="map-legend"
            aria-label="Legenda"
            class="absolute top-4 left-4 z-10 flex flex-col gap-1.5 rounded-lg bg-white/95 px-3.5 py-3 text-xs font-medium shadow-md ring-1 ring-line"
          >
            <li
              :for={status <- Ecto.Enum.values(Property, :status)}
              id={"map-legend-#{status}"}
              class="flex items-center gap-2"
            >
              <span
                aria-hidden="true"
                class={["size-3 shrink-0 rounded-full", swatch_classes(status)]}
              ></span>
              {status_label(status)}
            </li>
            <li id="map-legend-cluster" class="flex items-center gap-2">
              <span
                aria-hidden="true"
                class="inline-flex size-5 shrink-0 items-center justify-center rounded-full bg-ink text-xs font-bold text-white ring-2 ring-white"
              >
                12
              </span>
              Kilka nieruchomości
            </li>
          </ul>
        </section>
      </div>
    </Layouts.app>
    """
  end

  attr :property, Property, required: true

  defp property_details(assigns) do
    ~H"""
    <span class="flex items-start gap-4" data-role="heading">
      <.thumbnail photo={@property.cover_photo} />
      <span class="min-w-0 flex-1">
        <span class="block font-bold" data-role="name">{@property.name}</span>
        <span class="mt-1 flex flex-wrap items-center gap-x-2 gap-y-1">
          <span class="text-sm text-muted" data-role="location">
            {@property.town} · {Voivodeships.name(@property.voivodeship)}
          </span>
          <.status_pill status={@property.status} />
        </span>
      </span>
    </span>
    <span class="mt-3 flex flex-wrap gap-x-4 gap-y-1 text-sm" data-role="facts">
      <span data-role="total-area">Całkowita: {format_area(@property.total_area_m2)}</span>
      <span data-role="available-area">
        Dostępne: {format_area(@property.available_area_m2)}
      </span>
      <span :if={@property.smallest_unit_m2} data-role="smallest-unit">
        Moduły od {format_area(@property.smallest_unit_m2)}
      </span>
      <span :if={@property.base_rent_eur_m2} data-role="base-rent">
        Czynsz: {Measures.with_unit(Measures.money(@property.base_rent_eur_m2), "€/m²")}
      </span>
    </span>
    """
  end

  attr :photo, Photo, default: nil

  defp thumbnail(%{photo: nil} = assigns) do
    ~H"""
    <span
      aria-hidden="true"
      data-role="thumbnail-placeholder"
      class="bg-hatched h-14 w-19 shrink-0 rounded-lg ring-1 ring-line"
    ></span>
    """
  end

  defp thumbnail(assigns) do
    ~H"""
    <img
      src={Storage.url(@photo.storage_key)}
      alt=""
      loading="lazy"
      decoding="async"
      width="76"
      height="56"
      data-role="thumbnail"
      class="h-14 w-19 shrink-0 rounded-lg object-cover"
    />
    """
  end

  attr :id, :string, default: "results-count"
  attr :live, :boolean, default: true, doc: "announces changes; only one copy on the page does"

  attr :class, :string,
    default: "self-end truncate pb-3 text-sm font-semibold whitespace-nowrap text-muted"

  attr :view_count, :integer, required: true

  defp results_count(assigns) do
    ~H"""
    <span
      id={@id}
      aria-live={@live && "polite"}
      aria-atomic={@live && "true"}
      class={@class}
      phx-no-format
    >Wyniki: {Measures.whole_number(@view_count)}</span>
    """
  end

  defp loaded_count_text(0 = _window_start, loaded, view_count),
    do: "Pokazano #{Measures.whole_number(loaded)} z #{Measures.whole_number(view_count)}"

  defp loaded_count_text(window_start, loaded, view_count) do
    first = Measures.whole_number(window_start + 1)
    last = Measures.whole_number(window_start + loaded)
    "Pokazano #{first}–#{last} z #{Measures.whole_number(view_count)}"
  end

  # Without rows left to load, or past the automatic limit, the list must not ask for more on
  # every scroll to its end: the request would do nothing and the browser would pull the last
  # row back into view, away from the links below the list.
  defp loads_more_on_scroll?(window_start, loaded, view_count),
    do: window_start + loaded < view_count and loaded < @automatic_load_limit

  defp loads_previous_on_scroll?(window_start, loaded),
    do: window_start > 0 and loaded < @automatic_load_limit

  defp next_page_size(window_start, loaded, view_count),
    do: min(@page_size, view_count - window_start - loaded)

  defp select(%{assigns: assigns} = socket, %Property{} = property, "map") do
    position = Properties.position_of(assigns.filter, %{bounds: assigns.bounds}, property.id)

    cond do
      is_nil(position) ->
        socket
        |> mark_selected(property)
        |> push_event("property_selected", map_point_with_card(socket, property))

      in_window?(assigns, position) ->
        socket
        |> mark_selected(property)
        |> reveal_row(property)
        |> push_event("property_selected", map_point_with_card(socket, property))

      true ->
        socket
        |> assign(:selected, property)
        |> show_window(window_start_above(position))
        |> reveal_row(property)
        |> push_event("property_selected", map_point_with_card(socket, property))
    end
  end

  defp select(socket, %Property{} = property, _from_row) do
    socket
    |> mark_selected(property)
    |> push_event("property_selected", map_point_with_card(socket, property))
  end

  # A Property selected on the map or in the list gets a card over its point: what the row says, and
  # the way to the Property.
  defp map_point_with_card(socket, %Property{} = property) do
    property
    |> map_point()
    |> Map.put(:card, %{
      photo: property.cover_photo && Storage.url(property.cover_photo.storage_key),
      status: status_label(property.status),
      location: "#{property.town} · #{Voivodeships.name(property.voivodeship)}",
      total_area: "Całkowita: #{format_area(property.total_area_m2)}",
      available_area: "Dostępne: #{format_area(property.available_area_m2)}",
      path: property_path(property, search_params(socket.assigns.filter))
    })
  end

  defp load_rows_after(%{assigns: assigns} = socket)
       when assigns.window_start + assigns.loaded < assigns.view_count do
    rows = list_rows(assigns, %{offset: assigns.window_start + assigns.loaded, limit: @page_size})

    socket
    |> assign(:loaded, assigns.loaded + length(rows))
    |> stream(:properties, rows)
  end

  defp load_rows_after(socket), do: socket

  defp load_rows_before(%{assigns: assigns} = socket, params) when assigns.window_start > 0 do
    window_start = max(assigns.window_start - @page_size, 0)
    rows = list_rows(assigns, %{offset: window_start, limit: assigns.window_start - window_start})

    socket
    |> assign(:window_start, window_start)
    |> assign(:loaded, assigns.loaded + length(rows))
    |> stream(:properties, Enum.reverse(rows), at: 0)
    |> focus_first_row_when_button_gone(params, rows)
  end

  defp load_rows_before(socket, _params), do: socket

  defp mark_selected(socket, %Property{} = property) do
    socket
    |> restream_previous_selection()
    |> assign(:selected, property)
    |> stream_insert(:properties, property, update_only: true)
  end

  defp list_placement(assigns, requested_id, change) do
    case Properties.get_published_property(requested_id) do
      nil ->
        %{selected: still_matching_selection(assigns, change), window_start: 0, revealed: nil}

      requested ->
        case Properties.position_of(assigns.filter, %{bounds: assigns.bounds}, requested.id) do
          nil ->
            %{selected: nil, window_start: 0, revealed: nil}

          position ->
            %{
              selected: requested,
              window_start: window_start_above(position),
              revealed: requested
            }
        end
    end
  end

  defp still_matching_selection(%{selected: nil}, _change), do: nil

  defp still_matching_selection(%{selected: selected}, change) when change in [:same, :new_order],
    do: selected

  defp still_matching_selection(%{selected: %Property{} = selected, filter: filter}, _change) do
    if Properties.matches?(filter, %{}, selected.id), do: selected
  end

  defp in_window?(%{window_start: window_start, loaded: loaded}, position),
    do: position >= window_start and position < window_start + loaded

  defp window_start_above(position), do: max(position - @rows_above_revealed, 0)

  defp show_window(%{assigns: assigns} = socket, window_start) do
    rows = list_rows(assigns, %{offset: window_start, limit: @page_size})

    socket
    |> assign(:window_start, window_start)
    |> assign(:loaded, length(rows))
    |> stream(:properties, rows, reset: true)
  end

  defp list_rows(assigns, %{offset: offset, limit: limit}) do
    Properties.list_properties(assigns.filter, %{
      limit: limit,
      offset: offset,
      bounds: assigns.bounds
    })
  end

  defp assign_view_count(socket), do: assign(socket, :view_count, view_count(socket.assigns))

  defp view_count(%{bounds: nil, total_count: total_count}), do: total_count

  defp view_count(%{bounds: bounds, filter: filter}),
    do: Properties.count_properties(filter, %{bounds: bounds})

  defp reveal_row(socket, nil), do: socket

  defp reveal_row(socket, %Property{} = property),
    do: push_event(socket, "reveal_row", %{id: row_dom_id(property)})

  defp row_dom_id(%Property{id: id}), do: "properties-#{id}"

  defp map_area(%{"west" => west, "south" => south, "east" => east, "north" => north}),
    do: MapArea.new(%{west: west, south: south, east: east, north: north})

  defp map_area(_params), do: nil

  # The selection rides along: handle_params keeps it only if it still matches the new filter.
  defp patch_to_filter(socket, %Filter{} = filter) do
    push_patch(socket, to: search_path(filter, socket.assigns.selected))
  end

  defp search_path(%Filter{} = filter, selected) do
    selection = if selected, do: %{"nieruchomosc" => selected.id}, else: %{}

    if Filter.only_voivodeship?(filter),
      do:
        "#{landing_path(filter.voivodeship)}?#{URI.encode_query(selection)}"
        |> String.trim_trailing("?"),
      else: ~p"/?#{Map.merge(Filter.to_params(filter), selection)}"
  end

  defp selection_in_address?(nil, _params), do: false

  defp selection_in_address?(%Property{id: id}, params),
    do: params["nieruchomosc"] == Integer.to_string(id)

  defp put_search_seo(socket, landing_voivodeship, params) do
    SEO.put(
      socket,
      search_seo(
        %{filter: socket.assigns.filter, landing: landing_voivodeship, params: params},
        socket.assigns.total_count
      )
    )
  end

  defp landing_path(voivodeship), do: ~p"/magazyny/#{Voivodeships.path_slug(voivodeship)}"

  defp landing_voivodeship(:voivodeship, %{"voivodeship" => path_slug}) do
    case Voivodeships.from_path_slug(path_slug) do
      nil -> raise AwareRentalWeb.NotFoundError
      voivodeship -> voivodeship
    end
  end

  defp landing_voivodeship(:index, _params), do: nil

  defp search_filter(nil, params), do: Filter.new(params)

  defp search_filter(landing_voivodeship, params),
    do: params |> Map.put("woj", Atom.to_string(landing_voivodeship)) |> Filter.new()

  defp heading(nil), do: "Powierzchnie magazynowe i produkcyjne w Polsce"
  defp heading(voivodeship), do: "Magazyny do wynajęcia: #{Voivodeships.name(voivodeship)}"

  defp search_seo(%{filter: filter, landing: nil, params: params}, _count) do
    indexable? = filter == %Filter{} and not Map.has_key?(params, "nieruchomosc")
    SEO.home(canonical_search_path(filter), robots(indexable?))
  end

  defp search_seo(%{filter: filter, landing: voivodeship, params: params}, count) do
    name = Voivodeships.name(voivodeship)
    indexable? = Filter.only_voivodeship?(filter) and not Map.has_key?(params, "nieruchomosc")

    SEO.page(%{
      title: "Magazyny do wynajęcia – woj. #{name}",
      description:
        "Powierzchnie magazynowe i produkcyjne w woj. #{name}: #{offer_count(count)}. Sprawdź dostępność i napisz bezpośrednio do właściciela.",
      canonical_path: landing_path(voivodeship),
      robots: robots(indexable?)
    })
  end

  defp canonical_search_path(%Filter{voivodeship: nil}), do: ~p"/"
  defp canonical_search_path(%Filter{voivodeship: voivodeship}), do: landing_path(voivodeship)

  defp robots(true), do: :index
  defp robots(false), do: :noindex

  defp offer_count(count) do
    count
    |> Measures.counted(%{one: "oferta", few: "oferty", many: "ofert"})
    |> String.replace("\u00A0", " ")
  end

  defp active_filter_count(filter), do: filter |> space_request_params() |> map_size()

  defp toggle_advanced_filters do
    [to: "#advanced-filters"]
    |> JS.toggle()
    |> JS.toggle(to: "#toggle-advanced-show-label")
    |> JS.toggle(to: "#toggle-advanced-hide-label")
    |> JS.toggle_attribute({"aria-expanded", "true", "false"}, to: "#toggle-advanced")
  end

  defp voivodeship_options do
    [
      %{value: nil, label: "Cała Polska"}
      | Enum.map(Voivodeships.all(), &%{value: &1.slug, label: &1.name})
    ]
  end

  defp area_options, do: [%{value: nil, label: "Dowolna"} | enum_options(:area)]

  defp availability_options do
    [%{value: nil, label: "Kiedykolwiek, także w budowie"} | enum_options(:availability)]
  end

  defp property_type_options do
    [
      %{value: nil, label: "Dowolny"}
      | Enum.map(
          Ecto.Enum.values(Property, :property_type),
          &%{value: &1, label: Property.property_type_label(&1)}
        )
    ]
  end

  defp clear_height_options, do: [%{value: nil, label: "Dowolna"} | enum_options(:clear_height)]

  defp sort_options, do: enum_options(:sort)

  defp enum_options(field) do
    Filter
    |> Ecto.Enum.values(field)
    |> Enum.map(&%{value: &1, label: option_label(field, &1)})
  end

  defp option_label(:area, :small_units), do: "Moduły do #{Measures.square_metres(2_000)}"
  defp option_label(:area, :from_2000), do: "od #{Measures.square_metres(2_000)}"
  defp option_label(:area, :from_5000), do: "od #{Measures.square_metres(5_000)}"
  defp option_label(:area, :from_10000), do: "od #{Measures.square_metres(10_000)}"
  defp option_label(:availability, move_in), do: MoveIn.label(move_in)
  defp option_label(:clear_height, :from_8), do: "od #{Measures.metres(8)}"
  defp option_label(:clear_height, :from_10), do: "od #{Measures.metres(10)}"
  defp option_label(:clear_height, :from_12), do: "od #{Measures.metres(12)}"
  defp option_label(:sort, :match), do: "Dopasowanie"
  defp option_label(:sort, :rent), do: "Czynsz: od najniższego"
  defp option_label(:sort, :area), do: "Powierzchnia: od największej"
  defp option_label(:sort, :date), do: "Termin: od najwcześniejszego"

  defp empty_message(%Filter{} = filter, 0 = _total_count) do
    if narrowed?(filter),
      do: "Żadna nieruchomość nie spełnia tych filtrów",
      else: "Brak nieruchomości."
  end

  defp empty_message(%Filter{}, _total_count),
    do: "Na tym obszarze mapy nie ma nieruchomości. Przesuń lub oddal mapę."

  defp narrowed?(%Filter{} = filter), do: %{filter | sort: %Filter{}.sort} != %Filter{}

  defp filter_change(%{filter: nil}, _filter), do: :arrival
  defp filter_change(%{clearing?: true}, _filter), do: :cleared
  defp filter_change(%{filter: filter}, filter), do: :same

  defp filter_change(%{filter: previous_filter}, filter) do
    if Filter.same_matches?(previous_filter, filter), do: :new_order, else: :new_matches
  end

  defp tell_map_points_changed(socket, :new_order, _previous_selected), do: socket

  defp tell_map_points_changed(socket, :same, previous_selected) do
    if selected_id(previous_selected) == selected_id(socket.assigns.selected),
      do: socket,
      else: push_points_changed(socket, :same)
  end

  defp tell_map_points_changed(socket, change, _previous_selected),
    do: push_points_changed(socket, change)

  defp push_points_changed(socket, change) do
    if connected?(socket) do
      filter = socket.assigns.filter

      push_map_points(socket, %{
        filter: filter,
        bounding_box: Properties.bounding_box(filter),
        selected: socket.assigns.selected,
        selected_point:
          socket.assigns.selected && map_point_with_card(socket, socket.assigns.selected),
        refit: change == :cleared
      })
    else
      socket
    end
  end

  defp tell_list_window_reset(socket, :arrival, _revealed), do: socket

  defp tell_list_window_reset(socket, _change, nil = _revealed),
    do: push_event(socket, "filters_changed", %{})

  defp tell_list_window_reset(socket, _change, %Property{} = _revealed), do: socket

  defp selected_id(nil), do: nil
  defp selected_id(%Property{id: id}), do: id

  defp focus_first_row_when_button_gone(
         %{assigns: %{window_start: 0}} = socket,
         %{"from" => "button"},
         [first_row | _rows]
       ) do
    push_event(socket, "focus_element", %{id: "select-" <> row_dom_id(first_row)})
  end

  defp focus_first_row_when_button_gone(socket, _params, _rows), do: socket

  defp restream_previous_selection(%{assigns: %{selected: nil}} = socket), do: socket

  defp restream_previous_selection(%{assigns: %{selected: previous}} = socket) do
    stream_insert(socket, :properties, previous, update_only: true)
  end

  defp search_params(%Filter{} = filter) do
    case Filter.to_params(filter) do
      filter_params when filter_params == %{} -> %{}
      filter_params -> %{"szukaj" => URI.encode_query(filter_params)}
    end
  end

  defp space_request_params(%Filter{} = filter) do
    Filter.to_params(%{filter | sort: %Filter{}.sort})
  end

  defp selected?(%Property{id: id}, %Property{id: id}), do: true
  defp selected?(_property, _selected), do: false

  defp swatch_classes(:available), do: "bg-brand ring-2 ring-white shadow-sm"

  defp swatch_classes(:under_construction),
    do: "bg-hatched border border-status-construction-border"

  defp swatch_classes(:planned),
    do: "bg-status-planned-bg border border-dashed border-status-planned-border"
end
