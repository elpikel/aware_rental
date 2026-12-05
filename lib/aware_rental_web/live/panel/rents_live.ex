defmodule AwareRentalWeb.Panel.RentsLive do
  @moduledoc false
  use AwareRentalWeb, :live_view

  import AwareRentalWeb.FormComponents
  import AwareRentalWeb.PropertyComponents

  alias AwareRental.Properties
  alias AwareRental.Properties.Property
  alias AwareRental.Voivodeships

  @impl true
  def mount(_params, _session, socket) do
    properties = Properties.list_owner_properties_without_rent(socket.assigns.current_scope)

    {:ok,
     socket
     |> assign(:page_title, "Uzupełnij stawki")
     |> assign(:missing_rent_ids, MapSet.new(properties, & &1.id))
     |> assign(:rent_forms, %{})
     |> stream(:properties, properties)}
  end

  @impl true
  def handle_event("save_rent", params, socket) do
    scope = socket.assigns.current_scope

    case Properties.set_base_rent(scope, params["property_id"], rent_params(params)) do
      {:ok, property} ->
        {:noreply,
         socket
         |> update(:missing_rent_ids, &MapSet.delete(&1, property.id))
         |> update(:rent_forms, &Map.delete(&1, property.id))
         |> stream_delete(:properties, property)
         |> put_flash(:info, "Zapisano stawkę dla #{property.name}.")}

      {:error, %Ecto.Changeset{data: %Property{} = property} = changeset} ->
        {:noreply, show_rent_errors(socket, property, changeset)}
    end
  rescue
    Ecto.NoResultsError -> {:noreply, put_flash(socket, :error, "Nie znaleziono.")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.panel flash={@flash} current_scope={@current_scope} current={:rents}>
      <div class="flex-1 bg-ground text-ink">
        <div class="mx-auto max-w-4xl px-4 py-6 sm:px-8 lg:py-10">
          <.link
            navigate={~p"/panel"}
            id="rents-back-link"
            class={[
              "inline-flex min-h-11 items-center gap-1.5 text-sm font-semibold text-muted",
              "transition-colors duration-150 hover:text-ink",
              "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
            ]}
          >
            <.icon name="hero-arrow-left" class="size-4" /> Wróć do panelu
          </.link>
          <h1 class="mt-2 text-3xl font-extrabold leading-tight sm:text-4xl">Uzupełnij stawki</h1>
          <p id="rents-intro" class="mt-3 max-w-2xl leading-relaxed text-muted">
            Najemcy mogą filtrować i sortować po cenie. Oferta bez stawki wypada z takich wyników.
          </p>

          <%= if MapSet.size(@missing_rent_ids) > 0 do %>
            <p id="rents-missing-count" class="mt-6 text-sm font-semibold text-brand-strong">
              Brakuje stawek: {MapSet.size(@missing_rent_ids)}
            </p>
          <% else %>
            <div
              id="rents-done"
              class="mt-6 flex flex-col items-start gap-4 rounded-xl bg-white p-6 shadow-sm ring-1 ring-line"
            >
              <p class="font-semibold">Wszystkie oferty mają stawkę.</p>
              <.button_link id="rents-done-back-link" navigate={~p"/panel"} variant={:secondary}>
                Wróć do panelu
              </.button_link>
            </div>
          <% end %>

          <ul id="missing-rents" phx-update="stream" class="mt-4 flex flex-col gap-3">
            <li
              :for={{dom_id, property} <- @streams.properties}
              id={dom_id}
              class="rounded-xl bg-white p-5 shadow-sm ring-1 ring-line"
            >
              <div class="flex flex-col gap-4 md:flex-row md:items-end md:justify-between">
                <div class="min-w-0">
                  <h2 data-role="name" class="font-bold leading-snug">{property.name}</h2>
                  <p data-role="details" class="mt-1 text-sm text-muted">
                    {property.town}, {Voivodeships.name(property.voivodeship)} · {format_area(
                      property.total_area_m2
                    )}
                  </p>
                </div>
                <.rent_row_form
                  property={property}
                  form={Map.get(@rent_forms, property.id, rent_form(property))}
                />
              </div>
            </li>
          </ul>
        </div>
      </div>
    </Layouts.panel>
    """
  end

  attr :property, Property, required: true
  attr :form, Phoenix.HTML.Form, required: true

  defp rent_row_form(assigns) do
    ~H"""
    <.form
      for={@form}
      id={"rent-form-#{@property.id}"}
      phx-submit="save_rent"
      class="flex flex-col items-start gap-2 md:w-64"
    >
      <input type="hidden" name="property_id" value={@property.id} />
      <.text_field
        field={@form[:base_rent_eur_m2]}
        label="Czynsz bazowy (€/m²/mies.)"
        inputmode="decimal"
        autocomplete="off"
        maxlength="32"
        class="w-full"
      />
      <.submit_button id={"save-rent-#{@property.id}"} size={:small} phx-disable-with="Zapisywanie…">
        Zapisz
      </.submit_button>
    </.form>
    """
  end

  defp show_rent_errors(socket, %Property{id: property_id} = property, changeset) do
    if MapSet.member?(socket.assigns.missing_rent_ids, property_id) do
      socket
      |> update(:rent_forms, &Map.put(&1, property_id, rent_form(changeset, property_id)))
      |> stream_insert(:properties, property)
    else
      socket
    end
  end

  defp rent_params(%{"rent" => %{} = rent_params}), do: rent_params
  defp rent_params(_params), do: %{}

  defp rent_form(%Property{id: property_id}) do
    to_form(%{"base_rent_eur_m2" => ""}, as: :rent, id: "rent-#{property_id}")
  end

  defp rent_form(%Ecto.Changeset{} = changeset, property_id) do
    to_form(changeset.params, as: :rent, id: "rent-#{property_id}", errors: changeset.errors)
  end
end
