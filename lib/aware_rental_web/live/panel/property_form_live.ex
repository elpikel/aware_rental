defmodule AwareRentalWeb.Panel.PropertyFormLive do
  @moduledoc false
  use AwareRentalWeb, :live_view

  import AwareRentalWeb.FormComponents
  import AwareRentalWeb.PropertyComponents

  alias AwareRental.Measures
  alias AwareRental.Properties
  alias AwareRental.Properties.Building
  alias AwareRental.Properties.Distance
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.Storage
  alias AwareRental.Voivodeships

  @steps [
    %{
      number: 1,
      title: "Podstawy",
      fields: [
        :name,
        :address,
        :town,
        :voivodeship,
        :property_type,
        :status,
        :completion_date,
        :summary,
        :latitude,
        :longitude,
        :distances,
        :published_at
      ]
    },
    %{
      number: 2,
      title: "Powierzchnia",
      fields: [
        :total_area_m2,
        :office_area_m2,
        :available_area_m2,
        :smallest_unit_m2,
        :units,
        :buildings
      ]
    },
    %{
      number: 3,
      title: "Dane techniczne",
      fields: [
        :clear_height_m,
        :column_grid,
        :floor_load_t_m2,
        :fire_protection,
        :loading,
        :lighting,
        :certificate,
        :cold_storage,
        :heating,
        :food_grade
      ]
    },
    %{
      number: 4,
      title: "Warunki najmu",
      fields: [
        :base_rent_eur_m2,
        :service_charge_pln_m2,
        :min_lease,
        :office_fit_out,
        :intended_use
      ]
    },
    %{number: 5, title: "Zdjęcia i opis", fields: [:headline, :description]}
  ]
  @step_numbers Enum.map(@steps, & &1.number)
  @first_step 1
  @last_step 5
  @first_publishable_step 2
  @coordinate_decimals 5
  @max_upload_entries 10
  @unit_status_order [:available, :negotiating, :leased, :in_preparation]
  @unit_param_keys ["units", "units_sort", "units_drop"]

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:map_style_url, Application.fetch_env!(:aware_rental, :map_style_url))
     |> assign(:steps, @steps)
     |> assign(:step, @first_step)
     |> assign(:property, nil)
     |> assign(:location_error, nil)
     |> assign(:photo_errors, [])
     |> allow_upload(:photos,
       accept: ~w(.jpg .jpeg .png),
       max_entries: @max_upload_entries,
       max_file_size: Properties.max_photo_bytes()
     )}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  @impl true
  def handle_event("validate", params, socket) do
    {:noreply, validate(socket, property_params(params))}
  end

  def handle_event("go_to_step", %{"step" => step}, socket) do
    case parse_step(step) do
      nil -> {:noreply, socket}
      step_number -> {:noreply, assign(socket, :step, step_number)}
    end
  end

  def handle_event("go_to_step", _params, socket), do: {:noreply, socket}

  def handle_event("location_picked", %{"lat" => latitude, "lng" => longitude}, socket)
      when is_number(latitude) and is_number(longitude) do
    if Property.in_poland?(latitude, longitude) do
      location_params = %{
        "latitude" => rounded_coordinate(latitude),
        "longitude" => rounded_coordinate(longitude)
      }

      {:noreply,
       socket
       |> assign(:location_error, nil)
       |> validate(Map.merge(socket.assigns.params, location_params))}
    else
      {:noreply, refuse_location(socket)}
    end
  end

  def handle_event("location_picked", _params, socket), do: {:noreply, refuse_location(socket)}

  def handle_event("cancel_upload", %{"ref" => ref}, socket) do
    if Enum.any?(socket.assigns.uploads.photos.entries, &(&1.ref == ref)),
      do: {:noreply, cancel_upload(socket, :photos, ref)},
      else: {:noreply, socket}
  end

  def handle_event("delete_photo", %{"photo_id" => photo_id}, socket) do
    when_listed_photo(socket, photo_id, fn photo_id ->
      case Properties.delete_photo(socket.assigns.current_scope, photo_id) do
        {:ok, _photo} ->
          {:noreply, socket |> refresh_photos() |> put_flash(:info, "Usunięto zdjęcie.")}

        {:error, _changeset} ->
          {:noreply, put_flash(socket, :error, "Nie udało się usunąć zdjęcia.")}
      end
    end)
  end

  def handle_event("move_photo", %{"photo_id" => photo_id, "direction" => direction}, socket) do
    case photo_direction(direction) do
      nil ->
        {:noreply, socket}

      photo_direction ->
        when_listed_photo(socket, photo_id, fn photo_id ->
          case Properties.move_photo(socket.assigns.current_scope, photo_id, photo_direction) do
            {:ok, _photos} ->
              {:noreply, refresh_photos(socket)}

            {:error, _reason} ->
              {:noreply, put_flash(socket, :error, "Nie udało się przesunąć zdjęcia.")}
          end
        end)
    end
  end

  def handle_event("save", params, socket) do
    attrs = property_params(params)
    socket = assign(socket, :params, attrs)

    case save_property(socket.assigns, attrs) do
      {:ok, property} -> {:noreply, after_save(socket, property, params)}
      {:error, changeset} -> {:noreply, show_errors(socket, changeset)}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.panel flash={@flash} current_scope={@current_scope} current={nav_entry(@property)}>
      <div class="flex-1 bg-ground text-ink">
        <div class="mx-auto max-w-4xl px-4 py-6 sm:px-8 lg:py-10">
          <.link
            navigate={~p"/panel"}
            id="property-form-back-link"
            class={[
              "inline-flex min-h-11 items-center gap-1.5 text-sm font-semibold text-muted",
              "transition-colors duration-150 hover:text-ink",
              "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
            ]}
          >
            <.icon name="hero-arrow-left" class="size-4" /> Wróć do panelu
          </.link>
          <h1 class="mt-2 text-3xl font-extrabold leading-tight sm:text-4xl">
            {heading(@property)}
          </h1>
          <p id="property-form-intro" class="mt-3 max-w-2xl leading-relaxed text-muted">
            Do publikacji wystarczą kroki 1 i 2. Resztę możesz uzupełnić później.
          </p>

          <nav id="steps" aria-label="Kroki" class="mt-6 -mx-4 overflow-x-auto px-4 sm:mx-0 sm:px-0">
            <ol class="flex min-w-max gap-2">
              <li :for={step <- @steps}>
                <button
                  type="button"
                  id={"step-button-#{step.number}"}
                  phx-click="go_to_step"
                  phx-value-step={step.number}
                  aria-current={step.number == @step && "step"}
                  class={[
                    "inline-flex min-h-11 items-center rounded-lg px-3.5 text-sm font-semibold whitespace-nowrap",
                    "transition-colors duration-150",
                    "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand",
                    if(step.number == @step,
                      do: "bg-ink text-white",
                      else: "bg-white text-muted ring-1 ring-line hover:text-ink"
                    )
                  ]}
                >
                  {step.number}. {step.title}
                </button>
              </li>
            </ol>
          </nav>

          <.form
            for={@form}
            id="property-form"
            phx-change="validate"
            phx-submit="save"
            class="mt-6"
          >
            <fieldset
              id="step-1"
              class={[step_classes(), @step != 1 && "hidden"]}
            >
              <legend class="sr-only">1. Podstawy</legend>
              <h2 class="text-xl font-extrabold sm:col-span-2">Podstawy</h2>
              <.text_field
                field={@form[:name]}
                label="Nazwa nieruchomości"
                maxlength={Property.max_length(:name)}
                class="sm:col-span-2"
              />
              <.text_field
                field={@form[:address]}
                label="Adres"
                maxlength={Property.max_length(:address)}
                autocomplete="street-address"
                class="sm:col-span-2"
              />
              <.text_field
                field={@form[:town]}
                label="Miejscowość"
                maxlength={Property.max_length(:town)}
                autocomplete="address-level2"
              />
              <.select_field
                field={@form[:voivodeship]}
                label="Województwo"
                options={voivodeship_options()}
              />
              <.select_field
                field={@form[:property_type]}
                label="Typ obiektu"
                options={property_type_options()}
              />
              <.select_field field={@form[:status]} label="Status" options={status_options()} />
              <.text_field
                :if={@completion_date_shown}
                field={@form[:completion_date]}
                type="date"
                label="Termin oddania"
              />
              <.text_field
                field={@form[:summary]}
                label="Krótki opis"
                maxlength={Property.max_length(:summary)}
                class="sm:col-span-2"
              />

              <div class="sm:col-span-2">
                <p class="mb-1.5 text-[13px] font-semibold text-ink">Położenie</p>
                <div class="bg-hatched h-72 overflow-hidden rounded-xl ring-1 ring-line sm:h-80">
                  <div
                    id="location-picker"
                    phx-hook="LocationPicker"
                    phx-update="ignore"
                    data-style-url={@map_style_url}
                    data-lat={@location && @location.latitude}
                    data-lng={@location && @location.longitude}
                    class="h-full w-full"
                  >
                  </div>
                </div>
                <p id="location-hint" class="mt-2 text-sm text-muted">
                  Kliknij na mapie, żeby wskazać położenie nieruchomości.
                </p>
                <p id="location-line" class="mt-1 text-sm font-semibold">
                  {location_line(@location)}
                </p>
                <p
                  :for={message <- location_errors(@form, @location_error)}
                  data-role="location-error"
                  class="mt-1.5 flex items-start gap-1.5 text-[13px] font-medium text-danger"
                >
                  <.icon name="hero-exclamation-circle" class="mt-px size-4 shrink-0" />
                  <span>{message}</span>
                </p>
                <input
                  type="hidden"
                  id={@form[:latitude].id}
                  name={@form[:latitude].name}
                  value={@form[:latitude].value}
                />
                <input
                  type="hidden"
                  id={@form[:longitude].id}
                  name={@form[:longitude].name}
                  value={@form[:longitude].value}
                />
              </div>

              <div id="distances" class="sm:col-span-2">
                <h3 class="text-base font-bold">Odległości</h3>
                <p id="distances-note" class="mt-1 text-sm text-muted">
                  Do {Property.max_distances()} miejsc w pobliżu, np. węzeł autostrady, centrum miasta, lotnisko. Pierwsze pokażemy wśród najważniejszych danych.
                </p>
                <div id="distance-rows" class="mt-3 flex flex-col gap-3">
                  <.inputs_for
                    :let={distance}
                    field={@form[:distances]}
                    append={@blank_distances}
                  >
                    <fieldset
                      id={"distance-row-#{distance.index}"}
                      class="grid grid-cols-1 gap-3 rounded-xl bg-ground p-4 ring-1 ring-line sm:grid-cols-[minmax(0,2fr)_minmax(0,1fr)]"
                    >
                      <legend class="sr-only">Odległość {distance.index + 1}</legend>
                      <.text_field
                        field={distance[:place]}
                        label="Miejsce"
                        maxlength={Distance.max_length(:place)}
                      />
                      <.text_field
                        field={distance[:distance]}
                        label="Odległość"
                        maxlength={Distance.max_length(:distance)}
                      />
                    </fieldset>
                  </.inputs_for>
                </div>
                <p
                  :for={message <- Enum.map(@form[:distances].errors, &translate_error/1)}
                  data-role="distances-error"
                  class="mt-1.5 flex items-start gap-1.5 text-[13px] font-medium text-danger"
                >
                  <.icon name="hero-exclamation-circle" class="mt-px size-4 shrink-0" />
                  <span>{message}</span>
                </p>
              </div>
            </fieldset>

            <fieldset id="step-2" class={[step_classes(), @step != 2 && "hidden"]}>
              <legend class="sr-only">2. Powierzchnia</legend>
              <h2 class="text-xl font-extrabold sm:col-span-2">Powierzchnia</h2>
              <.text_field
                field={@form[:total_area_m2]}
                type="number"
                label="Powierzchnia całkowita (m²)"
                min="1"
                inputmode="numeric"
              />
              <.text_field
                field={@form[:office_area_m2]}
                type="number"
                label="Biura (m²)"
                min="0"
                inputmode="numeric"
              />

              <div class="sm:col-span-2">
                <h3 class="text-base font-bold">Moduły</h3>
                <p id="units-note" class="mt-1 text-sm text-muted">
                  Dostępną powierzchnię i najmniejszy moduł liczymy z modułów oznaczonych jako dostępne.
                </p>
                <div id="unit-rows" class="mt-3 flex flex-col gap-3">
                  <.inputs_for :let={unit} field={@form[:units]}>
                    <div
                      id={"unit-row-#{unit.index}"}
                      class="grid grid-cols-1 gap-3 rounded-xl bg-ground p-4 ring-1 ring-line sm:grid-cols-2"
                    >
                      <input type="hidden" name="property[units_sort][]" value={unit.index} />
                      <.text_field
                        field={unit[:label]}
                        label="Oznaczenie"
                        maxlength={Unit.max_length(:label)}
                      />
                      <.text_field
                        field={unit[:area_m2]}
                        type="number"
                        label="Powierzchnia (m²)"
                        min="1"
                        inputmode="numeric"
                      />
                      <.select_field
                        field={unit[:status]}
                        label="Status"
                        options={unit_status_options()}
                      />
                      <.text_field
                        field={unit[:tenant_name]}
                        label="Najemca (opcjonalnie)"
                        maxlength={Unit.max_length(:tenant_name)}
                      />
                      <.text_field field={unit[:lease_end]} type="month" label="Koniec umowy" />
                      <div class="flex items-end">
                        <label
                          id={"remove-unit-#{unit.index}"}
                          class={[
                            "inline-flex min-h-11 cursor-pointer items-center gap-1.5 rounded-lg px-3 text-sm font-semibold text-muted",
                            "transition-colors duration-150 hover:bg-white hover:text-danger",
                            "has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-brand"
                          ]}
                        >
                          <input
                            type="checkbox"
                            name="property[units_drop][]"
                            value={unit.index}
                            class="sr-only"
                          />
                          <.icon name="hero-trash" class="size-4" /> Usuń moduł
                        </label>
                      </div>
                    </div>
                  </.inputs_for>
                </div>
                <input type="hidden" name="property[units_drop][]" />
                <button
                  type="button"
                  id="add-unit"
                  name="property[units_sort][]"
                  value="new"
                  phx-click={JS.dispatch("change")}
                  class={[
                    "mt-3 inline-flex min-h-11 items-center gap-2 rounded-lg bg-white px-4 text-sm font-bold text-ink ring-1 ring-border",
                    "transition duration-150 hover:bg-ground",
                    "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
                  ]}
                >
                  <.icon name="hero-plus" class="size-4" /> Dodaj moduł
                </button>
              </div>

              <.text_field
                :if={!@has_units}
                field={@form[:available_area_m2]}
                type="number"
                label="Dostępna powierzchnia (m²)"
                min="0"
                inputmode="numeric"
              />
              <.text_field
                :if={!@has_units}
                field={@form[:smallest_unit_m2]}
                type="number"
                label="Najmniejszy moduł (m²)"
                min="1"
                inputmode="numeric"
              />

              <div id="buildings" class="sm:col-span-2">
                <h3 class="text-base font-bold">Budynki</h3>
                <p id="buildings-note" class="mt-1 text-sm text-muted">
                  Do {Property.max_buildings()} budynków, każdy z nazwą i powierzchnią. Puste wiersze pomijamy.
                </p>
                <div id="building-rows" class="mt-3 flex flex-col gap-2">
                  <.inputs_for
                    :let={building}
                    field={@form[:buildings]}
                    append={@blank_buildings}
                  >
                    <fieldset
                      id={"building-row-#{building.index}"}
                      class="grid grid-cols-[minmax(0,1fr)_8rem] gap-3 sm:grid-cols-[minmax(0,2fr)_minmax(0,1fr)]"
                    >
                      <legend class="sr-only">Budynek {building.index + 1}</legend>
                      <.text_field
                        field={building[:name]}
                        label="Nazwa budynku"
                        maxlength={Building.max_name_length()}
                      />
                      <.text_field
                        field={building[:area_m2]}
                        type="number"
                        label="Powierzchnia (m²)"
                        min="1"
                        inputmode="numeric"
                      />
                    </fieldset>
                  </.inputs_for>
                </div>
                <p
                  :for={message <- Enum.map(@form[:buildings].errors, &translate_error/1)}
                  data-role="buildings-error"
                  class="mt-1.5 flex items-start gap-1.5 text-[13px] font-medium text-danger"
                >
                  <.icon name="hero-exclamation-circle" class="mt-px size-4 shrink-0" />
                  <span>{message}</span>
                </p>
              </div>
            </fieldset>

            <fieldset id="step-3" class={[step_classes(), @step != 3 && "hidden"]}>
              <legend class="sr-only">3. Dane techniczne</legend>
              <h2 class="text-xl font-extrabold sm:col-span-2">Dane techniczne</h2>
              <.text_field
                field={@form[:clear_height_m]}
                type="number"
                label="Wysokość składowania (m)"
                min="0"
                step="0.1"
                inputmode="decimal"
              />
              <.text_field
                field={@form[:column_grid]}
                label="Siatka słupów"
                maxlength={Property.max_length(:column_grid)}
              />
              <.text_field
                field={@form[:floor_load_t_m2]}
                type="number"
                label="Nośność posadzki (t/m²)"
                min="0"
                step="0.1"
                inputmode="decimal"
              />
              <.text_field
                field={@form[:fire_protection]}
                label="Ochrona przeciwpożarowa"
                maxlength={Property.max_length(:fire_protection)}
              />
              <.text_field
                field={@form[:loading]}
                label="Załadunek"
                maxlength={Property.max_length(:loading)}
              />
              <.text_field
                field={@form[:lighting]}
                label="Oświetlenie"
                maxlength={Property.max_length(:lighting)}
              />
              <.text_field
                field={@form[:certificate]}
                label="Certyfikat"
                maxlength={Property.max_length(:certificate)}
              />
              <div class="flex flex-wrap gap-x-5 gap-y-1 sm:col-span-2">
                <.checkbox_field field={@form[:cold_storage]} label="Chłodnia" />
                <.checkbox_field field={@form[:heating]} label="Ogrzewanie" />
                <.checkbox_field field={@form[:food_grade]} label="Standard spożywczy" />
              </div>
            </fieldset>

            <fieldset id="step-4" class={[step_classes(), @step != 4 && "hidden"]}>
              <legend class="sr-only">4. Warunki najmu</legend>
              <h2 class="text-xl font-extrabold sm:col-span-2">Warunki najmu</h2>
              <p id="rent-note" class="text-sm text-muted sm:col-span-2">
                Najemcy mogą filtrować i sortować po czynszu. Oferta bez stawki wypada z takich wyników.
              </p>
              <.text_field
                field={@form[:base_rent_eur_m2]}
                label="Czynsz bazowy (€/m²/mies.)"
                inputmode="decimal"
                autocomplete="off"
                maxlength="32"
              />
              <.text_field
                field={@form[:service_charge_pln_m2]}
                label="Opłata eksploatacyjna (zł/m²/mies.)"
                inputmode="decimal"
                autocomplete="off"
                maxlength="32"
              />
              <.select_field
                field={@form[:min_lease]}
                label="Najkrótsza umowa"
                options={min_lease_options()}
              />
              <.text_field
                field={@form[:office_fit_out]}
                label="Biura (aranżacja)"
                maxlength={Property.max_length(:office_fit_out)}
              />
              <.text_field
                field={@form[:intended_use]}
                label="Przeznaczenie"
                maxlength={Property.max_length(:intended_use)}
                class="sm:col-span-2"
              />
            </fieldset>

            <fieldset id="step-5" class={[step_classes(), @step != 5 && "hidden"]}>
              <legend class="sr-only">5. Zdjęcia i opis</legend>
              <h2 class="text-xl font-extrabold sm:col-span-2">Zdjęcia i opis</h2>

              <div class="sm:col-span-2">
                <label
                  id="photo-drop-zone"
                  for={@uploads.photos.ref}
                  phx-drop-target={@uploads.photos.ref}
                  class={[
                    "flex cursor-pointer flex-col items-center gap-2 rounded-xl border-2 border-dashed border-border bg-ground px-4 py-8 text-center",
                    "transition-colors duration-150 hover:border-brand hover:bg-brand-soft/40",
                    "has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-brand"
                  ]}
                >
                  <.icon name="hero-photo" class="size-8 text-muted" />
                  <span class="font-semibold">Przeciągnij zdjęcia tutaj</span>
                  <span class="text-sm text-muted">
                    .jpg, .png, do {Measures.megabytes(Properties.max_photo_bytes())}. Pierwsze zdjęcie będzie główne.
                  </span>
                  <span class="mt-2 inline-flex min-h-11 items-center rounded-lg bg-white px-4 text-sm font-bold ring-1 ring-border">
                    Wybierz zdjęcia
                  </span>
                  <.live_file_input upload={@uploads.photos} class="sr-only" />
                </label>

                <p
                  :for={error <- upload_errors(@uploads.photos)}
                  data-role="upload-error"
                  class="mt-2 text-[13px] font-medium text-danger"
                >
                  {upload_error_message(error)}
                </p>

                <ul id="pending-photos" class="mt-4 flex flex-col gap-3">
                  <li
                    :for={entry <- @uploads.photos.entries}
                    id={"pending-photo-#{entry.ref}"}
                    class="flex items-center gap-3 rounded-xl bg-white p-3 ring-1 ring-line"
                  >
                    <.live_img_preview
                      entry={entry}
                      class="h-[60px] w-[88px] shrink-0 rounded-lg object-cover"
                    />
                    <div class="min-w-0 flex-1">
                      <p data-role="name" class="truncate text-sm font-semibold">
                        {entry.client_name}
                      </p>
                      <progress
                        value={entry.progress}
                        max="100"
                        class="mt-1 h-1.5 w-full accent-[var(--color-brand-strong)]"
                      >
                        {entry.progress}%
                      </progress>
                      <p
                        :for={error <- upload_errors(@uploads.photos, entry)}
                        data-role="entry-error"
                        class="mt-1 text-[13px] font-medium text-danger"
                      >
                        {upload_error_message(error)}
                      </p>
                    </div>
                    <button
                      type="button"
                      id={"cancel-upload-#{entry.ref}"}
                      phx-click="cancel_upload"
                      phx-value-ref={entry.ref}
                      aria-label={"Usuń #{entry.client_name}"}
                      class={[
                        "inline-flex size-11 shrink-0 items-center justify-center rounded-lg text-muted",
                        "transition-colors duration-150 hover:bg-ground hover:text-ink",
                        "focus-visible:outline-2 focus-visible:outline-brand"
                      ]}
                    >
                      <.icon name="hero-x-mark" class="size-5" />
                    </button>
                  </li>
                </ul>

                <ul
                  :if={@photo_errors != []}
                  id="photo-errors"
                  class="mt-4 flex flex-col gap-1 rounded-xl bg-danger-soft p-4 text-sm text-danger"
                >
                  <li :for={error <- @photo_errors} data-role="photo-error">
                    {error.name}: {error.message}
                  </li>
                </ul>

                <ol
                  :if={@property.photos != []}
                  id="stored-photos"
                  class="mt-4 grid grid-cols-1 gap-3 sm:grid-cols-2"
                >
                  <li
                    :for={{photo, index} <- Enum.with_index(@property.photos)}
                    id={"photo-#{photo.id}"}
                    class="flex items-center gap-3 rounded-xl bg-white p-3 ring-1 ring-line"
                  >
                    <img
                      src={Storage.url(photo.storage_key)}
                      alt={"Zdjęcie #{index + 1}"}
                      loading="lazy"
                      width="88"
                      height="60"
                      class="h-[60px] w-[88px] shrink-0 rounded-lg object-cover"
                    />
                    <div class="flex min-w-0 flex-1 flex-wrap items-center gap-1">
                      <span
                        :if={index == 0}
                        data-role="main-photo"
                        class="mr-1 rounded-full bg-brand-soft px-2.5 py-0.5 text-xs font-semibold text-brand-strong"
                      >
                        Główne
                      </span>
                      <button
                        type="button"
                        id={"move-photo-up-#{photo.id}"}
                        phx-click="move_photo"
                        phx-value-photo_id={photo.id}
                        phx-value-direction="up"
                        disabled={index == 0}
                        class={photo_button_classes()}
                      >
                        W górę
                      </button>
                      <button
                        type="button"
                        id={"move-photo-down-#{photo.id}"}
                        phx-click="move_photo"
                        phx-value-photo_id={photo.id}
                        phx-value-direction="down"
                        disabled={index == length(@property.photos) - 1}
                        class={photo_button_classes()}
                      >
                        W dół
                      </button>
                      <button
                        type="button"
                        id={"delete-photo-#{photo.id}"}
                        phx-click="delete_photo"
                        phx-value-photo_id={photo.id}
                        data-confirm="Usunąć to zdjęcie?"
                        class={photo_button_classes()}
                      >
                        Usuń
                      </button>
                    </div>
                  </li>
                </ol>
              </div>

              <.text_field
                field={@form[:headline]}
                label="Nagłówek opisu"
                maxlength={Property.max_length(:headline)}
                class="sm:col-span-2"
              />
              <.textarea_field
                field={@form[:description]}
                label="Opis"
                maxlength={Property.max_length(:description)}
                rows="6"
                class="sm:col-span-2"
              />
            </fieldset>

            <div
              id="form-actions"
              class="sticky bottom-0 z-10 -mx-4 mt-6 flex flex-col gap-3 border-t border-line bg-ground/95 px-4 py-4 backdrop-blur sm:mx-0 sm:flex-row sm:items-center sm:rounded-xl sm:border-0 sm:bg-white sm:px-5 sm:shadow-sm sm:ring-1 sm:ring-line"
            >
              <div class="flex gap-2">
                <.action_button
                  :if={@step > first_step()}
                  id="previous-step"
                  phx-click="go_to_step"
                  phx-value-step={@step - 1}
                  variant={:secondary}
                  size={:small}
                >
                  <.icon name="hero-arrow-left" class="size-4" /> Wstecz
                </.action_button>
                <.action_button
                  :if={@step < last_step()}
                  id="next-step"
                  phx-click="go_to_step"
                  phx-value-step={@step + 1}
                  variant={:secondary}
                  size={:small}
                >
                  Dalej <.icon name="hero-arrow-right" class="size-4" />
                </.action_button>
              </div>
              <div class="flex flex-col-reverse gap-2 sm:ml-auto sm:flex-row sm:items-center">
                <.button_link
                  id="cancel-property"
                  navigate={~p"/panel"}
                  variant={:ghost}
                  size={:small}
                >
                  Anuluj
                </.button_link>
                <.submit_button
                  id="save-draft"
                  name="intent"
                  value="draft"
                  variant={if(Property.published?(@property), do: :primary, else: :secondary)}
                  size={:small}
                  phx-disable-with="Zapisywanie…"
                >
                  {if Property.published?(@property), do: "Zapisz", else: "Zapisz szkic"}
                </.submit_button>
                <.submit_button
                  :if={@step >= first_publishable_step() and !Property.published?(@property)}
                  id="publish"
                  name="intent"
                  value="publish"
                  size={:small}
                  phx-disable-with="Publikowanie…"
                >
                  Opublikuj
                </.submit_button>
              </div>
            </div>
          </.form>
        </div>
      </div>
    </Layouts.panel>
    """
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "Dodaj nieruchomość")
    |> load_property(%Property{units: [], photos: []})
  end

  defp apply_action(socket, :edit, %{"id" => property_id}) do
    if loaded?(socket.assigns.property, property_id) do
      socket
    else
      property = Properties.get_owner_property!(socket.assigns.current_scope, property_id)

      socket
      |> assign(:page_title, heading(property))
      |> load_property(property)
    end
  end

  defp loaded?(%Property{id: id}, property_id) when is_integer(id),
    do: Integer.to_string(id) == property_id

  defp loaded?(_property, _property_id), do: false

  defp load_property(socket, %Property{} = property) do
    socket
    |> assign(:property, property)
    |> assign(
      :blank_distances,
      blank_rows(property.distances, Property.max_distances(), %Distance{})
    )
    |> assign(
      :blank_buildings,
      blank_rows(property.buildings, Property.max_buildings(), %Building{})
    )
    |> assign(:params, %{})
    |> assign_form(Properties.change_property(property, %{}))
  end

  defp blank_rows(stored, max_rows, blank) do
    List.duplicate(blank, max(max_rows - length(stored), 0))
  end

  defp validate(socket, attrs) do
    changeset =
      socket.assigns.property
      |> Properties.change_property(attrs)
      |> Map.put(:action, :validate)

    socket
    |> assign(:params, attrs)
    |> assign_form(changeset)
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    status = Ecto.Changeset.get_field(changeset, :status)

    socket
    |> assign(:form, to_form(changeset))
    |> assign(
      :completion_date_shown,
      Property.completion_date_settable?(%Property{status: status})
    )
    |> assign(:has_units, Ecto.Changeset.get_assoc(changeset, :units, :struct) != [])
    |> assign(:location, location(changeset))
  end

  defp location(changeset) do
    case {Ecto.Changeset.get_field(changeset, :latitude),
          Ecto.Changeset.get_field(changeset, :longitude)} do
      {latitude, longitude} when is_float(latitude) and is_float(longitude) ->
        %{latitude: latitude, longitude: longitude}

      _no_location ->
        nil
    end
  end

  defp save_property(%{property: %Property{id: nil}, current_scope: scope}, attrs),
    do: Properties.save_draft(scope, attrs)

  defp save_property(%{property: %Property{id: property_id}, current_scope: scope}, attrs),
    do: Properties.update_property(scope, property_id, attrs)

  defp after_save(socket, %Property{} = saved, params) do
    submitted = %{attrs: socket.assigns.params, new?: is_nil(socket.assigns.property.id)}
    photo_errors = store_uploaded_photos(socket, saved)
    property = Properties.get_owner_property!(socket.assigns.current_scope, saved.id)

    socket =
      socket
      |> assign(:photo_errors, photo_errors)
      |> assign(:page_title, heading(property))
      |> load_property(property)

    cond do
      photo_errors != [] ->
        socket
        |> assign(:step, @last_step)
        |> put_flash(:error, photos_refused_message(params["intent"]))
        |> patch_to_edit_when_new(property, submitted.new?)

      params["intent"] == "publish" ->
        publish(socket, property, submitted)

      true ->
        socket
        |> put_flash(:info, saved_message(property))
        |> patch_to_edit_when_new(property, submitted.new?)
    end
  end

  defp publish(socket, %Property{} = property, %{attrs: attrs, new?: new?}) do
    case Properties.publish_property(socket.assigns.current_scope, property.id) do
      {:ok, _published} ->
        socket
        |> put_flash(:info, "Nieruchomość opublikowana. Jest już w wyszukiwarce.")
        |> push_navigate(to: ~p"/panel")

      {:error, %Ecto.Changeset{} = publish_changeset} ->
        changeset =
          property
          |> Properties.change_property(Map.drop(attrs, @unit_param_keys))
          |> add_errors(publish_changeset.errors)
          |> Map.put(:action, :validate)

        socket
        |> assign(:params, %{})
        |> show_errors(changeset)
        |> put_flash(:error, "Uzupełnij brakujące dane, żeby opublikować.")
        |> patch_to_edit_when_new(property, new?)
    end
  end

  defp add_errors(changeset, errors) do
    Enum.reduce(errors, changeset, fn {field, {message, metadata}}, changeset ->
      Ecto.Changeset.add_error(changeset, field, message, metadata)
    end)
  end

  defp show_errors(socket, %Ecto.Changeset{} = changeset) do
    socket
    |> assign_form(changeset)
    |> assign(:step, first_step_with_error(changeset) || socket.assigns.step)
  end

  defp first_step_with_error(changeset) do
    error_fields = changeset |> Ecto.Changeset.traverse_errors(& &1) |> Map.keys()

    @steps
    |> Enum.find(fn step -> Enum.any?(step.fields, &(&1 in error_fields)) end)
    |> case do
      nil -> nil
      step -> step.number
    end
  end

  defp patch_to_edit_when_new(socket, %Property{id: property_id}, true),
    do: push_patch(socket, to: ~p"/panel/nieruchomosci/#{property_id}/edytuj")

  defp patch_to_edit_when_new(socket, _property, false), do: socket

  defp store_uploaded_photos(socket, %Property{id: property_id}) do
    {completed, _in_progress} = uploaded_entries(socket, :photos)

    completed
    |> Enum.map(fn entry ->
      consume_uploaded_entry(socket, entry, fn %{path: path} ->
        result = Properties.add_photo(socket.assigns.current_scope, property_id, %{path: path})
        {:ok, photo_error(result, entry)}
      end)
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp photos_refused_message("publish"),
    do:
      "Zapisano szkic, ale nie wszystkie zdjęcia zostały dodane. Nieruchomość nie została opublikowana."

  defp photos_refused_message(_intent), do: "Zapisano, ale nie wszystkie zdjęcia zostały dodane."

  defp photo_error({:ok, _photo}, _entry), do: nil

  defp photo_error({:error, reason}, entry),
    do: %{name: entry.client_name, message: photo_error_message(reason)}

  defp photo_error_message(:not_an_image), do: "To nie jest zdjęcie JPG ani PNG."
  defp photo_error_message(:too_large), do: "Zdjęcie jest za duże."
  defp photo_error_message(:too_many), do: "Najwyżej #{Properties.max_photos()} zdjęć."
  defp photo_error_message(_reason), do: "Nie udało się zapisać zdjęcia."

  defp upload_error_message(:too_large), do: "Zdjęcie jest za duże."
  defp upload_error_message(:not_accepted), do: "To nie jest zdjęcie JPG ani PNG."

  defp upload_error_message(:too_many_files),
    do: "Wybierz najwyżej #{@max_upload_entries} zdjęć naraz."

  defp upload_error_message(_error), do: "Nie udało się wgrać zdjęcia."

  defp when_listed_photo(socket, photo_id, action) do
    case Enum.find(socket.assigns.property.photos, &(Integer.to_string(&1.id) == photo_id)) do
      nil -> {:noreply, put_flash(socket, :error, "Nie znaleziono.")}
      photo -> action.(photo.id)
    end
  rescue
    Ecto.NoResultsError -> {:noreply, put_flash(socket, :error, "Nie znaleziono.")}
  end

  defp refresh_photos(socket) do
    %Property{} = property = socket.assigns.property
    reloaded = Properties.get_owner_property!(socket.assigns.current_scope, property.id)
    assign(socket, :property, %{property | photos: reloaded.photos})
  end

  defp photo_direction("up"), do: :up
  defp photo_direction("down"), do: :down
  defp photo_direction(_direction), do: nil

  defp refuse_location(socket) do
    socket
    |> assign(:location_error, Property.outside_poland_message())
    |> push_event("location_set", location_event(socket.assigns.location))
  end

  defp location_event(nil), do: %{lat: nil, lng: nil}

  defp location_event(%{latitude: latitude, longitude: longitude}),
    do: %{lat: latitude, lng: longitude}

  defp rounded_coordinate(coordinate), do: Float.round(coordinate / 1, @coordinate_decimals)

  defp parse_step(step) when is_binary(step) do
    case Integer.parse(step) do
      {step_number, ""} when step_number in @step_numbers -> step_number
      _not_a_step -> nil
    end
  end

  defp parse_step(_step), do: nil

  defp property_params(%{"property" => %{} = attrs}), do: attrs
  defp property_params(_params), do: %{}

  defp first_step, do: @first_step

  defp last_step, do: @last_step

  defp first_publishable_step, do: @first_publishable_step

  defp heading(%Property{} = property) do
    if Property.published?(property), do: "Edytuj nieruchomość", else: "Dodaj nieruchomość"
  end

  defp nav_entry(%Property{id: nil}), do: :add_property
  defp nav_entry(%Property{}), do: :overview

  defp saved_message(%Property{} = property) do
    if Property.published?(property),
      do: "Zapisano.",
      else: "Szkic zapisany. Nieruchomość nie jest jeszcze widoczna dla najemców."
  end

  defp location_line(nil), do: "Położenie niewskazane"

  defp location_line(%{latitude: latitude, longitude: longitude}),
    do: "Położenie: #{coordinate_text(latitude)}, #{coordinate_text(longitude)}"

  defp coordinate_text(coordinate) do
    coordinate
    |> :erlang.float_to_binary(decimals: @coordinate_decimals)
    |> String.replace(".", ",")
  end

  defp location_errors(form, location_error) do
    field_errors =
      if Phoenix.Component.used_input?(form[:latitude]),
        do: Enum.map(form[:latitude].errors ++ form[:longitude].errors, &translate_error/1),
        else: []

    Enum.uniq(field_errors ++ List.wrap(location_error))
  end

  defp step_classes,
    do:
      "grid grid-cols-1 gap-4 rounded-xl bg-white p-5 shadow-sm ring-1 ring-line sm:grid-cols-2 sm:p-6"

  defp photo_button_classes do
    [
      "inline-flex min-h-11 items-center rounded-lg px-3 text-sm font-semibold text-muted",
      "transition-colors duration-150 hover:bg-ground hover:text-ink",
      "focus-visible:outline-2 focus-visible:outline-brand",
      "disabled:cursor-default disabled:opacity-40 disabled:hover:bg-transparent"
    ]
  end

  defp voivodeship_options do
    [
      %{value: "", label: "Wybierz województwo"}
      | Enum.map(Voivodeships.all(), &%{value: &1.slug, label: &1.name})
    ]
  end

  defp property_type_options do
    [
      %{value: "", label: "Wybierz typ"}
      | Enum.map(
          Ecto.Enum.values(Property, :property_type),
          &%{value: &1, label: Property.property_type_label(&1)}
        )
    ]
  end

  defp status_options, do: Enum.map(Property.statuses(), &%{value: &1, label: status_label(&1)})

  defp unit_status_options,
    do: Enum.map(@unit_status_order, &%{value: &1, label: Unit.status_label(&1)})

  defp min_lease_options do
    [
      %{value: "", label: "Do ustalenia"}
      | Enum.map(
          Ecto.Enum.values(Property, :min_lease),
          &%{value: &1, label: min_lease_label(&1)}
        )
    ]
  end
end
