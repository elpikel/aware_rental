defmodule AwareRentalWeb.PropertyLive do
  @moduledoc false
  use AwareRentalWeb, :live_view

  import AwareRentalWeb.FormComponents
  import AwareRentalWeb.PropertyComponents

  alias AwareRental.Inquiries
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Measures
  alias AwareRental.MoveIn
  alias AwareRental.Properties
  alias AwareRental.Properties.Distance
  alias AwareRental.Properties.Filter
  alias AwareRental.Properties.Property
  alias AwareRental.Storage
  alias AwareRental.Voivodeships
  alias AwareRentalWeb.SEO
  alias AwareRentalWeb.SEO.PropertyPage

  @lease_note "Stawki podaje właściciel. To ceny wyjściowe do rozmowy, bez zachęt."

  @impl true
  def mount(%{"slug" => slug} = params, _session, socket) do
    property = slug |> Property.id_from_slug() |> Properties.get_property!()

    if Property.slug(property) == slug do
      {:ok, show_property(socket, property, search_filter(params))}
    else
      {:ok, push_navigate(socket, to: property_path(property, Map.delete(params, "slug")))}
    end
  end

  @impl true
  def handle_event("validate", params, socket) do
    changeset =
      socket.assigns.prefilled_inquiry
      |> Inquiries.change_inquiry(inquiry_params(params))
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :form, to_form(changeset))}
  end

  def handle_event("send", params, socket) do
    case Inquiries.create_inquiry(socket.assigns.property, inquiry_params(params), %{
           panel_url: url(~p"/panel/zapytania")
         }) do
      {:ok, inquiry} -> {:noreply, assign(socket, :sent_inquiry, inquiry)}
      {:error, changeset} -> {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  def handle_event("send_another", _params, socket) do
    {:noreply, show_empty_inquiry_form(socket)}
  end

  def handle_event("open_photo", %{"index" => index}, socket) do
    case photo_index(socket.assigns.property, index) do
      nil -> {:noreply, socket}
      photo_index -> {:noreply, assign(socket, :viewer_index, photo_index)}
    end
  end

  def handle_event("open_photo", _params, socket), do: {:noreply, socket}

  def handle_event("next_photo", _params, socket), do: {:noreply, step_viewer(socket, 1)}

  def handle_event("previous_photo", _params, socket), do: {:noreply, step_viewer(socket, -1)}

  def handle_event("close_photo", _params, socket),
    do: {:noreply, assign(socket, :viewer_index, nil)}

  def handle_event("viewer_key", %{"key" => "ArrowRight"}, socket),
    do: {:noreply, step_viewer(socket, 1)}

  def handle_event("viewer_key", %{"key" => "ArrowLeft"}, socket),
    do: {:noreply, step_viewer(socket, -1)}

  def handle_event("viewer_key", _params, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} current={:search}>
      <div class="flex-1 bg-ground text-ink lg:min-h-0 lg:overflow-y-auto">
        <section id="property-hero" class="grid bg-ink text-white lg:grid-cols-2">
          <div class="min-w-0 px-4 py-8 sm:px-8 lg:px-12 lg:py-14">
            <.link
              navigate={@back_path}
              id="back-to-map"
              class={[
                "-ml-2 inline-flex min-h-11 items-center gap-1.5 rounded-lg px-2 text-sm font-semibold text-nav-muted",
                "transition-colors duration-150 hover:bg-white/10 hover:text-white",
                "focus-visible:outline-2 focus-visible:outline-brand"
              ]}
            >
              <.icon name="hero-arrow-left" class="size-4" /> Wróć do mapy
            </.link>

            <div class="mt-4 flex flex-wrap items-center gap-x-4 gap-y-2 text-sm text-nav-muted">
              <.status_pill status={@property.status} />
              <span data-role="owner">Wystawia: {@property.owner.name}</span>
              <span :if={@property.availability_confirmed_on} data-role="availability-confirmed">
                Dostępność potwierdzona {format_date(@property.availability_confirmed_on)}
              </span>
            </div>

            <h1
              data-role="name"
              class="mt-5 text-4xl font-extrabold leading-none tracking-tight text-balance sm:text-5xl lg:text-[64px]"
            >
              {@property.name}
            </h1>
            <p data-role="location" class="mt-3 text-nav-muted">
              {@property.town} · {Voivodeships.name(@property.voivodeship)}
            </p>
            <p
              :if={@property.summary}
              data-role="summary"
              class="mt-5 max-w-[30em] text-lg leading-snug text-nav-muted sm:text-[19px]"
            >
              {@property.summary}
            </p>

            <div class="mt-8 flex flex-col gap-3 sm:flex-row sm:flex-wrap">
              <.button_link id="contact-cta" href="#kontakt" class="min-h-14 px-7 text-base">
                Napisz do właściciela <.icon name="hero-arrow-down" class="size-4" />
              </.button_link>
              <.button_link
                :if={@gallery_photos != []}
                id="photos-cta"
                href="#zdjecia"
                variant={:inverse}
                class="min-h-14 px-7 text-base"
              >
                <.icon name="hero-photo" class="size-5" /> Zobacz zdjęcia
              </.button_link>
              <.action_button
                :if={@gallery_photos == [] and @property.photos != []}
                id="photos-cta"
                phx-click={open_photo(0)}
                variant={:inverse}
                class="min-h-14 px-7 text-base"
              >
                <.icon name="hero-photo" class="size-5" /> Zobacz zdjęcia
              </.action_button>
            </div>
          </div>

          <%= if main_photo(@property) do %>
            <button
              type="button"
              id="hero-photo"
              phx-click={open_photo(0)}
              aria-label={"Powiększ: #{photo_alt(@property, 0)}"}
              class={[
                "block h-72 w-full overflow-hidden sm:h-96 lg:h-full lg:min-h-[480px]",
                "focus-visible:outline-2 focus-visible:-outline-offset-4 focus-visible:outline-brand"
              ]}
            >
              <.main_photo_image
                id="hero-photo-image"
                property={@property}
                alt={photo_alt(@property, 0)}
                width="1200"
                height="900"
                fetchpriority="high"
                class="h-full w-full object-cover transition duration-300 hover:scale-[1.02]"
              />
            </button>
          <% else %>
            <div class="bg-hatched h-72 overflow-hidden sm:h-96 lg:h-full lg:min-h-[480px]">
              <.location_map map_style_url={@map_style_url} />
            </div>
          <% end %>
        </section>

        <section id="key-facts" aria-label="Najważniejsze dane" class="border-b border-line bg-white">
          <dl class={[
            "mx-auto grid max-w-[1376px] grid-cols-2 sm:px-4 md:grid-cols-3",
            "lg:auto-cols-fr lg:grid-flow-col lg:grid-cols-none lg:grid-rows-[auto_auto]"
          ]}>
            <div
              :for={fact <- @key_facts}
              id={"key-fact-#{fact.id}"}
              data-role="key-fact"
              data-available-now={fact.available_now?}
              class={[
                "row-span-2 grid grid-rows-subgrid gap-y-1 px-4 py-6 sm:px-6 sm:py-7",
                fact.available_now? && "bg-brand-soft"
              ]}
            >
              <dt class="row-start-2 text-sm text-muted" data-role="caption">{fact.caption}</dt>
              <dd
                class={[
                  "row-start-1 self-end font-extrabold leading-tight tracking-tight text-balance",
                  if(fact.figure?, do: "text-2xl sm:text-[32px]", else: "text-xl sm:text-2xl")
                ]}
                data-role="value"
              >
                {fact.value}
              </dd>
            </div>
          </dl>
        </section>

        <div class="mx-auto flex max-w-[1376px] flex-col gap-12 px-4 py-10 sm:px-8 lg:gap-14 lg:py-14">
          <div
            :if={@property.headline || @property.description || @gallery_photos != []}
            id="description-and-photos"
            class="grid gap-8 lg:grid-cols-[2fr_3fr] lg:gap-12"
          >
            <section
              :if={@property.headline || @property.description}
              id="description"
              class="min-w-0"
            >
              <h2 class="sr-only">Opis</h2>
              <h2
                :if={@property.headline}
                id="description-headline"
                class="max-w-[640px] text-[26px] font-extrabold leading-tight tracking-tight text-balance sm:text-[30px]"
              >
                {@property.headline}
              </h2>
              <p
                :if={@property.description}
                class={["max-w-[640px] text-lg leading-relaxed", @property.headline && "mt-4"]}
                data-role="description"
              >
                {@property.description}
              </p>
            </section>

            <section
              :if={@gallery_photos != []}
              id="zdjecia"
              aria-labelledby="photos-heading"
              class={[
                "min-w-0 scroll-mt-6",
                !(@property.headline || @property.description) && "lg:col-start-2"
              ]}
            >
              <h2 id="photos-heading" class="sr-only">Zdjęcia</h2>
              <ul id="gallery" class="grid grid-cols-2 gap-3">
                <li
                  :for={{photo, index} <- @gallery_photos}
                  class={[
                    if(index == 1, do: "col-span-2 h-56 sm:h-80", else: "h-36 sm:h-[190px]")
                  ]}
                >
                  <button
                    type="button"
                    id={"gallery-photo-#{index}"}
                    phx-click={open_photo(index)}
                    aria-label={"Powiększ: #{photo_alt(@property, index)}"}
                    class={[
                      "block h-full w-full overflow-hidden rounded-xl",
                      "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
                    ]}
                  >
                    <img
                      src={Storage.url(photo.storage_key)}
                      alt={photo_alt(@property, index)}
                      loading="lazy"
                      width="800"
                      height="600"
                      class="h-full w-full object-cover transition duration-300 hover:scale-[1.03]"
                    />
                  </button>
                </li>
              </ul>
            </section>
          </div>

          <section
            id={@location.id}
            aria-labelledby="location-heading"
            class={[
              "grid gap-8 rounded-xl bg-white p-6 shadow-sm ring-1 ring-line",
              @property.photos != [] && "lg:grid-cols-[minmax(0,620px)_1fr] lg:gap-10"
            ]}
          >
            <div
              :if={@property.photos != []}
              class="bg-hatched aspect-[800/668] overflow-hidden rounded-xl ring-1 ring-line"
            >
              <.location_map map_style_url={@map_style_url} initial_view="country" />
            </div>
            <div class="min-w-0">
              <h2 id="location-heading" class={section_heading_classes()}>
                {@location.title}
              </h2>
              <.section_rows rows={@location.rows} two_columns={@property.photos == []} />
            </div>
          </section>

          <div :if={@sections != []} class="grid gap-x-12 gap-y-10 md:grid-cols-3">
            <section :for={section <- @sections} id={section.id} class="min-w-0">
              <h2 class={section_heading_classes()}>{section.title}</h2>
              <.section_rows rows={section.rows} />
              <p :if={section.note} class="mt-4 text-sm text-muted" data-role="note">
                {section.note}
              </p>
            </section>
          </div>
        </div>

        <section
          id="kontakt"
          aria-labelledby="contact-heading"
          class="scroll-mt-6 border-t border-line bg-white py-10 sm:py-14"
        >
          <div class="mx-auto grid max-w-[1376px] gap-8 px-4 sm:px-8 lg:grid-cols-[minmax(0,480px)_1fr] lg:gap-12">
            <div>
              <h2
                id="contact-heading"
                class="text-3xl font-extrabold leading-tight tracking-tight sm:text-[34px]"
              >
                Odpowiedź z pierwszej ręki
              </h2>
              <p
                data-role="contact-intro"
                class="mt-4 text-base leading-relaxed text-muted sm:text-[17px]"
              >
                Wiadomość trafia prosto do działu najmu {@property.owner.name}, czyli do osób, które znają aktualną dostępność i warunki. Pracujesz z doradcą? Dodaj go do rozmowy.
              </p>
            </div>

            <div
              :if={@sent_inquiry}
              id="inquiry-sent"
              role="status"
              class="flex flex-col items-start gap-3 rounded-xl bg-brand-tint p-7 ring-1 ring-brand-tint-border"
            >
              <h3 class="text-[22px] font-extrabold tracking-tight">
                {sent_heading(@sent_inquiry)}
              </h3>
              <p data-role="sent-message">
                {sent_message(@sent_inquiry, @property.owner.name)}
              </p>
              <div class="mt-2 flex flex-wrap items-center gap-3">
                <.button_link id="sent-back-to-map" navigate={@back_path} variant={:dark}>
                  <.icon name="hero-arrow-left" class="size-4" /> Wróć do mapy
                </.button_link>
                <.action_button id="send-another" phx-click="send_another" variant={:secondary}>
                  Wyślij kolejne zapytanie
                </.action_button>
              </div>
            </div>

            <.form
              :if={!@sent_inquiry}
              for={@form}
              id="inquiry-form"
              phx-change="validate"
              phx-submit="send"
              class="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3"
            >
              <.text_field
                field={@form[:name]}
                label="Imię i nazwisko"
                autocomplete="name"
                maxlength={Inquiry.max_length(:name)}
              />
              <.text_field
                field={@form[:company]}
                label="Firma"
                autocomplete="organization"
                maxlength={Inquiry.max_length(:company)}
              />
              <.text_field
                field={@form[:email]}
                type="email"
                label="E-mail służbowy"
                autocomplete="email"
                maxlength={Inquiry.max_length(:email)}
              />
              <.text_field
                field={@form[:area_needed_m2]}
                type="number"
                label="Potrzebna powierzchnia (m²)"
                min="1"
                inputmode="numeric"
              />
              <.select_field
                field={@form[:move_in]}
                label="Termin wprowadzenia"
                options={move_in_options()}
              />
              <.text_field
                field={@form[:advisor_email]}
                type="email"
                label="E-mail doradcy (opcjonalnie)"
                maxlength={Inquiry.max_length(:advisor_email)}
              />
              <.textarea_field
                field={@form[:message]}
                label="Wiadomość (opcjonalnie)"
                rows="3"
                maxlength={Inquiry.max_length(:message)}
                class="sm:col-span-2 lg:col-span-3"
              />
              <div class="mt-2 flex flex-col gap-3 sm:col-span-2 sm:flex-row sm:flex-wrap lg:col-span-3">
                <.submit_button
                  id="send-inquiry"
                  name="inquiry[kind]"
                  value="message"
                  phx-disable-with="Wysyłanie…"
                  class="min-h-[52px] whitespace-nowrap"
                >
                  Wyślij zapytanie do właściciela
                </.submit_button>
                <.submit_button
                  id="request-visit"
                  name="inquiry[kind]"
                  value="visit_request"
                  variant={:secondary}
                  phx-disable-with="Wysyłanie…"
                  class="min-h-[52px] whitespace-nowrap"
                >
                  <.icon name="hero-calendar-days" class="size-5" /> Umów wizytę na miejscu
                </.submit_button>
              </div>
            </.form>
          </div>
        </section>
      </div>

      <div
        :if={@viewer_index}
        id="photo-viewer"
        role="dialog"
        aria-modal="true"
        aria-label="Zdjęcia"
        phx-window-keydown="viewer_key"
        class="fixed inset-0 z-50 bg-ink/95 text-white"
      >
        <.focus_wrap
          id="photo-viewer-focus"
          phx-window-keydown={close_photo()}
          phx-key="Escape"
          class="flex h-full flex-col gap-3 p-4 sm:p-6"
        >
          <div class="flex items-center justify-between gap-4">
            <p id="photo-viewer-counter" class="text-sm font-semibold text-nav-muted">
              {@viewer_index + 1} / {length(@property.photos)}
            </p>
            <button
              type="button"
              id="photo-viewer-close"
              phx-click={close_photo()}
              phx-mounted={JS.focus()}
              class={viewer_button_classes()}
            >
              <.icon name="hero-x-mark" class="size-5" /> Zamknij
            </button>
          </div>
          <div class="flex min-h-0 flex-1 items-center justify-center">
            <img
              id="photo-viewer-image"
              src={Storage.url(Enum.at(@property.photos, @viewer_index).storage_key)}
              alt={photo_alt(@property, @viewer_index)}
              loading="lazy"
              width="1200"
              height="900"
              class="max-h-full max-w-full rounded-lg object-contain"
            />
          </div>
          <div class="flex items-center justify-center gap-3">
            <button
              type="button"
              id="photo-viewer-previous"
              phx-click="previous_photo"
              class={viewer_button_classes()}
            >
              <.icon name="hero-chevron-left" class="size-5" /> Poprzednie
            </button>
            <button
              type="button"
              id="photo-viewer-next"
              phx-click="next_photo"
              class={viewer_button_classes()}
            >
              Następne <.icon name="hero-chevron-right" class="size-5" />
            </button>
          </div>
        </.focus_wrap>
      </div>
    </Layouts.app>
    """
  end

  attr :map_style_url, :string, required: true
  attr :initial_view, :string, default: nil

  defp location_map(assigns) do
    ~H"""
    <div
      id="property-location-map"
      phx-hook="PropertyMap"
      phx-update="ignore"
      data-style-url={@map_style_url}
      data-initial-view={@initial_view}
      class="h-full w-full"
    >
    </div>
    """
  end

  attr :rows, :list, required: true
  attr :two_columns, :boolean, default: false

  defp section_rows(assigns) do
    ~H"""
    <dl class={[
      "mt-4",
      if(@two_columns, do: "lg:columns-2 lg:gap-x-12", else: "divide-y divide-line")
    ]}>
      <div
        :for={row <- @rows}
        data-role="row"
        class={[
          "flex justify-between gap-4 py-3 text-[15px]",
          @two_columns && "break-inside-avoid border-b border-line"
        ]}
      >
        <dt class="text-muted" data-role="label">{row.label}</dt>
        <dd class="text-right font-bold" data-role="value">{row.value}</dd>
      </div>
    </dl>
    """
  end

  defp section_heading_classes, do: "text-2xl font-extrabold tracking-tight"

  defp open_photo(index) do
    JS.push_focus()
    |> JS.push("open_photo", value: %{index: Integer.to_string(index)})
  end

  defp close_photo do
    "close_photo"
    |> JS.push()
    |> JS.pop_focus()
  end

  defp photo_alt(%Property{name: name}, index), do: "#{name}: zdjęcie #{index + 1}"

  defp photo_index(%Property{photos: photos}, index) when is_binary(index) do
    case Integer.parse(index) do
      {photo_index, ""} when photo_index >= 0 and photo_index < length(photos) -> photo_index
      _not_a_photo -> nil
    end
  end

  defp photo_index(_property, _index), do: nil

  defp step_viewer(%{assigns: %{viewer_index: nil}} = socket, _step), do: socket

  defp step_viewer(%{assigns: %{viewer_index: index, property: property}} = socket, step) do
    assign(socket, :viewer_index, Integer.mod(index + step, length(property.photos)))
  end

  defp viewer_button_classes do
    [
      "inline-flex min-h-11 items-center gap-1.5 rounded-lg px-4 text-sm font-bold text-white ring-1 ring-white/30",
      "transition-colors duration-150 hover:bg-white/10 hover:ring-white",
      "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
    ]
  end

  defp back_to_map_path(%Filter{} = search, %Property{id: property_id}) do
    query =
      search
      |> Filter.to_params()
      |> Map.put("nieruchomosc", property_id)

    ~p"/?#{query}"
  end

  defp search_filter(%{"szukaj" => search_query}) when is_binary(search_query) do
    search_query
    |> URI.decode_query()
    |> Filter.new()
  end

  defp search_filter(_params), do: %Filter{}

  defp show_property(socket, %Property{} = property, %Filter{} = search) do
    socket
    |> SEO.put(PropertyPage.seo(property))
    |> assign(:map_style_url, Application.fetch_env!(:aware_rental, :map_style_url))
    |> assign(:property, property)
    |> assign(:viewer_index, nil)
    |> assign(:back_path, back_to_map_path(search, property))
    |> assign(:key_facts, key_facts(property))
    |> assign(:gallery_photos, gallery_photos(property))
    |> assign(:location, location_section(property))
    |> assign(:sections, sections(property))
    |> assign(:prefilled_inquiry, Inquiries.prefilled_inquiry(property, search))
    |> show_empty_inquiry_form()
    |> tell_map_location(property)
    |> count_view(property)
  end

  defp show_empty_inquiry_form(socket) do
    form =
      socket.assigns.prefilled_inquiry
      |> Inquiries.change_inquiry(%{})
      |> to_form()

    socket
    |> assign(:sent_inquiry, nil)
    |> assign(:form, form)
  end

  defp inquiry_params(%{"inquiry" => inquiry_params}) when is_map(inquiry_params),
    do: inquiry_params

  defp inquiry_params(_params), do: %{}

  defp move_in_options do
    Enum.map(MoveIn.values(), &%{value: &1, label: MoveIn.label(&1)})
  end

  defp sent_heading(%Inquiry{kind: :message}), do: "Zapytanie wysłane"
  defp sent_heading(%Inquiry{kind: :visit_request}), do: "Prośba o wizytę wysłana"

  defp sent_message(%Inquiry{kind: :message}, owner_name),
    do: "Trafiło do działu najmu #{owner_name}. Odpowiedź przyjdzie na podany e-mail."

  defp sent_message(%Inquiry{kind: :visit_request}, owner_name),
    do: "Dział najmu #{owner_name} zaproponuje termin wizyty na podany e-mail."

  defp count_view(socket, %Property{} = property) do
    if connected?(socket), do: Properties.record_view(property)
    socket
  end

  defp tell_map_location(socket, %Property{} = property) do
    if connected?(socket) do
      push_map_points(socket, %{property: property})
    else
      socket
    end
  end

  defp key_facts(%Property{} = property) do
    [
      key_fact("total-area", format_area(property.total_area_m2), total_area_caption(property)),
      %{
        key_fact(
          "available-area",
          format_area(property.available_area_m2),
          available_caption(property)
        )
        | available_now?: property.status == :available
      },
      key_fact(
        "base-rent",
        base_rent_fact(property.base_rent_eur_m2),
        "Czynsz bazowy za m² miesięcznie"
      ),
      key_fact(
        "smallest-unit",
        smallest_unit_fact(property.smallest_unit_m2),
        "Najmniejszy moduł"
      ),
      key_fact("clear-height", metres(property.clear_height_m), clear_height_caption(property)),
      sixth_key_fact(property)
    ]
    |> Enum.reject(&is_nil(&1.value))
    |> Enum.map(&Map.put(&1, :figure?, String.match?(&1.value, ~r/\d/)))
  end

  defp key_fact(id, value, caption),
    do: %{id: id, value: value, caption: caption, available_now?: false}

  defp sixth_key_fact(%Property{distances: [%Distance{} = first | _distances]}),
    do: key_fact("distance", first.distance, first.place)

  defp sixth_key_fact(%Property{property_type: property_type}),
    do: key_fact("property-type", property_type(property_type), "Typ obiektu")

  defp total_area_caption(%Property{buildings: [_first, _second | _more] = buildings}),
    do: "Łącznie w #{length(buildings)} budynkach"

  defp total_area_caption(%Property{}), do: "Powierzchnia całkowita"

  defp available_caption(%Property{status: status, office_area_m2: office_area_m2}) do
    status
    |> available_area_name()
    |> with_offices(office_area_m2)
  end

  defp available_area_name(:available), do: "Magazyn od zaraz"
  defp available_area_name(_status), do: "Dostępna powierzchnia"

  defp with_offices(caption, nil), do: caption

  defp with_offices(caption, office_area_m2),
    do: "#{caption}, plus #{format_area(office_area_m2)} biura"

  defp clear_height_caption(%Property{floor_load_t_m2: nil}), do: "Wysokość składowania"

  defp clear_height_caption(%Property{floor_load_t_m2: floor_load_t_m2}),
    do: "Wysokość składowania, posadzka #{floor_load(floor_load_t_m2)}"

  defp gallery_photos(%Property{photos: photos}) do
    photos
    |> Enum.with_index()
    |> Enum.drop(1)
  end

  defp location_section(%Property{} = property) do
    rows =
      [
        row("Adres", property.address)
        | Enum.map(property.distances, &row(&1.place, &1.distance))
      ] ++
        [
          row("Miejscowość", property.town),
          row("Województwo", Voivodeships.name(property.voivodeship))
        ]

    %{id: "location", title: "Gdzie to jest", rows: Enum.reject(rows, &is_nil(&1.value))}
  end

  defp sections(%Property{} = property) do
    [
      %{
        id: "areas",
        title: "Powierzchnia",
        rows:
          [
            row("Całkowita", format_area(property.total_area_m2)),
            row(available_row_label(property.status), square_metres(property.available_area_m2)),
            row("Biuro w komplecie", square_metres(property.office_area_m2)),
            row("Najmniejszy moduł", square_metres(property.smallest_unit_m2))
            | Enum.map(property.buildings, &row(&1.name, format_area(&1.area_m2)))
          ] ++ [row("Termin oddania", completion_date(property))],
        note: nil
      },
      %{
        id: "technical",
        title: "Dane techniczne",
        rows: [
          row("Typ obiektu", property_type(property.property_type)),
          row("Wysokość składowania", metres(property.clear_height_m)),
          row("Siatka słupów", property.column_grid),
          row("Nośność posadzki", floor_load(property.floor_load_t_m2)),
          row("Ochrona przeciwpożarowa", property.fire_protection),
          row("Załadunek", property.loading),
          row("Oświetlenie", property.lighting),
          row("Certyfikat", property.certificate),
          row("Chłodnia", yes(property.cold_storage)),
          row("Ogrzewanie", yes(property.heating)),
          row("Standard spożywczy", yes(property.food_grade))
        ],
        note: nil
      },
      %{
        id: "lease-terms",
        title: "Warunki najmu",
        rows: [
          row("Czynsz bazowy", base_rent_rate(property.base_rent_eur_m2)),
          row("Opłata eksploatacyjna", service_charge(property.service_charge_pln_m2)),
          row("Najkrótsza umowa", min_lease(property.min_lease)),
          row("Biura", property.office_fit_out),
          row("Przeznaczenie", property.intended_use)
        ],
        note: lease_note(property)
      }
    ]
    |> Enum.map(fn section -> %{section | rows: Enum.reject(section.rows, &is_nil(&1.value))} end)
    |> Enum.reject(&(&1.rows == []))
  end

  defp available_row_label(:available), do: "Magazyn dostępny od zaraz"
  defp available_row_label(_status), do: "Dostępna"

  defp row(label, value), do: %{label: label, value: value}

  defp base_rent_fact(nil), do: "Na zapytanie"
  defp base_rent_fact(rent), do: Measures.with_unit(Measures.money(rent), "€")

  defp base_rent_rate(nil), do: nil
  defp base_rent_rate(rent), do: Measures.with_unit(Measures.money(rent), "€/m²/mies.")

  defp service_charge(nil), do: nil
  defp service_charge(charge), do: Measures.with_unit(Measures.money(charge), "zł/m²/mies.")

  defp smallest_unit_fact(nil), do: nil
  defp smallest_unit_fact(square_metres), do: "od #{format_area(square_metres)}"

  defp square_metres(nil), do: nil
  defp square_metres(square_metres), do: format_area(square_metres)

  defp metres(nil), do: nil
  defp metres(height), do: Measures.metres(height)

  defp floor_load(nil), do: nil
  defp floor_load(load), do: Measures.with_unit(Measures.decimal(load), "t/m²")

  defp property_type(nil), do: nil
  defp property_type(property_type), do: Property.property_type_label(property_type)

  defp yes(true), do: "Tak"
  defp yes(false), do: nil

  defp completion_date(%Property{status: status, completion_date: %Date{} = date})
       when status in [:under_construction, :planned],
       do: format_date(date)

  defp completion_date(%Property{}), do: nil

  defp min_lease(nil), do: nil
  defp min_lease(min_lease), do: min_lease_label(min_lease)

  defp lease_note(%Property{base_rent_eur_m2: nil, service_charge_pln_m2: nil}), do: nil
  defp lease_note(%Property{}), do: @lease_note
end
