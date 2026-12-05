defmodule AwareRentalWeb.SpaceRequestLive do
  @moduledoc false
  use AwareRentalWeb, :live_view

  import AwareRentalWeb.FormComponents

  alias AwareRental.MoveIn
  alias AwareRental.Properties.Filter
  alias AwareRental.Properties.Property
  alias AwareRental.SpaceRequests
  alias AwareRental.SpaceRequests.SpaceRequest
  alias AwareRental.Voivodeships
  alias AwareRentalWeb.SEO

  @impl true
  def mount(params, _session, socket) do
    filter = Filter.new(params)

    {:ok,
     socket
     |> SEO.put(
       SEO.page(%{
         title: "Zgłoś zapotrzebowanie na magazyn",
         description:
           "Opisz, jakiej powierzchni magazynowej lub produkcyjnej szukasz. Przekażemy zapotrzebowanie właścicielom pasujących obiektów, a oni odezwą się bezpośrednio.",
         canonical_path: ~p"/zapotrzebowanie"
       })
     )
     |> assign(:back_path, ~p"/?#{Filter.to_params(filter)}")
     |> assign(:sent, false)
     |> assign(:initial_space_request, SpaceRequests.from_filter(filter))
     |> show_form()}
  end

  @impl true
  def handle_event("validate", params, socket) do
    changeset =
      socket.assigns.initial_space_request
      |> SpaceRequests.change_space_request(space_request_params(params))
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :form, to_form(changeset))}
  end

  def handle_event("save", params, socket) do
    case SpaceRequests.create_space_request(
           space_request_params(params),
           %{panel_url: url(~p"/panel/zapytania")}
         ) do
      {:ok, _space_request} -> {:noreply, assign(socket, :sent, true)}
      {:error, changeset} -> {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  def handle_event("another", _params, socket) do
    {:noreply,
     socket
     |> assign(:sent, false)
     |> assign(:initial_space_request, SpaceRequests.from_filter(%Filter{}))
     |> show_form()}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} current={:space_request}>
      <div class="flex-1 bg-ground text-ink lg:min-h-0 lg:overflow-y-auto">
        <div class="mx-auto max-w-6xl px-4 py-6 sm:px-8 lg:py-10">
          <.link
            navigate={@back_path}
            id="back-to-map"
            class={[
              "-ml-2 inline-flex min-h-11 items-center gap-1.5 rounded-lg px-2 text-sm font-semibold text-muted",
              "transition-colors duration-150 hover:bg-white hover:text-ink",
              "focus-visible:outline-2 focus-visible:outline-brand"
            ]}
          >
            <.icon name="hero-arrow-left" class="size-4" /> Wróć do mapy
          </.link>

          <h1 class="mt-4 text-3xl font-extrabold leading-tight sm:text-4xl">
            Zgłoś zapotrzebowanie
          </h1>
          <p id="space-request-intro" class="mt-3 max-w-2xl leading-relaxed text-muted">
            Opisz, jakiej powierzchni potrzebujesz. Wyślemy opis do właścicieli z pasującą ofertą, także taką, której nie ma jeszcze na mapie.
          </p>

          <div class="mt-8 grid items-start gap-6 lg:grid-cols-[minmax(0,1fr)_320px]">
            <div
              :if={@sent}
              id="space-request-sent"
              role="status"
              class="flex flex-col items-start gap-3 rounded-xl bg-brand-soft p-6 ring-1 ring-brand/40 sm:p-8"
            >
              <span class="inline-flex size-10 items-center justify-center rounded-full bg-brand text-ink">
                <.icon name="hero-check" class="size-5" />
              </span>
              <h2 class="text-lg font-bold">Zapotrzebowanie wysłane</h2>
              <p data-role="sent-message" class="max-w-prose">
                Trafiło do właścicieli z pasującą powierzchnią. Odpowiedzi przyjdą na podany e-mail. Kopię zgłoszenia wysłaliśmy też do Ciebie.
              </p>
              <div class="mt-2 flex flex-wrap items-center gap-3">
                <.button_link
                  id="sent-back-to-map"
                  navigate={@back_path}
                  variant={:dark}
                  size={:small}
                >
                  <.icon name="hero-arrow-left" class="size-4" /> Wróć do mapy
                </.button_link>
                <.action_button
                  id="another-space-request"
                  phx-click="another"
                  variant={:secondary}
                  size={:small}
                >
                  Zgłoś kolejne
                </.action_button>
              </div>
            </div>

            <.form
              :if={!@sent}
              for={@form}
              id="space-request-form"
              phx-change="validate"
              phx-submit="save"
              class="flex flex-col gap-6"
            >
              <.form_group id="where-and-how-much" legend="Gdzie i ile">
                <.select_field
                  field={@form[:voivodeship]}
                  label="Województwo"
                  options={voivodeship_options()}
                  class="sm:col-span-2"
                />
                <.text_field
                  field={@form[:area_min_m2]}
                  type="number"
                  label="Powierzchnia magazynu od (m²)"
                  min="1"
                  inputmode="numeric"
                />
                <.text_field
                  field={@form[:area_max_m2]}
                  type="number"
                  label="Powierzchnia magazynu do (m²)"
                  min="1"
                  inputmode="numeric"
                />
                <.text_field
                  field={@form[:office_area_m2]}
                  type="number"
                  label="Biuro (m²)"
                  min="0"
                  inputmode="numeric"
                />
              </.form_group>

              <.form_group id="when-and-how-long" legend="Kiedy i na jak długo">
                <.select_field
                  field={@form[:move_in]}
                  label="Termin wprowadzenia"
                  options={move_in_options()}
                />
                <.select_field
                  field={@form[:lease_length]}
                  label={SpaceRequest.field_label(:lease_length)}
                  options={lease_length_options()}
                />
              </.form_group>

              <.form_group id="requirements" legend="Wymagania">
                <.select_field
                  field={@form[:property_type]}
                  label={SpaceRequest.field_label(:property_type)}
                  options={property_type_options()}
                />
                <.select_field
                  field={@form[:min_clear_height_m]}
                  label={SpaceRequest.field_label(:min_clear_height_m)}
                  options={clear_height_options()}
                />
                <div class="flex flex-wrap gap-x-5 gap-y-1 sm:col-span-2">
                  <.checkbox_field
                    :for={requirement <- SpaceRequest.requirements()}
                    field={@form[requirement.field]}
                    label={requirement.label}
                  />
                </div>
                <.textarea_field
                  field={@form[:other_requirements]}
                  label="Inne wymagania"
                  rows="4"
                  maxlength={SpaceRequest.max_length(:other_requirements)}
                  class="sm:col-span-2"
                />
              </.form_group>

              <.form_group id="contact" legend="Kontakt">
                <.text_field
                  field={@form[:name]}
                  label="Imię i nazwisko"
                  autocomplete="name"
                  maxlength={SpaceRequest.max_length(:name)}
                />
                <.text_field
                  field={@form[:company]}
                  label="Firma"
                  autocomplete="organization"
                  maxlength={SpaceRequest.max_length(:company)}
                />
                <.text_field
                  field={@form[:email]}
                  type="email"
                  label="E-mail służbowy"
                  autocomplete="email"
                  maxlength={SpaceRequest.max_length(:email)}
                />
                <.text_field
                  field={@form[:phone]}
                  type="text"
                  label="Telefon"
                  autocomplete="tel"
                  inputmode="tel"
                  maxlength={SpaceRequest.max_length(:phone)}
                />
                <.text_field
                  field={@form[:advisor_email]}
                  type="email"
                  label="E-mail doradcy (opcjonalnie)"
                  maxlength={SpaceRequest.max_length(:advisor_email)}
                  class="sm:col-span-2"
                />
                <.radio_group_field
                  field={@form[:show_company]}
                  legend="Co zobaczą właściciele"
                  options={show_company_options()}
                  class="sm:col-span-2"
                />
              </.form_group>

              <div class="flex flex-col gap-3 sm:flex-row sm:items-center">
                <.submit_button id="send-space-request" phx-disable-with="Wysyłanie…">
                  Wyślij zapotrzebowanie
                </.submit_button>
                <.button_link navigate={@back_path} id="cancel-space-request" variant={:ghost}>
                  Anuluj i wróć do mapy
                </.button_link>
              </div>
            </.form>

            <aside
              id="space-request-next-steps"
              aria-labelledby="space-request-next-steps-heading"
              class="rounded-xl bg-white p-6 shadow-sm ring-1 ring-line lg:sticky lg:top-6"
            >
              <h2 id="space-request-next-steps-heading" class="text-base font-bold">
                Co się stanie dalej
              </h2>
              <ol class="mt-4 flex flex-col gap-4 text-sm">
                <li
                  :for={{step, number} <- Enum.with_index(next_steps(), 1)}
                  class="flex gap-3"
                >
                  <span
                    aria-hidden="true"
                    class="inline-flex size-6 shrink-0 items-center justify-center rounded-full bg-brand-soft text-xs font-bold text-brand-strong"
                  >
                    {number}
                  </span>
                  <span data-role="step">{step}</span>
                </li>
              </ol>
              <p data-role="free-note" class="mt-5 border-t border-line pt-4 text-[13px] text-muted">
                Zgłoszenie jest bezpłatne i do niczego nie zobowiązuje.
              </p>
            </aside>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  attr :id, :string, required: true
  attr :legend, :string, required: true
  slot :inner_block, required: true

  defp form_group(assigns) do
    ~H"""
    <fieldset id={@id} class="rounded-xl bg-white p-6 shadow-sm ring-1 ring-line sm:p-8">
      <legend class="float-left mb-5 w-full text-lg font-bold">{@legend}</legend>
      <div class="clear-left grid grid-cols-1 gap-4 sm:grid-cols-2">
        {render_slot(@inner_block)}
      </div>
    </fieldset>
    """
  end

  defp show_form(socket) do
    form =
      socket.assigns.initial_space_request
      |> SpaceRequests.change_space_request(%{})
      |> to_form()

    assign(socket, :form, form)
  end

  defp space_request_params(%{"space_request" => space_request_params})
       when is_map(space_request_params),
       do: space_request_params

  defp space_request_params(_params), do: %{}

  defp voivodeship_options do
    [
      %{value: nil, label: "Cała Polska"}
      | Enum.map(Voivodeships.all(), &%{value: &1.slug, label: &1.name})
    ]
  end

  defp move_in_options, do: Enum.map(MoveIn.values(), &%{value: &1, label: MoveIn.label(&1)})

  defp lease_length_options do
    SpaceRequest
    |> Ecto.Enum.values(:lease_length)
    |> Enum.map(&%{value: &1, label: SpaceRequest.lease_length_label(&1)})
  end

  defp property_type_options do
    [
      %{value: nil, label: "Dowolny"}
      | SpaceRequest
        |> Ecto.Enum.values(:property_type)
        |> Enum.map(&%{value: &1, label: Property.property_type_label(&1)})
    ]
  end

  defp clear_height_options do
    [
      %{value: nil, label: "Dowolna"}
      | Enum.map(
          SpaceRequest.clear_heights_m(),
          &%{value: &1, label: SpaceRequest.clear_height_label(&1)}
        )
    ]
  end

  defp show_company_options do
    [
      %{value: true, label: "Pokaż właścicielom nazwę firmy"},
      %{value: false, label: "Pokaż tylko parametry, bez nazwy firmy"}
    ]
  end

  defp next_steps do
    [
      "Dopasujemy zgłoszenie do wolnych modułów i obiektów w budowie.",
      "Właściciele z pasującą ofertą zobaczą je w swoim panelu.",
      "Odpowiedzą bezpośrednio do Ciebie, a jeśli podasz doradcę, także do niego."
    ]
  end
end
