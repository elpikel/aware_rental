defmodule AwareRentalWeb.Panel.OverviewLive do
  @moduledoc false
  use AwareRentalWeb, :live_view

  import AwareRentalWeb.DemandComponents
  import AwareRentalWeb.FormComponents
  import AwareRentalWeb.PropertyComponents

  alias AwareRental.Inquiries
  alias AwareRental.Measures
  alias AwareRental.Properties
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.SpaceRequests
  alias AwareRental.Voivodeships

  @first_properties_shown 4
  @matched_requests_shown 3
  @demand_groups [:voivodeship, :area, :move_in, :requirement]

  @impl true
  def mount(_params, _session, socket) do
    properties = Properties.list_owner_properties(socket.assigns.current_scope)

    {:ok,
     socket
     |> assign(:page_title, "Panel właściciela")
     |> assign(:today, Date.utc_today())
     |> assign(:property_count, length(properties))
     |> assign(:show_all, length(properties) <= @first_properties_shown)
     |> assign(:completion_forms, %{})
     |> close_unit_editor()
     |> assign_summary()
     |> assign_demand_blocks()
     |> show_properties(Enum.take(properties, @first_properties_shown))}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    status = Property.status_from_param(params["status"])
    offers = Properties.list_owner_offers(socket.assigns.current_scope, status)

    {:noreply,
     socket
     |> assign(:offers_status, status)
     |> assign(:offers_filter_form, to_form(%{"status" => to_string(status)}))
     |> stream(:offers, offers, reset: true)}
  end

  @impl true
  def handle_event("show_all_properties", _params, socket) do
    properties = Properties.list_owner_properties(socket.assigns.current_scope)

    {:noreply,
     socket
     |> assign(:show_all, true)
     |> assign(:property_count, length(properties))
     |> show_properties(properties)}
  end

  def handle_event("filter_offers", params, socket) do
    {:noreply, push_patch(socket, to: offers_path(Property.status_from_param(params["status"])))}
  end

  def handle_event("confirm_availability", params, socket) do
    when_found(socket, fn ->
      scope = socket.assigns.current_scope

      case Properties.confirm_availability(scope, params["property_id"], socket.assigns.today) do
        {:ok, property} ->
          {:noreply,
           socket
           |> refresh_property(property.id)
           |> put_flash(:info, "Potwierdzono dostępność.")}

        {:error, :not_available} ->
          {:noreply,
           put_flash(
             socket,
             :error,
             "Dostępność potwierdzisz tylko dla obiektu dostępnego od zaraz."
           )}
      end
    end)
  end

  def handle_event("set_completion_date", params, socket) do
    when_found(socket, fn ->
      scope = socket.assigns.current_scope
      property_id = params["property_id"]

      case Properties.set_completion_date(scope, property_id, completion_params(params)) do
        {:ok, property} ->
          {:noreply,
           socket
           |> update(:completion_forms, &Map.delete(&1, property.id))
           |> refresh_property(property.id)
           |> put_flash(:info, "Zapisano termin oddania.")}

        {:error, %Ecto.Changeset{data: %Property{id: id}} = changeset} ->
          {:noreply,
           socket
           |> update(:completion_forms, &Map.put(&1, id, completion_form(changeset, id)))
           |> refresh_property(id)}
      end
    end)
  end

  def handle_event("new_unit", params, socket) do
    when_found(socket, fn ->
      property =
        Properties.get_owner_property!(socket.assigns.current_scope, params["property_id"])

      {:noreply, open_unit_editor(socket, %Unit{property_id: property.id, status: :available})}
    end)
  end

  def handle_event("edit_unit", params, socket) do
    when_found(socket, fn ->
      unit = Properties.get_owner_unit!(socket.assigns.current_scope, params["unit_id"])
      {:noreply, open_unit_editor(socket, unit)}
    end)
  end

  def handle_event("validate_unit", params, socket) do
    case socket.assigns.editing_unit do
      %Unit{} = unit ->
        changeset =
          unit
          |> Properties.change_unit(unit_params(params))
          |> Map.put(:action, :validate)

        {:noreply, assign(socket, :unit_form, to_form(changeset))}

      nil ->
        {:noreply, socket}
    end
  end

  def handle_event("save_unit", _params, %{assigns: %{editing_unit: nil}} = socket),
    do: {:noreply, socket}

  def handle_event("save_unit", params, socket) do
    when_found(socket, fn ->
      case save_unit(socket.assigns, unit_params(params)) do
        {:ok, unit} ->
          {:noreply,
           socket
           |> close_unit_editor()
           |> refresh_property(unit.property_id)
           |> assign_summary()
           |> put_flash(:info, "Zapisano moduł.")}

        {:error, changeset} ->
          {:noreply, assign(socket, :unit_form, to_form(changeset))}
      end
    end)
  end

  def handle_event("delete_unit", _params, socket) do
    when_found(socket, fn ->
      case socket.assigns.editing_unit do
        %Unit{id: unit_id} when not is_nil(unit_id) ->
          {:ok, unit} = Properties.delete_unit(socket.assigns.current_scope, unit_id)

          {:noreply,
           socket
           |> close_unit_editor()
           |> refresh_property(unit.property_id)
           |> assign_summary()
           |> put_flash(:info, "Usunięto moduł.")}

        _no_saved_unit ->
          {:noreply, close_unit_editor(socket)}
      end
    end)
  end

  def handle_event("cancel_unit", _params, socket) do
    {:noreply, close_unit_editor(socket)}
  end

  def handle_event("delete_draft", params, socket) do
    when_found(socket, fn ->
      case Properties.delete_draft(socket.assigns.current_scope, params["property_id"]) do
        {:ok, draft} ->
          {:noreply,
           socket
           |> update(:property_count, &(&1 - 1))
           |> update(:shown_property_ids, &MapSet.delete(&1, draft.id))
           |> stream_delete(:properties, draft)
           |> put_flash(:info, "Usunięto szkic.")}

        {:error, :published} ->
          {:noreply, put_flash(socket, :error, "Opublikowanej nieruchomości nie usuniesz.")}
      end
    end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.panel flash={@flash} current_scope={@current_scope} current={:overview}>
      <div class="flex-1 bg-ground text-ink">
        <div class="mx-auto max-w-6xl px-4 py-6 sm:px-8 lg:py-10">
          <div class="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
            <div>
              <p id="owner-name" class="text-sm font-semibold text-muted">
                {@current_scope.owner.name}
              </p>
              <h1 class="mt-1 text-3xl font-extrabold leading-tight sm:text-4xl">
                Twoja powierzchnia w jednym widoku
              </h1>
            </div>
            <div class="flex shrink-0 flex-col gap-2 self-start sm:flex-row sm:self-auto">
              <.button_link
                id="import-file-link"
                navigate={~p"/panel/zrodla-danych"}
                variant={:secondary}
                size={:small}
              >
                <.icon name="hero-arrow-up-tray" class="size-4" /> Import CSV lub Excel
              </.button_link>
              <.button_link
                id="connect-api-link"
                navigate={~p"/panel/zrodla-danych#api"}
                variant={:secondary}
                size={:small}
              >
                <.icon name="hero-link" class="size-4" /> Podłącz API lub CRM
              </.button_link>
              <.button_link
                id="add-property-button"
                navigate={~p"/panel/nieruchomosci/nowa"}
                size={:small}
              >
                <.icon name="hero-plus" class="size-4" /> Dodaj nieruchomość
              </.button_link>
            </div>
          </div>
          <p id="overview-intro" class="mt-3 max-w-2xl leading-relaxed text-muted">
            Każdy pasek to jedna nieruchomość. Każdy blok to jeden moduł, w skali jego powierzchni.
          </p>

          <dl id="summary" class="mt-8 grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-6">
            <div
              :for={tile <- summary_tiles(@summary)}
              data-role={tile.role}
              class={[
                "rounded-xl p-4 shadow-sm ring-1",
                if(tile.highlight?,
                  do: "bg-brand-soft ring-brand/40",
                  else: "bg-white ring-line"
                )
              ]}
            >
              <dt data-role="label" class="text-xs font-semibold text-muted">{tile.label}</dt>
              <dd data-role="value" class="mt-1 text-2xl font-extrabold">{tile.value}</dd>
            </div>
          </dl>

          <section
            id="billing-and-rents"
            aria-label="Rozliczenie i stawki"
            class="mt-6 grid overflow-hidden rounded-xl shadow-sm ring-1 ring-line md:grid-cols-2"
          >
            <div id="billing" class="bg-white p-5 sm:p-6">
              <h2 class="font-bold">Zapytania trafiają prosto do Twojego działu najmu</h2>
              <p class="mt-1 text-sm leading-relaxed text-muted">
                Bez pośrednika po drodze. Rozliczenie: [MODEL OPŁAT]. Najemca nie płaci nic.
              </p>
            </div>
            <div
              id="rents"
              class="flex flex-col items-start gap-3 bg-brand-soft p-5 sm:p-6"
            >
              <h2 class="font-bold">Podaj stawki czynszu</h2>
              <%= if @summary.without_rent > 0 do %>
                <p class="text-sm leading-relaxed text-ink">
                  Najemcy mogą filtrować i sortować po cenie. Oferta bez stawki wypada z takich wyników.
                </p>
                <p id="missing-rents-count" class="text-sm font-semibold text-brand-strong">
                  Brakuje stawek: {@summary.without_rent}
                </p>
                <.button_link
                  id="fill-rents-link"
                  navigate={~p"/panel/stawki"}
                  variant={:dark}
                  size={:small}
                >
                  Uzupełnij stawki
                </.button_link>
              <% else %>
                <p id="all-rents-given" class="text-sm leading-relaxed text-ink">
                  Wszystkie oferty mają stawkę.
                </p>
              <% end %>
            </div>
          </section>

          <div class={[
            "mt-8 grid grid-cols-1 gap-6",
            @demand_side? && "lg:grid-cols-[minmax(0,1fr)_20rem]"
          ]}>
            <div class="min-w-0">
              <ul
                id="occupancy-legend"
                aria-label="Legenda"
                class="flex flex-wrap gap-x-5 gap-y-2 text-sm text-muted"
              >
                <li
                  :for={status <- Unit.statuses()}
                  id={"legend-#{status}"}
                  class="flex items-center gap-2"
                >
                  <span aria-hidden="true" class={["size-4 shrink-0 rounded", block_classes(status)]}></span>
                  {Unit.status_label(status)}
                </li>
              </ul>

              <div
                :if={@property_count == 0}
                class="mt-6 flex flex-col items-start gap-4 rounded-xl bg-white p-6 shadow-sm ring-1 ring-line"
              >
                <p id="no-properties" class="text-muted">Nie masz jeszcze żadnej nieruchomości.</p>
                <.button_link
                  id="no-properties-add-property"
                  navigate={~p"/panel/nieruchomosci/nowa"}
                  variant={:dark}
                  size={:small}
                >
                  Dodaj pierwszą nieruchomość
                </.button_link>
              </div>

              <div id="owner-properties" phx-update="stream" class="mt-6 flex flex-col gap-4">
                <article
                  :for={{dom_id, property} <- @streams.properties}
                  id={dom_id}
                  class="rounded-xl bg-white p-5 shadow-sm ring-1 ring-line sm:p-6"
                >
                  <div class="flex flex-col gap-4 md:flex-row md:items-start md:justify-between">
                    <.main_photo_image
                      property={property}
                      id={"property-thumbnail-#{property.id}"}
                      loading="lazy"
                      width="88"
                      height="60"
                      class="h-[60px] w-[88px] shrink-0 rounded-lg object-cover ring-1 ring-line"
                    />
                    <div :if={!Property.published?(property)} class="min-w-0 md:flex-1">
                      <h2 class="flex flex-wrap items-center gap-2 text-lg font-bold leading-snug">
                        <span id={"draft-name-#{property.id}"}>{property.name}</span>
                        <span
                          id={"draft-pill-#{property.id}"}
                          class="inline-block rounded-full bg-ground px-2.5 py-0.5 text-xs font-semibold text-muted ring-1 ring-line"
                        >
                          Szkic
                        </span>
                      </h2>
                      <p class="mt-1 text-sm text-muted">Niewidoczny dla najemców do publikacji.</p>
                    </div>

                    <div :if={Property.published?(property)} class="min-w-0 md:flex-1">
                      <h2 class="flex flex-wrap items-center gap-x-3 gap-y-1 text-lg font-bold leading-snug">
                        <.link
                          navigate={property_path(property)}
                          id={"property-link-#{property.id}"}
                          class={[
                            "underline-offset-4 transition-colors duration-150 hover:text-brand-strong hover:underline",
                            "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
                          ]}
                        >
                          {property.name}
                        </.link>
                        <.link
                          navigate={~p"/panel/nieruchomosci/#{property.id}/edytuj"}
                          id={"edit-property-#{property.id}"}
                          class={[
                            "inline-flex min-h-11 items-center gap-1 rounded-lg px-2 text-sm font-semibold text-muted",
                            "transition-colors duration-150 hover:bg-ground hover:text-ink",
                            "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
                          ]}
                        >
                          <.icon name="hero-pencil-square" class="size-4" /> Edytuj
                        </.link>
                      </h2>
                      <p id={"property-figures-#{property.id}"} class="mt-1 text-sm text-muted">
                        {format_area(property.total_area_m2)}.
                        <strong
                          :if={property.available_area_m2}
                          data-role="free-area"
                          class="font-bold text-ink"
                        >
                          {format_area(property.available_area_m2)} wolne.
                        </strong>
                        <span data-role="status-line">{status_line(property, @today)}</span>
                      </p>
                    </div>

                    <div
                      :if={!Property.published?(property)}
                      class="flex shrink-0 flex-col gap-2 sm:flex-row"
                    >
                      <.button_link
                        id={"continue-draft-#{property.id}"}
                        navigate={~p"/panel/nieruchomosci/#{property.id}/edytuj"}
                        variant={:dark}
                        size={:small}
                      >
                        Dokończ
                      </.button_link>
                      <.action_button
                        id={"delete-draft-#{property.id}"}
                        phx-click="delete_draft"
                        phx-value-property_id={property.id}
                        data-confirm="Usunąć ten szkic?"
                        variant={:secondary}
                        size={:small}
                      >
                        Usuń szkic
                      </.action_button>
                    </div>

                    <div :if={Property.published?(property)} class="shrink-0">
                      <%= if Property.completion_date_settable?(property) do %>
                        <.completion_date_form
                          property={property}
                          form={Map.get(@completion_forms, property.id, completion_form(property))}
                          today={@today}
                        />
                      <% else %>
                        <.action_button
                          id={"confirm-availability-#{property.id}"}
                          phx-click="confirm_availability"
                          phx-value-property_id={property.id}
                          variant={confirm_variant(property, @today)}
                          size={:small}
                          disabled={property.availability_confirmed_on == @today}
                        >
                          {confirm_label(property, @today)}
                        </.action_button>
                      <% end %>
                    </div>
                  </div>

                  <div
                    :if={Property.published?(property)}
                    id={"occupancy-#{property.id}"}
                    role="group"
                    aria-label={"Moduły: #{property.name}"}
                    class="mt-4 flex flex-wrap gap-1.5"
                  >
                    <%= if property.units == [] do %>
                      <div
                        id={"property-block-#{property.id}"}
                        data-role="block"
                        style={"flex-grow: #{property.total_area_m2}"}
                        class={[
                          block_layout_classes(),
                          block_classes(property_block_status(property))
                        ]}
                      >
                        <span data-role="area" class="font-bold">
                          {format_area(property.total_area_m2)}
                        </span>
                        <span data-role="caption" class="truncate">{status_label(property.status)}</span>
                      </div>
                    <% else %>
                      <button
                        :for={unit <- property.units}
                        type="button"
                        id={"unit-#{unit.id}"}
                        data-role="block"
                        phx-click="edit_unit"
                        phx-value-unit_id={unit.id}
                        aria-label={unit_button_label(unit)}
                        style={"flex-grow: #{unit.area_m2}"}
                        class={[
                          block_layout_classes(),
                          block_classes(unit.status),
                          "text-left transition duration-150 hover:-translate-y-px hover:shadow-md",
                          "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand-strong"
                        ]}
                      >
                        <span data-role="area" class="font-bold">{format_area(unit.area_m2)}</span>
                        <span data-role="caption" class="truncate">
                          {Unit.status_label(unit.status)}
                        </span>
                        <span :if={unit.tenant_name} data-role="tenant" class="truncate">
                          {unit.tenant_name}
                        </span>
                        <span :if={unit.lease_end} data-role="lease-end" class="truncate opacity-80">
                          do {format_month(unit.lease_end)}
                        </span>
                      </button>
                    <% end %>
                  </div>

                  <.action_button
                    :if={Property.published?(property)}
                    id={"add-unit-#{property.id}"}
                    phx-click="new_unit"
                    phx-value-property_id={property.id}
                    variant={:secondary}
                    size={:small}
                    class="mt-4"
                  >
                    <.icon name="hero-plus" class="size-4" /> Dodaj moduł
                  </.action_button>
                </article>
              </div>

              <div :if={!@show_all} class="mt-6 flex justify-center">
                <.action_button
                  id="show-all-properties"
                  phx-click="show_all_properties"
                  variant={:secondary}
                >
                  Pokaż wszystkie {@property_count} nieruchomości
                </.action_button>
              </div>
            </div>

            <aside
              :if={@demand_side?}
              aria-label="Popyt najemców"
              class="flex flex-col gap-4 self-start"
            >
              <section
                :if={@matched_requests?}
                id="matched-requests-block"
                aria-labelledby="matched-requests-block-heading"
                class="rounded-xl bg-white p-5 shadow-sm ring-1 ring-line"
              >
                <h2 id="matched-requests-block-heading" class="font-bold">
                  Najemcy szukający takiej powierzchni jak Twoja
                </h2>
                <ul
                  id="matched-requests-block-list"
                  phx-update="stream"
                  class="mt-1 divide-y divide-line"
                >
                  <.matched_request
                    :for={{dom_id, request} <- @streams.matched_requests}
                    id={dom_id}
                    request={request}
                  />
                </ul>
                <.link
                  :if={@more_matched_requests?}
                  id="matched-requests-all"
                  navigate={~p"/panel/popyt#matched-requests"}
                  class={[
                    "mt-2 inline-flex min-h-11 items-center gap-1 text-sm font-semibold text-brand-strong",
                    "underline-offset-4 hover:underline",
                    "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
                  ]}
                >
                  Zobacz wszystkie <.icon name="hero-arrow-right" class="size-4" />
                </.link>
              </section>

              <section
                :if={@demand_top_rows != []}
                id="demand-block"
                aria-labelledby="demand-block-heading"
                class="rounded-xl bg-white p-5 shadow-sm ring-1 ring-line"
              >
                <h2 id="demand-block-heading" class="font-bold">Czego szukają najemcy</h2>
                <p class="mt-1 text-sm text-muted">Udział w zapotrzebowaniach z ostatnich 30 dni</p>
                <ul class="mt-2">
                  <.demand_row
                    :for={top <- @demand_top_rows}
                    id={"demand-block-#{top.group}"}
                    group={top.group}
                    row={top.row}
                  />
                </ul>
                <.link
                  id="demand-link"
                  navigate={~p"/panel/popyt"}
                  class={[
                    "mt-2 inline-flex min-h-11 items-center gap-1 text-sm font-semibold text-brand-strong",
                    "underline-offset-4 hover:underline",
                    "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
                  ]}
                >
                  Zobacz popyt <.icon name="hero-arrow-right" class="size-4" />
                </.link>
              </section>
            </aside>
          </div>

          <section id="oferty" aria-labelledby="offers-heading" class="mt-12 scroll-mt-6">
            <div class="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
              <div>
                <h2 id="offers-heading" class="text-2xl font-extrabold">Wszystkie Twoje oferty</h2>
                <p class="mt-1 text-sm text-muted">Także w budowie i planowane</p>
              </div>
              <div class="flex flex-col gap-3 sm:flex-row sm:items-end">
                <.form
                  for={@offers_filter_form}
                  id="offers-filter"
                  phx-change="filter_offers"
                  class="sm:w-56"
                >
                  <.select_field
                    field={@offers_filter_form[:status]}
                    label="Status"
                    options={offers_status_options()}
                  />
                </.form>
                <.button_link
                  id="export-offers"
                  href={export_path(@offers_status)}
                  variant={:secondary}
                  size={:small}
                >
                  <.icon name="hero-arrow-down-tray" class="size-4" /> Eksport
                </.button_link>
              </div>
            </div>

            <div class="mt-4 overflow-x-auto rounded-xl bg-white shadow-sm ring-1 ring-line">
              <table id="offers-table" class="w-full min-w-[44rem] text-left text-sm">
                <thead class="border-b border-line text-xs font-semibold text-muted">
                  <tr>
                    <th scope="col" class="px-4 py-3">Nieruchomość</th>
                    <th scope="col" class="px-4 py-3">Województwo</th>
                    <th scope="col" class="px-4 py-3 text-right">Całkowita</th>
                    <th scope="col" class="px-4 py-3 text-right">Dostępne</th>
                    <th scope="col" class="px-4 py-3 text-right">Czynsz</th>
                    <th scope="col" class="px-4 py-3">Status</th>
                  </tr>
                </thead>
                <tbody id="offers" phx-update="stream" class="divide-y divide-line">
                  <tr id="no-offers" class="hidden only:table-row">
                    <td colspan="6" class="px-4 py-6 text-center text-muted">
                      Brak ofert o tym statusie.
                    </td>
                  </tr>
                  <tr
                    :for={{dom_id, offer} <- @streams.offers}
                    id={dom_id}
                    class="transition-colors duration-150 hover:bg-ground"
                  >
                    <td data-role="name" class="px-4 py-3 font-semibold">
                      <.link
                        navigate={property_path(offer)}
                        id={"offer-link-#{offer.id}"}
                        class={[
                          "underline-offset-4 hover:text-brand-strong hover:underline",
                          "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
                        ]}
                      >
                        {offer.name}
                      </.link>
                    </td>
                    <td data-role="voivodeship" class="px-4 py-3">
                      {Voivodeships.name(offer.voivodeship)}
                    </td>
                    <td data-role="total-area" class="px-4 py-3 text-right whitespace-nowrap">
                      {format_area(offer.total_area_m2)}
                    </td>
                    <td data-role="available-area" class="px-4 py-3 text-right whitespace-nowrap">
                      {format_area(offer.available_area_m2)}
                    </td>
                    <td data-role="rent" class="px-4 py-3 text-right whitespace-nowrap">
                      {format_rent(offer.base_rent_eur_m2)}
                    </td>
                    <td class="px-4 py-3"><.status_pill status={offer.status} /></td>
                  </tr>
                </tbody>
              </table>
            </div>
          </section>
        </div>
      </div>

      <div
        :if={@unit_form}
        id="unit-editor"
        phx-window-keydown="cancel_unit"
        phx-key="escape"
        class="fixed inset-0 z-40 flex items-end justify-center bg-ink/50 p-4 sm:items-center"
      >
        <section
          role="dialog"
          aria-modal="true"
          aria-labelledby="unit-editor-title"
          class="max-h-full w-full max-w-lg overflow-y-auto rounded-xl bg-white p-6 shadow-lg"
        >
          <h2 id="unit-editor-title" class="text-xl font-extrabold">
            {if @editing_unit.id, do: "Edytuj moduł", else: "Nowy moduł"}
          </h2>
          <.form
            for={@unit_form}
            id="unit-form"
            phx-change="validate_unit"
            phx-submit="save_unit"
            class="mt-5 grid grid-cols-1 gap-4 sm:grid-cols-2"
          >
            <.text_field
              field={@unit_form[:label]}
              label="Oznaczenie"
              maxlength={Unit.max_length(:label)}
            />
            <.text_field
              field={@unit_form[:area_m2]}
              type="number"
              label="Powierzchnia (m²)"
              min="1"
              inputmode="numeric"
            />
            <.select_field field={@unit_form[:status]} label="Status" options={status_options()} />
            <.text_field field={@unit_form[:lease_end]} type="month" label="Koniec umowy" />
            <.text_field
              field={@unit_form[:tenant_name]}
              label="Najemca (opcjonalnie)"
              maxlength={Unit.max_length(:tenant_name)}
              class="sm:col-span-2"
            />
            <div class="mt-2 flex flex-col-reverse gap-3 sm:col-span-2 sm:flex-row sm:items-center">
              <.action_button
                :if={@editing_unit.id}
                id="delete-unit"
                phx-click="delete_unit"
                data-confirm="Usunąć ten moduł?"
                variant={:secondary}
                class="sm:mr-auto"
              >
                Usuń
              </.action_button>
              <.action_button
                id="cancel-unit"
                phx-click="cancel_unit"
                variant={:secondary}
                class={!@editing_unit.id && "sm:ml-auto"}
              >
                Anuluj
              </.action_button>
              <.submit_button id="save-unit" phx-disable-with="Zapisywanie…">Zapisz</.submit_button>
            </div>
          </.form>
        </section>
      </div>
    </Layouts.panel>
    """
  end

  attr :property, Property, required: true
  attr :form, Phoenix.HTML.Form, required: true
  attr :today, Date, required: true

  defp completion_date_form(assigns) do
    ~H"""
    <.form
      for={@form}
      id={"completion-form-#{@property.id}"}
      phx-submit="set_completion_date"
      class="flex flex-col gap-2 sm:flex-row sm:items-end"
    >
      <input type="hidden" name="property_id" value={@property.id} />
      <.text_field
        field={@form[:completion_date]}
        type="date"
        label="Termin oddania"
        min={Date.to_iso8601(@today)}
      />
      <.submit_button
        id={"set-completion-date-#{@property.id}"}
        variant={:secondary}
        size={:small}
      >
        Ustaw termin oddania
      </.submit_button>
    </.form>
    """
  end

  defp when_found(socket, action) do
    action.()
  rescue
    Ecto.NoResultsError -> {:noreply, put_flash(socket, :error, "Nie znaleziono.")}
  end

  defp save_unit(%{editing_unit: %Unit{id: nil, property_id: property_id}} = assigns, attrs),
    do: Properties.create_unit(assigns.current_scope, property_id, attrs)

  defp save_unit(%{editing_unit: %Unit{id: unit_id}} = assigns, attrs),
    do: Properties.update_unit(assigns.current_scope, unit_id, attrs)

  defp open_unit_editor(socket, %Unit{} = unit) do
    socket
    |> assign(:editing_unit, unit)
    |> assign(:unit_form, unit |> Properties.change_unit() |> to_form())
  end

  defp close_unit_editor(socket) do
    socket
    |> assign(:editing_unit, nil)
    |> assign(:unit_form, nil)
  end

  defp show_properties(socket, properties) do
    socket
    |> assign(:shown_property_ids, MapSet.new(properties, & &1.id))
    |> stream(:properties, properties, reset: true)
  end

  defp refresh_property(socket, property_id) do
    property = Properties.get_owner_property!(socket.assigns.current_scope, property_id)

    socket
    |> refresh_property_card(property)
    |> refresh_offer(property)
  end

  defp refresh_property_card(socket, %Property{} = property) do
    if MapSet.member?(socket.assigns.shown_property_ids, property.id),
      do: stream_insert(socket, :properties, property),
      else: socket
  end

  defp refresh_offer(socket, %Property{} = property) do
    if Property.published?(property) and socket.assigns.offers_status in [nil, property.status],
      do: stream_insert(socket, :offers, property),
      else: socket
  end

  defp offers_path(nil), do: ~p"/panel"
  defp offers_path(status), do: ~p"/panel?#{%{status: status}}"

  defp export_path(nil), do: ~p"/panel/oferty.csv"
  defp export_path(status), do: ~p"/panel/oferty.csv?#{%{status: status}}"

  defp offers_status_options do
    [%{value: "", label: "Wszystkie statusy"}] ++
      Enum.map(Property.statuses(), &%{value: &1, label: status_label(&1)})
  end

  defp format_rent(nil), do: "—"
  defp format_rent(%Decimal{} = rent), do: Measures.with_unit(Measures.money(rent), "€/m²")

  defp unit_button_label(%Unit{} = unit) do
    [
      format_area(unit.area_m2),
      Unit.status_label(unit.status),
      unit.tenant_name,
      unit.lease_end && "do #{format_month(unit.lease_end)}",
      "Edytuj moduł"
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(", ")
  end

  defp assign_demand_blocks(socket) do
    matched_requests =
      Inquiries.list_owner_matched_requests(socket.assigns.current_scope, %{
        limit: @matched_requests_shown + 1
      })

    demand_top_rows =
      %{voivodeship: nil, period: :days_30}
      |> SpaceRequests.demand_summary()
      |> top_rows()

    socket
    |> assign(:matched_requests?, matched_requests != [])
    |> assign(:more_matched_requests?, length(matched_requests) > @matched_requests_shown)
    |> assign(:demand_top_rows, demand_top_rows)
    |> assign(:demand_side?, matched_requests != [] or demand_top_rows != [])
    |> stream_configure(:matched_requests, dom_id: &"matched-request-#{&1.inquiry_id}")
    |> stream(:matched_requests, Enum.take(matched_requests, @matched_requests_shown))
  end

  defp top_rows(%{groups: groups}) do
    rows_by_group = Map.new(groups, &{&1.key, &1.rows})

    @demand_groups
    |> Enum.filter(&(Map.get(rows_by_group, &1, []) != []))
    |> Enum.map(&%{group: &1, row: top_row(Map.fetch!(rows_by_group, &1))})
  end

  defp top_row(rows) do
    rows
    |> Enum.reject(&(&1.label_key == :other))
    |> Enum.max_by(& &1.count)
  end

  defp assign_summary(socket) do
    scope = socket.assigns.current_scope

    assign(
      socket,
      :summary,
      Map.merge(Properties.owner_summary(scope), Inquiries.owner_counts(scope))
    )
  end

  defp unit_params(%{"unit" => %{} = unit_params}), do: unit_params
  defp unit_params(_params), do: %{}

  defp completion_params(%{"completion" => %{} = completion_params}), do: completion_params
  defp completion_params(_params), do: %{}

  defp completion_form(%Property{} = property) do
    to_form(%{"completion_date" => property.completion_date},
      as: :completion,
      id: "completion-#{property.id}"
    )
  end

  defp completion_form(%Ecto.Changeset{} = changeset, property_id) do
    to_form(changeset, as: :completion, id: "completion-#{property_id}")
  end

  defp summary_tiles(summary) do
    [
      %{
        role: "properties",
        label: "Nieruchomości",
        value: Measures.whole_number(summary.properties),
        highlight?: false
      },
      %{
        role: "available",
        label: "Dostępne",
        value: Measures.square_metres(summary.available_m2),
        highlight?: true
      },
      %{
        role: "views",
        label: "Wyświetlenia ofert",
        value: Measures.whole_number(summary.views),
        highlight?: false
      },
      %{
        role: "inquiries",
        label: "Zapytania",
        value: Measures.whole_number(summary.inquiries),
        highlight?: false
      },
      %{
        role: "qualified",
        label: "Zakwalifikowane",
        value: Measures.whole_number(summary.qualified),
        highlight?: false
      },
      %{
        role: "visits",
        label: "Wizyty na miejscu",
        value: Measures.whole_number(summary.visits),
        highlight?: false
      }
    ]
  end

  defp status_line(%Property{} = property, today) do
    if Property.completion_date_settable?(property),
      do: completion_line(property.completion_date),
      else: confirmation_line(property, Properties.availability_staleness(property, today))
  end

  defp completion_line(nil), do: "Termin oddania jeszcze nieustalony."
  defp completion_line(%Date{} = date), do: "Termin oddania #{format_date(date)}."

  defp confirmation_line(_property, %{days: nil}), do: "Dostępność jeszcze niepotwierdzona."
  defp confirmation_line(_property, %{stale?: true, days: 1}), do: "Bez potwierdzenia od 1 dnia."

  defp confirmation_line(_property, %{stale?: true, days: days}),
    do: "Bez potwierdzenia od #{days} dni."

  defp confirmation_line(%Property{availability_confirmed_on: confirmed_on}, %{stale?: false}),
    do: "Potwierdzono #{format_date(confirmed_on)}."

  defp confirm_label(%Property{availability_confirmed_on: today}, today), do: "Potwierdzono dziś"

  defp confirm_label(%Property{} = property, today) do
    if Properties.availability_staleness(property, today).stale?,
      do: "Potwierdź teraz",
      else: "Potwierdź dostępność"
  end

  defp confirm_variant(%Property{availability_confirmed_on: today}, today), do: :secondary

  defp confirm_variant(%Property{} = property, today) do
    if Properties.availability_staleness(property, today).stale?,
      do: :primary,
      else: :secondary
  end

  defp property_block_status(%Property{status: :available}), do: :available
  defp property_block_status(%Property{}), do: :in_preparation

  defp status_options do
    Enum.map(Unit.statuses(), &%{value: &1, label: Unit.status_label(&1)})
  end

  defp block_layout_classes do
    "flex min-h-20 min-w-24 basis-0 flex-col justify-center gap-0.5 rounded-lg px-3 py-2 text-xs"
  end

  defp block_classes(:leased), do: "bg-ink text-white"
  defp block_classes(:negotiating), do: "border-2 border-dashed border-brand bg-white text-ink"
  defp block_classes(:available), do: "border border-brand bg-brand-soft text-brand-strong"

  defp block_classes(:in_preparation),
    do: "bg-hatched border border-status-construction-border text-ink"
end
