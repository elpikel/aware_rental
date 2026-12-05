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
  alias AwareRental.Properties.Property
  alias AwareRental.Voivodeships
  alias AwareRentalWeb.SEO

  @page_size 50

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:map_style_url, Application.fetch_env!(:aware_rental, :map_style_url))
     |> assign(:selected, nil)
     |> assign(:filter, nil)
     |> assign(:bounds, nil)
     |> assign(:pinned_id, nil)
     |> assign(:loaded, 0)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    landing_voivodeship = landing_voivodeship(socket.assigns.live_action, params)
    filter = search_filter(landing_voivodeship, params)
    previous_filter = socket.assigns.filter
    filter_changed? = filter != previous_filter

    candidate =
      Properties.get_published_property(params["nieruchomosc"]) ||
        kept_selection(socket, filter_changed?)

    socket =
      socket
      |> assign(:filter, filter)
      |> assign(:bounds, if(filter_changed?, do: nil, else: socket.assigns.bounds))
      |> assign(:selected, candidate)
      |> assign(:total_count, Properties.count_properties(filter, %{}))

    rows = first_page(socket)

    {:noreply,
     socket
     |> assign(:selected, selected_among(rows, candidate))
     |> show_first_page(rows)
     |> SEO.put(
       search_seo(
         %{filter: filter, landing: landing_voivodeship, params: params},
         socket.assigns.total_count
       )
     )
     |> assign(:landing_voivodeship, landing_voivodeship)
     |> assign(:advanced_open, Filter.advanced?(filter))
     |> assign(:form, filter |> Filter.changeset(%{}) |> to_form())
     |> tell_map_points_changed()
     |> tell_list_filters_changed(previous_filter, filter)}
  end

  @impl true
  def handle_event("filter", %{"filter" => form_params}, socket) when is_map(form_params) do
    {:noreply, patch_to_filter(socket, Filter.from_form(form_params))}
  end

  def handle_event("filter", _params, socket) do
    {:noreply, patch_to_filter(socket, %Filter{})}
  end

  def handle_event("select_property", params, socket) do
    case Properties.get_published_property(params["id"]) do
      nil -> {:noreply, socket}
      property -> {:noreply, select(socket, property, params["from"])}
    end
  end

  def handle_event("load_more", _params, %{assigns: assigns} = socket)
      when assigns.loaded < assigns.view_count do
    rows =
      Properties.list_properties(assigns.filter, %{
        limit: @page_size,
        offset: assigns.loaded,
        bounds: assigns.bounds,
        first_id: assigns.pinned_id
      })

    {:noreply,
     socket
     |> assign(:loaded, assigns.loaded + length(rows))
     |> stream(:properties, rows)}
  end

  def handle_event("load_more", _params, socket), do: {:noreply, socket}

  def handle_event("map_moved", params, socket) do
    case map_area(params) do
      nil ->
        {:noreply, socket}

      area ->
        socket = assign(socket, :bounds, area)

        {:noreply,
         socket
         |> show_first_page(first_page(socket))
         |> push_event("list_reset", %{reveal_first: false})}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} current={:search}>
      <div class="flex flex-1 flex-col bg-ground text-ink lg:min-h-0 lg:flex-row">
        <aside class="flex flex-col border-line bg-white lg:min-h-0 lg:w-[440px] lg:shrink-0 lg:border-r">
          <div id="list-scroll" class="flex flex-1 flex-col lg:min-h-0 lg:overflow-y-auto">
            <header
              id="filter-bar"
              phx-hook="FilterBar"
              data-scroller-id="list-scroll"
              class={[
                "z-10 grid shrink-0 gap-x-3 gap-y-4 border-b border-line bg-ground",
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

                    <.link
                      patch={~p"/"}
                      id="clear-filters"
                      class={[
                        "inline-flex min-h-11 items-center rounded-lg px-2 -mr-2 text-sm font-semibold text-muted",
                        "transition-colors duration-150 hover:bg-ground hover:text-ink",
                        "focus-visible:outline-2 focus-visible:outline-brand"
                      ]}
                    >
                      Wyczyść
                    </.link>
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

                <.results_count total_count={@total_count} view_count={@view_count} />
                <div id="sort-field" class="w-44 self-end sm:w-60">
                  <.select_field field={@form[:sort]} label="Sortowanie" options={sort_options()} />
                </div>
              </.form>
            </header>

            <p :if={@view_count == 0} id="properties-empty" class="px-6 py-8 text-sm text-muted">
              {empty_message(@filter, @total_count)}
            </p>

            <div
              id="properties"
              phx-update="stream"
              phx-viewport-bottom="load_more"
              class="shrink-0"
            >
              <div
                :for={{dom_id, property} <- @streams.properties}
                id={dom_id}
                data-selected={selected?(property, @selected)}
                class={[
                  "flex border-b border-line transition-colors duration-150",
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
                  class={[
                    "flex w-12 shrink-0 items-center justify-center text-muted transition-colors duration-150",
                    "hover:bg-brand-soft hover:text-ink",
                    "focus-visible:text-ink focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-brand"
                  ]}
                >
                  <.icon name="hero-chevron-right" class="size-5" />
                </.link>
              </div>
            </div>

            <div :if={@loaded < @view_count} class="shrink-0 border-b border-line px-4 py-4 sm:px-6">
              <button
                type="button"
                id="load-more"
                phx-click="load_more"
                class={[
                  "inline-flex min-h-11 w-full items-center justify-center gap-1.5 rounded-lg bg-white px-4",
                  "text-sm font-semibold text-ink ring-1 ring-line transition-colors duration-150",
                  "hover:bg-ground focus-visible:outline-2 focus-visible:outline-brand",
                  "phx-click-loading:opacity-60"
                ]}
              >
                Pokaż więcej <.icon name="hero-chevron-down" class="size-4" />
              </button>
            </div>

            <nav
              id="voivodeship-links"
              aria-labelledby="voivodeship-links-heading"
              class="shrink-0 border-t border-line px-4 py-5 sm:px-6"
            >
              <h2 id="voivodeship-links-heading" class="text-sm font-bold">
                Magazyny według województwa
              </h2>
              <ul class="mt-2 grid grid-cols-2 gap-x-4 text-sm">
                <li :for={voivodeship <- Voivodeships.all()}>
                  <.link
                    patch={landing_path(voivodeship.slug)}
                    id={"voivodeship-link-#{voivodeship.slug}"}
                    class={[
                      "inline-flex min-h-11 items-center text-muted underline-offset-4 transition-colors duration-150",
                      "hover:text-ink hover:underline",
                      "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
                    ]}
                  >
                    {voivodeship.name}
                  </.link>
                </li>
              </ul>
            </nav>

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
          class="bg-hatched relative min-h-[60vh] flex-1 lg:min-h-0"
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
                class="inline-flex size-5 shrink-0 items-center justify-center rounded-full bg-ink text-[0.625rem] font-bold text-white ring-2 ring-white"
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
    <span class="block font-bold" data-role="name">{@property.name}</span>
    <span class="mt-0.5 block text-sm text-muted" data-role="location">
      {@property.town} · {Voivodeships.name(@property.voivodeship)}
    </span>
    <span class="mt-2 block">
      <.status_pill status={@property.status} />
    </span>
    <span class="mt-2 flex flex-wrap gap-x-4 gap-y-1 text-sm">
      <span data-role="total-area">Całkowita: {format_area(@property.total_area_m2)}</span>
      <span data-role="available-area">
        Dostępne: {format_area(@property.available_area_m2)}
      </span>
    </span>
    """
  end

  attr :total_count, :integer, required: true
  attr :view_count, :integer, required: true

  defp results_count(assigns) do
    ~H"""
    <span
      id="results-count"
      class="self-end truncate pb-3 text-sm font-semibold whitespace-nowrap text-muted"
      phx-no-format
    ><%= if @view_count < @total_count do %><span data-role="results-label">Wyniki: </span>{Measures.whole_number(@view_count)}<span data-role="results-on-map"> na mapie</span><span data-role="results-bracket"> (</span><span data-role="results-total">z {Measures.whole_number(@total_count)}</span><span data-role="results-bracket">)</span><% else %>Wyniki: {Measures.whole_number(@total_count)}<% end %></span>
    """
  end

  defp select(socket, %Property{} = property, "map") do
    socket
    |> assign(:selected, property)
    |> then(&show_first_page(&1, first_page(&1)))
    |> push_event("list_reset", %{reveal_first: true})
    |> push_event("property_selected", map_point(property))
  end

  defp select(socket, %Property{} = property, _from_row) do
    socket
    |> restream_previous_selection()
    |> assign(:selected, property)
    |> stream_insert(:properties, property, update_only: true)
    |> push_event("property_selected", map_point(property))
  end

  defp first_page(%{assigns: assigns}) do
    Properties.list_properties(assigns.filter, %{
      limit: @page_size,
      offset: 0,
      bounds: assigns.bounds,
      first_id: selected_id_or_nil(assigns.selected)
    })
  end

  defp show_first_page(socket, rows) do
    socket
    |> assign(:pinned_id, selected_id_or_nil(socket.assigns.selected))
    |> assign(:loaded, length(rows))
    |> assign(:view_count, view_count(socket.assigns))
    |> stream(:properties, rows, reset: true)
  end

  defp view_count(%{bounds: nil, total_count: total_count}), do: total_count

  defp view_count(%{bounds: bounds, filter: filter}),
    do: Properties.count_properties(filter, %{bounds: bounds})

  defp kept_selection(_socket, true = _filter_changed?), do: nil
  defp kept_selection(socket, false = _filter_changed?), do: socket.assigns.selected

  defp selected_among([%Property{id: id} = row | _rows], %Property{id: id}), do: row
  defp selected_among(_rows, _candidate), do: nil

  defp map_area(%{"west" => west, "south" => south, "east" => east, "north" => north}),
    do: MapArea.new(%{west: west, south: south, east: east, north: north})

  defp map_area(_params), do: nil

  defp patch_to_filter(socket, %Filter{} = filter) do
    push_patch(socket, to: search_path(filter))
  end

  defp search_path(%Filter{} = filter) do
    if Filter.only_voivodeship?(filter),
      do: landing_path(filter.voivodeship),
      else: ~p"/?#{Filter.to_params(filter)}"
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

  defp tell_map_points_changed(socket) do
    if connected?(socket) do
      filter = socket.assigns.filter

      push_map_points(socket, %{
        filter: filter,
        bounding_box: Properties.bounding_box(filter),
        selected: socket.assigns.selected
      })
    else
      socket
    end
  end

  defp tell_list_filters_changed(socket, nil, _filter), do: socket
  defp tell_list_filters_changed(socket, filter, filter), do: socket

  defp tell_list_filters_changed(socket, _previous_filter, _filter),
    do: push_event(socket, "filters_changed", %{})

  defp selected_id_or_nil(nil), do: nil
  defp selected_id_or_nil(%Property{id: id}), do: id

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
