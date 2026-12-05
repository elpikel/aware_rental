defmodule AwareRentalWeb.Panel.InquiriesLive do
  @moduledoc false
  use AwareRentalWeb, :live_view

  import AwareRentalWeb.FormComponents
  import AwareRentalWeb.PropertyComponents, only: [format_date: 1, property_path: 1]

  alias AwareRental.Inquiries
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Inquiries.Message
  alias AwareRental.Measures
  alias AwareRental.MoveIn
  alias AwareRental.Properties
  alias AwareRentalWeb.InquiryFilters

  @impl true
  def mount(_params, _session, socket) do
    properties = Properties.list_owner_offers(socket.assigns.current_scope)

    {:ok,
     socket
     |> assign(:page_title, "Zapytania")
     |> assign(:properties, properties)
     |> assign(:property_ids, Enum.map(properties, & &1.id))}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    filters = InquiryFilters.from_query(params, socket.assigns.property_ids)
    previously_selected = socket.assigns[:selected]

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> assign(:requested_id, params["z"])
     |> load_inquiries()
     |> keep_reply_draft_for_same_inquiry(previously_selected)}
  end

  @impl true
  def handle_event("filter", %{"filters" => filter_params}, socket) when is_map(filter_params) do
    filters = InquiryFilters.from_query(filter_params, socket.assigns.property_ids)
    {:noreply, push_patch(socket, to: inquiries_path(filters, nil))}
  end

  def handle_event("filter", _params, socket), do: {:noreply, socket}

  def handle_event("set_status", %{"inquiry" => %{"status" => status}}, socket) do
    with_selected(socket, fn inquiry ->
      case Inquiries.set_status(socket.assigns.current_scope, inquiry.id, status) do
        {:ok, _inquiry} ->
          {:noreply, show_after_change(socket, inquiry, "Status zmieniony.")}

        {:error, _changeset} ->
          {:noreply, put_flash(socket, :error, "Nie udało się zmienić statusu.")}
      end
    end)
  end

  def handle_event("set_status", _params, socket), do: {:noreply, socket}

  def handle_event("draft_reply", params, socket) do
    {:noreply, assign(socket, :reply_form, draft_reply_form(params))}
  end

  def handle_event("reply", params, socket) do
    with_selected(socket, fn inquiry ->
      scope = socket.assigns.current_scope

      typed = reply_params(params)

      case Inquiries.reply(scope, inquiry.id, typed) do
        {:ok, _inquiry} ->
          {:noreply,
           socket
           |> assign(:reply_form, empty_reply_form())
           |> show_after_change(inquiry, "Odpowiedź wysłana.")}

        {:error, changeset} ->
          {:noreply,
           assign(socket, :reply_form, to_form(typed, as: :reply, errors: changeset.errors))}
      end
    end)
  end

  def handle_event("propose_visit", _params, socket) do
    with_selected(socket, fn inquiry ->
      case Inquiries.propose_visit(socket.assigns.current_scope, inquiry.id) do
        {:ok, _inquiry} ->
          {:noreply, show_after_change(socket, inquiry, "Propozycja wizyty wysłana.")}

        {:error, _changeset} ->
          {:noreply, put_flash(socket, :error, "Nie udało się wysłać propozycji wizyty.")}
      end
    end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.panel flash={@flash} current_scope={@current_scope} current={:inquiries}>
      <div class="flex-1 bg-ground text-ink">
        <div class="mx-auto max-w-6xl px-4 py-6 sm:px-8 lg:py-10">
          <div class="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
            <div>
              <p id="owner-name" class="text-sm font-semibold text-muted">
                {@current_scope.owner.name}
              </p>
              <h1 class="mt-1 text-3xl font-extrabold leading-tight sm:text-4xl">Zapytania</h1>
            </div>
            <.button_link
              id="export-inquiries"
              href={export_path(@filters)}
              variant={:secondary}
              size={:small}
              class="shrink-0 self-start sm:self-auto"
            >
              <.icon name="hero-arrow-down-tray" class="size-4" /> Eksport
            </.button_link>
          </div>
          <p id="inquiries-intro" class="mt-3 max-w-2xl leading-relaxed text-muted">
            Zapytania ze stron nieruchomości, prośby o wizytę i pasujące zapotrzebowania najemców.
          </p>

          <.form
            for={@filter_form}
            id="inquiry-filters"
            phx-change="filter"
            class="mt-6 grid grid-cols-1 gap-3 sm:grid-cols-3"
          >
            <.select_field field={@filter_form[:status]} label="Status" options={status_options()} />
            <.select_field
              field={@filter_form[:nieruchomosc]}
              label="Nieruchomość"
              options={property_options(@properties)}
            />
            <.select_field field={@filter_form[:zrodlo]} label="Źródło" options={source_options()} />
          </.form>
          <p id="inquiries-count" class="mt-4 text-sm font-semibold text-muted">
            Wyniki: {@inquiry_count}
          </p>

          <div class="mt-3 grid grid-cols-1 gap-6 lg:grid-cols-[2fr_3fr]">
            <ul
              id="inquiries"
              phx-update="stream"
              class="flex flex-col gap-2 self-start"
            >
              <li
                id="no-inquiries"
                class="hidden rounded-xl bg-white p-6 text-center text-sm text-muted ring-1 ring-line only:block"
              >
                Brak zapytań dla tych filtrów.
              </li>
              <li :for={{dom_id, inquiry} <- @streams.inquiries} id={dom_id}>
                <.link
                  id={"inquiry-link-#{inquiry.id}"}
                  patch={inquiries_path(@filters, inquiry.id)}
                  aria-current={@selected && @selected.id == inquiry.id && "true"}
                  class={[
                    "flex items-start justify-between gap-3 rounded-xl bg-white p-4 ring-1 ring-line",
                    "transition duration-150 hover:-translate-y-px hover:shadow-md",
                    "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand",
                    "aria-[current=true]:ring-2 aria-[current=true]:ring-brand"
                  ]}
                >
                  <span class="min-w-0">
                    <span data-role="title" class="block font-bold">{inquiry_title(inquiry)}</span>
                    <span data-role="subtitle" class="mt-1 block truncate text-sm text-muted">
                      {inquiry_subtitle(inquiry)}
                    </span>
                  </span>
                  <.inquiry_status_pill status={inquiry.status} />
                </.link>
              </li>
            </ul>

            <.inquiry_detail
              :if={@selected}
              inquiry={@selected}
              status_form={@status_form}
              reply_form={@reply_form}
              focus={@focus_detail?}
            />
          </div>
        </div>
      </div>
    </Layouts.panel>
    """
  end

  attr :inquiry, Inquiry, required: true
  attr :status_form, Phoenix.HTML.Form, required: true
  attr :reply_form, Phoenix.HTML.Form, required: true
  attr :focus, :boolean, required: true

  defp inquiry_detail(assigns) do
    assigns = assign(assigns, :contact, Inquiry.tenant_contact(assigns.inquiry))

    ~H"""
    <section
      id="inquiry-detail"
      aria-labelledby={"inquiry-detail-heading-#{@inquiry.id}"}
      class="min-w-0 rounded-xl bg-white p-5 shadow-sm ring-1 ring-line sm:p-6"
    >
      <div class="flex flex-col gap-4 sm:flex-row sm:items-start sm:justify-between">
        <div class="min-w-0">
          <h2
            id={"inquiry-detail-heading-#{@inquiry.id}"}
            tabindex="-1"
            phx-mounted={@focus && JS.focus()}
            class="scroll-mt-4 text-xl font-extrabold focus:outline-none"
          >
            {inquiry_title(@inquiry)}
          </h2>
          <p id="inquiry-tenant" class="mt-1 font-semibold text-muted">
            {Inquiry.tenant_label(@inquiry)}
          </p>
        </div>
        <.form
          for={@status_form}
          id="inquiry-status-form"
          phx-change="set_status"
          class="w-full sm:w-52"
        >
          <.select_field
            field={@status_form[:status]}
            label="Status zapytania"
            label_hidden
            options={detail_status_options()}
          />
        </.form>
      </div>

      <dl id="inquiry-facts" class="mt-5 divide-y divide-line">
        <div data-role="row" class="flex justify-between gap-4 py-2.5 text-sm">
          <dt data-role="label" class="text-muted">Nieruchomość</dt>
          <dd data-role="value" class="text-right font-semibold">
            <.link
              id="inquiry-property-link"
              navigate={property_path(@inquiry.property)}
              class="text-brand-strong underline-offset-4 hover:underline"
            >
              {@inquiry.property.name}
            </.link>
          </dd>
        </div>
        <div data-role="row" class="flex justify-between gap-4 py-2.5 text-sm">
          <dt data-role="label" class="text-muted">Potrzebna powierzchnia</dt>
          <dd data-role="value" class="text-right font-semibold">
            {Measures.square_metres(@inquiry.area_needed_m2)}
          </dd>
        </div>
        <div data-role="row" class="flex justify-between gap-4 py-2.5 text-sm">
          <dt data-role="label" class="text-muted">Termin wprowadzenia</dt>
          <dd data-role="value" class="text-right font-semibold">
            {MoveIn.label(@inquiry.move_in)}
          </dd>
        </div>
        <div data-role="row" class="flex justify-between gap-4 py-2.5 text-sm">
          <dt data-role="label" class="text-muted">Źródło</dt>
          <dd data-role="value" class="text-right font-semibold">
            {Inquiry.source_label(@inquiry.kind)}
          </dd>
        </div>
        <div :if={@contact} data-role="row" class="flex justify-between gap-4 py-2.5 text-sm">
          <dt data-role="label" class="text-muted">Kontakt</dt>
          <dd data-role="value" class="min-w-0 text-right font-semibold">
            {@contact.name},
            <a
              id="inquiry-email"
              href={"mailto:#{@contact.email}"}
              class="break-all text-brand-strong underline-offset-4 hover:underline"
            >
              {@contact.email}
            </a>
          </dd>
        </div>
        <div data-role="row" class="flex justify-between gap-4 py-2.5 text-sm">
          <dt data-role="label" class="text-muted">Doradca w rozmowie</dt>
          <dd data-role="value" class="text-right font-semibold">
            {if Inquiry.advisor_in_conversation?(@inquiry), do: "Tak", else: "Nie"}
          </dd>
        </div>
      </dl>

      <h3 class="mt-6 font-bold">Wiadomości</h3>
      <ol id="inquiry-messages" class="mt-3 flex flex-col gap-3">
        <li :if={@inquiry.messages == []} id="no-messages" class="text-sm text-muted">
          Brak wiadomości.
        </li>
        <li
          :for={message <- @inquiry.messages}
          id={"message-#{message.id}"}
          class={[
            "max-w-[90%] rounded-xl px-4 py-3",
            if(message.author == :owner,
              do: "self-end bg-brand-soft",
              else: "self-start bg-ground"
            )
          ]}
        >
          <p data-role="meta" class="text-xs font-semibold text-muted">{message_meta(message)}</p>
          <p data-role="body" class="mt-1 text-sm leading-relaxed break-words whitespace-pre-line">
            {message.body}
          </p>
        </li>
      </ol>

      <.form
        for={@reply_form}
        id="reply-form"
        phx-change="draft_reply"
        phx-submit="reply"
        class="mt-6"
      >
        <.textarea_field
          field={@reply_form[:body]}
          label="Odpowiedź"
          rows="4"
          maxlength={Message.max_body_length()}
        />
        <div class="mt-3 flex flex-col gap-2 sm:flex-row sm:justify-end">
          <.action_button
            id="propose-visit"
            phx-click="propose_visit"
            phx-disable-with="Wysyłanie…"
            variant={:secondary}
            size={:small}
          >
            <.icon name="hero-calendar-days" class="size-4" /> Zaproponuj wizytę
          </.action_button>
          <.submit_button id="send-reply" size={:small} phx-disable-with="Wysyłanie…">
            Wyślij odpowiedź
          </.submit_button>
        </div>
      </.form>
    </section>
    """
  end

  attr :status, :atom, required: true

  defp inquiry_status_pill(assigns) do
    ~H"""
    <span
      data-role="status"
      class={[
        "shrink-0 rounded-full px-2.5 py-0.5 text-xs font-semibold",
        status_pill_classes(@status)
      ]}
    >
      {Inquiry.status_label(@status)}
    </span>
    """
  end

  defp load_inquiries(socket) do
    scope = socket.assigns.current_scope
    inquiries = Inquiries.list_owner_inquiries(scope, socket.assigns.filters)
    selected = selected_inquiry(scope, socket.assigns.requested_id, inquiries)

    socket
    |> assign(:inquiry_count, length(inquiries))
    |> assign(:selected, selected)
    |> assign(:focus_detail?, requested?(selected, socket.assigns.requested_id))
    |> assign(:filter_form, filter_form(socket.assigns.filters))
    |> assign(:status_form, status_form(selected))
    |> stream(:inquiries, inquiries, reset: true)
  end

  defp keep_reply_draft_for_same_inquiry(
         %{assigns: %{selected: %Inquiry{id: inquiry_id}, reply_form: _draft}} = socket,
         %Inquiry{id: inquiry_id}
       ),
       do: socket

  defp keep_reply_draft_for_same_inquiry(socket, _previously_selected),
    do: assign(socket, :reply_form, empty_reply_form())

  defp empty_reply_form, do: to_form(%{"body" => ""}, as: :reply)

  defp draft_reply_form(%{"reply" => %{"body" => body}}) when is_binary(body),
    do: to_form(%{"body" => String.slice(body, 0, Message.max_body_length())}, as: :reply)

  defp draft_reply_form(_params), do: empty_reply_form()

  defp show_after_change(socket, %Inquiry{id: inquiry_id}, message) do
    socket
    |> put_flash(:info, message)
    |> push_patch(to: inquiries_path(socket.assigns.filters, inquiry_id))
  end

  defp selected_inquiry(scope, requested_id, inquiries) when is_binary(requested_id) do
    Inquiries.get_owner_inquiry!(scope, requested_id)
  rescue
    Ecto.NoResultsError -> selected_inquiry(scope, nil, inquiries)
  end

  defp selected_inquiry(_scope, _requested_id, []), do: nil

  defp selected_inquiry(scope, _requested_id, [first | _inquiries]),
    do: Inquiries.get_owner_inquiry!(scope, first.id)

  defp requested?(%Inquiry{id: id}, requested_id), do: requested_id == Integer.to_string(id)
  defp requested?(nil, _requested_id), do: false

  defp with_selected(%{assigns: %{selected: nil}} = socket, _action), do: {:noreply, socket}

  defp with_selected(%{assigns: %{selected: inquiry}} = socket, action) do
    action.(inquiry)
  rescue
    Ecto.NoResultsError -> {:noreply, put_flash(socket, :error, "Nie znaleziono.")}
  end

  defp reply_params(%{"reply" => %{} = reply_params}), do: reply_params
  defp reply_params(_params), do: %{}

  defp inquiries_path(filters, selected_id) do
    query =
      filters
      |> InquiryFilters.to_query()
      |> put_selected(selected_id)

    if query == %{}, do: ~p"/panel/zapytania", else: ~p"/panel/zapytania?#{query}"
  end

  defp put_selected(query, nil), do: query
  defp put_selected(query, selected_id), do: Map.put(query, :z, Integer.to_string(selected_id))

  defp export_path(filters) do
    case InquiryFilters.to_query(filters) do
      query when query == %{} -> ~p"/panel/zapytania.csv"
      query -> ~p"/panel/zapytania.csv?#{query}"
    end
  end

  defp filter_form(%{status: status, property_id: property_id, kind: kind}) do
    to_form(
      %{
        "status" => to_string(status),
        "nieruchomosc" => to_string(property_id),
        "zrodlo" => to_string(kind)
      },
      as: :filters
    )
  end

  defp status_form(nil), do: to_form(%{"status" => ""}, as: :inquiry)

  defp status_form(%Inquiry{status: status}),
    do: to_form(%{"status" => Atom.to_string(status)}, as: :inquiry)

  defp status_options do
    [
      %{value: "", label: "Wszystkie statusy"}
      | detail_status_options()
    ]
  end

  defp detail_status_options do
    Enum.map(Inquiry.statuses(), &%{value: &1, label: Inquiry.status_label(&1)})
  end

  defp property_options(properties) do
    [
      %{value: "", label: "Wszystkie nieruchomości"}
      | Enum.map(properties, &%{value: &1.id, label: &1.name})
    ]
  end

  defp source_options do
    [
      %{value: "", label: "Wszystkie źródła"}
      | Enum.map(Inquiry.kinds(), &%{value: &1, label: Inquiry.source_label(&1)})
    ]
  end

  defp inquiry_title(%Inquiry{} = inquiry) do
    "#{Measures.square_metres(inquiry.area_needed_m2)}, #{inquiry.move_in |> MoveIn.label() |> String.downcase()}"
  end

  defp inquiry_subtitle(%Inquiry{} = inquiry) do
    Enum.join(
      [
        inquiry.property.name,
        Inquiry.source_short_label(inquiry.kind),
        format_date(DateTime.to_date(inquiry.inserted_at))
      ],
      " · "
    )
  end

  defp message_meta(%Message{author: author, inserted_at: inserted_at}) do
    "#{author_label(author)} · #{format_date(DateTime.to_date(inserted_at))}"
  end

  defp author_label(:tenant), do: "Najemca"
  defp author_label(:owner), do: "Ty"

  defp status_pill_classes(:new), do: "border border-dashed border-brand text-brand-strong"
  defp status_pill_classes(:taken_up), do: "bg-brand-soft text-brand-strong"
  defp status_pill_classes(status) when status in [:qualified, :visit], do: "bg-ink text-white"
  defp status_pill_classes(:closed), do: "border border-dashed border-border text-muted"
end
