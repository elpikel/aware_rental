defmodule AwareRentalWeb.Panel.InquiriesLive do
  @moduledoc false
  use AwareRentalWeb, :live_view

  import AwareRentalWeb.FormComponents
  import AwareRentalWeb.PagingComponents
  import AwareRentalWeb.PropertyComponents, only: [format_date: 1, property_path: 1]

  alias AwareRental.Inquiries
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Inquiries.Message
  alias AwareRental.Measures
  alias AwareRental.MoveIn
  alias AwareRental.Properties
  alias AwareRental.Properties.Property
  alias AwareRental.SpaceRequests.SpaceRequest
  alias AwareRentalWeb.InquiryFilters
  alias AwareRentalWeb.Paging

  @page_size 50

  @impl true
  def mount(_params, _session, socket) do
    properties = Properties.list_owner_offers(socket.assigns.current_scope)

    {:ok,
     socket
     |> assign(:page_title, "Zapytania")
     |> assign(:properties, properties)
     |> assign(:property_ids, Enum.map(properties, & &1.id))
     |> assign(:page_size, @page_size)
     |> assign(:filters, nil)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    filters = InquiryFilters.from_query(params, socket.assigns.property_ids)
    previously_selected = socket.assigns[:selected]

    {:noreply,
     socket
     |> assign(:requested_id, params["z"])
     |> show_inquiries(filters, previously_selected)
     |> keep_reply_draft_for_same_inquiry(previously_selected)}
  end

  @impl true
  def handle_event("filter", %{"filters" => filter_params}, socket) when is_map(filter_params) do
    filters = InquiryFilters.from_query(filter_params, socket.assigns.property_ids)
    {:noreply, push_patch(socket, to: inquiries_path(filters, nil))}
  end

  def handle_event("filter", _params, socket), do: {:noreply, socket}

  def handle_event("load_more", _params, socket) do
    page = fetch_page(socket.assigns, socket.assigns.last_loaded_inquiry)

    {:noreply,
     socket
     |> update(
       :loaded_inquiry_ids,
       &MapSet.union(&1, MapSet.new(page.rows, fn row -> row.id end))
     )
     |> assign_page_end(page)
     |> assign(:focus_inquiry_id, if(page.more?, do: nil, else: first_id(page.rows)))
     |> stream(:inquiries, page.rows)}
  end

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
        <div class="mx-auto max-w-[1376px] px-4 py-6 sm:px-8 lg:py-10">
          <div class="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
            <div class="max-w-2xl">
              <p id="owner-name" class="text-sm font-semibold text-muted">
                {@current_scope.owner.name}
              </p>
              <h1 class="mt-1 text-3xl font-extrabold leading-tight sm:text-4xl">Zapytania</h1>
              <p id="inquiries-intro" class="mt-3 text-[15px] leading-relaxed text-muted">
                Zapytania ze stron nieruchomości, prośby o wizytę i pasujące zapotrzebowania najemców.
              </p>
            </div>
            <.button_link
              id="export-inquiries"
              href={export_path(@filters)}
              variant={:secondary}
              class="shrink-0 self-start sm:self-auto"
            >
              <.icon name="hero-arrow-down-tray" class="size-4" /> Eksport
            </.button_link>
          </div>

          <div
            id="inquiry-filter-card"
            class="mt-6 flex flex-wrap items-center gap-3 rounded-xl bg-white px-4 py-3 shadow-sm ring-1 ring-line"
          >
            <.form
              for={@filter_form}
              id="inquiry-filters"
              phx-change="filter"
              class="flex w-full flex-col gap-3 sm:w-auto sm:flex-row sm:flex-wrap"
            >
              <.select_field
                field={@filter_form[:status]}
                label="Status"
                label_hidden
                options={status_options()}
                class="sm:w-64"
              />
              <.select_field
                field={@filter_form[:nieruchomosc]}
                label="Nieruchomość"
                label_hidden
                options={property_options(@properties)}
                class="sm:w-72"
              />
              <.select_field
                field={@filter_form[:zrodlo]}
                label="Źródło"
                label_hidden
                options={source_options()}
                class="sm:w-72"
              />
            </.form>
            <p id="inquiries-count" aria-live="polite" class="text-sm text-muted sm:ml-auto">
              Wyniki: {@inquiry_count}
            </p>
          </div>

          <div class="mt-4 grid grid-cols-1 gap-6 lg:grid-cols-[minmax(0,5fr)_minmax(0,7fr)]">
            <div class="flex min-w-0 flex-col gap-3 self-start">
              <ul
                id="inquiries"
                phx-update="stream"
                class="divide-y divide-line overflow-hidden rounded-xl bg-white shadow-sm ring-1 ring-line"
              >
                <li id="no-inquiries" class="hidden px-4 py-5 text-[15px] text-muted only:block">
                  Brak zapytań dla tych filtrów.
                </li>
                <li :for={{dom_id, inquiry} <- @streams.inquiries} id={dom_id}>
                  <.link
                    id={"inquiry-link-#{inquiry.id}"}
                    patch={inquiries_path(@filters, inquiry.id)}
                    phx-mounted={@focus_inquiry_id == inquiry.id && JS.focus()}
                    aria-current={@selected && @selected.id == inquiry.id && "true"}
                    class={[
                      "flex items-center justify-between gap-3 px-4 py-3.5",
                      "transition-colors duration-150 hover:bg-ground",
                      "focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-brand",
                      "aria-[current=true]:bg-brand-tint",
                      "aria-[current=true]:shadow-[inset_3px_0_0_var(--color-brand)]"
                    ]}
                  >
                    <span class="min-w-0">
                      <span data-role="title" class="block text-[15px] font-bold">
                        {inquiry_title(inquiry)}
                      </span>
                      <span data-role="subtitle" class="mt-0.5 block truncate text-[13px] text-muted">
                        {inquiry_subtitle(inquiry)}
                      </span>
                    </span>
                    <.inquiry_status_pill status={inquiry.status} />
                  </.link>
                </li>
              </ul>
              <.load_more
                id="load-more-inquiries"
                event="load_more"
                loaded={MapSet.size(@loaded_inquiry_ids)}
                total={@inquiry_count}
                page_size={@page_size}
                more={@more_inquiries?}
              />
            </div>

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
      class={[
        "min-w-0 self-start rounded-xl bg-white p-5 shadow-sm ring-1 ring-line sm:p-7",
        "lg:sticky lg:top-4 lg:max-h-[calc(100dvh-2rem)] lg:overflow-y-auto"
      ]}
    >
      <div class="flex flex-col gap-4 sm:flex-row sm:items-start sm:justify-between">
        <div class="min-w-0">
          <h2
            id={"inquiry-detail-heading-#{@inquiry.id}"}
            tabindex="-1"
            phx-mounted={@focus && JS.focus()}
            class="scroll-mt-4 text-2xl font-extrabold tracking-tight focus:outline-none"
          >
            {inquiry_title(@inquiry)}
          </h2>
          <p id="inquiry-tenant" class="mt-1 text-sm text-muted">
            {Inquiry.tenant_label(@inquiry)}
          </p>
        </div>
        <.form
          for={@status_form}
          id="inquiry-status-form"
          phx-change="set_status"
          class="w-full sm:w-[220px] sm:shrink-0"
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
        <div data-role="row" class="flex justify-between gap-4 py-3 text-[15px]">
          <dt data-role="label" class="text-muted">Nieruchomość</dt>
          <dd data-role="value" class="min-w-0 text-right font-bold">
            <.link
              id="inquiry-property-link"
              navigate={property_path(@inquiry.property)}
              class="text-brand-strong underline-offset-4 hover:underline"
            >
              {@inquiry.property.name}
            </.link>
          </dd>
        </div>
        <div data-role="row" class="flex justify-between gap-4 py-3 text-[15px]">
          <dt data-role="label" class="shrink-0 text-muted">Potrzebna powierzchnia</dt>
          <dd data-role="value" class="min-w-0 text-right font-bold">
            {area_needed(@inquiry)}
          </dd>
        </div>
        <div data-role="row" class="flex justify-between gap-4 py-3 text-[15px]">
          <dt data-role="label" class="text-muted">Termin wprowadzenia</dt>
          <dd data-role="value" class="text-right font-bold">
            {MoveIn.label(@inquiry.move_in)}
          </dd>
        </div>
        <div
          :for={fact <- space_request_facts(@inquiry)}
          data-role="row"
          class="flex justify-between gap-4 py-3 text-[15px]"
        >
          <dt data-role="label" class="text-muted">{fact.label}</dt>
          <dd data-role="value" class="text-right font-bold">{fact.value}</dd>
        </div>
        <div data-role="row" class="flex justify-between gap-4 py-3 text-[15px]">
          <dt data-role="label" class="text-muted">Źródło</dt>
          <dd data-role="value" class="text-right font-bold">
            {Inquiry.source_detail_label(@inquiry.kind)}
          </dd>
        </div>
        <div :if={@contact} data-role="row" class="flex justify-between gap-4 py-3 text-[15px]">
          <dt data-role="label" class="text-muted">Kontakt</dt>
          <dd data-role="value" class="min-w-0 text-right font-bold">
            {@contact.name},
            <a
              id="inquiry-email"
              href={"mailto:#{@contact.email}"}
              class="break-all text-brand-strong underline-offset-4 hover:underline"
            >
              {@contact.email}
            </a>
            <a
              :if={@contact.phone}
              id="inquiry-phone"
              href={"tel:#{String.replace(@contact.phone, ~r/[^\d+]/, "")}"}
              class="block whitespace-nowrap text-brand-strong underline-offset-4 hover:underline"
            >
              {@contact.phone}
            </a>
          </dd>
        </div>
        <div data-role="row" class="flex justify-between gap-4 py-3 text-[15px]">
          <dt data-role="label" class="text-muted">Doradca w rozmowie</dt>
          <dd data-role="value" class="text-right font-bold">
            {if Inquiry.advisor_in_conversation?(@inquiry), do: "Tak", else: "Nie"}
          </dd>
        </div>
      </dl>

      <h3 class="mt-7 text-lg font-extrabold tracking-tight">Wiadomości</h3>
      <ol id="inquiry-messages" class="mt-3 flex flex-col gap-3">
        <li :if={@inquiry.messages == []} id="no-messages" class="text-[15px] text-muted">
          Brak wiadomości.
        </li>
        <li
          :for={message <- @inquiry.messages}
          id={"message-#{message.id}"}
          class={[
            "rounded-[10px] px-4 py-3.5",
            if(message.author == :owner, do: "bg-brand-soft", else: "bg-ground")
          ]}
        >
          <p
            data-role="meta"
            class={[
              "text-xs font-semibold",
              if(message.author == :owner, do: "text-brand-strong", else: "text-muted")
            ]}
          >
            {message_meta(message)}
          </p>
          <p
            data-role="body"
            class="mt-1 text-[15px] leading-relaxed break-words whitespace-pre-line"
            phx-no-format
          >{message.body}</p>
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
        <div class="mt-3 flex flex-col gap-2 sm:flex-row">
          <.submit_button id="send-reply" phx-disable-with="Wysyłanie…">
            Wyślij odpowiedź
          </.submit_button>
          <.action_button
            id="propose-visit"
            phx-click="propose_visit"
            phx-disable-with="Wysyłanie…"
            variant={:secondary}
          >
            <.icon name="hero-calendar-days" class="size-4" /> Zaproponuj wizytę
          </.action_button>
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
      data-status={@status}
      class={[
        "inline-flex h-[26px] shrink-0 items-center rounded-full px-2.5 text-xs font-bold",
        status_pill_classes(@status)
      ]}
    >
      {Inquiry.status_label(@status)}
    </span>
    """
  end

  defp show_inquiries(%{assigns: %{filters: filters}} = socket, filters, previously_selected) do
    socket =
      socket
      |> assign(
        :first_inquiry_id,
        socket.assigns |> fetch_rows(%{limit: 1, after: nil}) |> first_id()
      )
      |> assign_count()
      |> assign_selected()

    socket
    |> refresh_row(previously_selected, socket.assigns.selected)
    |> refresh_row(socket.assigns.selected, nil)
  end

  defp show_inquiries(socket, filters, _previously_selected) do
    socket = assign(socket, :filters, filters)
    page = fetch_page(socket.assigns, nil)

    socket
    |> assign(:filter_form, filter_form(filters))
    |> assign(:loaded_inquiry_ids, MapSet.new(page.rows, & &1.id))
    |> assign(:first_inquiry_id, first_id(page.rows))
    |> assign(:focus_inquiry_id, nil)
    |> assign(:last_loaded_inquiry, nil)
    |> assign_page_end(page)
    |> assign_count()
    |> assign_selected()
    |> stream(:inquiries, page.rows, reset: true)
  end

  defp fetch_page(assigns, last_row) do
    assigns
    |> fetch_rows(%{limit: @page_size + 1, after: last_row})
    |> Paging.split(@page_size)
  end

  defp fetch_rows(assigns, page) do
    Inquiries.list_owner_inquiries(assigns.current_scope, assigns.filters, page)
  end

  defp assign_page_end(socket, %{rows: rows, more?: more?}) do
    socket
    |> assign(:more_inquiries?, more?)
    |> update(:last_loaded_inquiry, &(List.last(rows) || &1))
  end

  defp assign_count(socket) do
    assign(
      socket,
      :inquiry_count,
      Inquiries.count_owner_inquiries(socket.assigns.current_scope, socket.assigns.filters)
    )
  end

  defp assign_selected(socket) do
    selected =
      selected_inquiry(
        socket.assigns.current_scope,
        socket.assigns.requested_id,
        socket.assigns.first_inquiry_id
      )

    socket
    |> assign(:selected, selected)
    |> assign(:focus_detail?, requested?(selected, socket.assigns.requested_id))
    |> assign(:status_form, status_form(selected))
  end

  defp refresh_row(socket, nil, _selected), do: socket
  defp refresh_row(socket, %Inquiry{id: id}, %Inquiry{id: id}), do: socket

  defp refresh_row(socket, %Inquiry{id: id} = inquiry, _selected) do
    cond do
      not MapSet.member?(socket.assigns.loaded_inquiry_ids, id) ->
        socket

      matches_filters?(inquiry, socket.assigns.filters) ->
        stream_insert(socket, :inquiries, inquiry)

      true ->
        socket
        |> update(:loaded_inquiry_ids, &MapSet.delete(&1, id))
        |> stream_delete(:inquiries, inquiry)
    end
  end

  defp matches_filters?(%Inquiry{} = inquiry, %{
         status: status,
         property_id: property_id,
         kind: kind
       }) do
    Enum.all?(
      [{status, inquiry.status}, {property_id, inquiry.property_id}, {kind, inquiry.kind}],
      fn {wanted, actual} -> is_nil(wanted) or wanted == actual end
    )
  end

  defp first_id([]), do: nil
  defp first_id([%Inquiry{id: id} | _rows]), do: id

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

  defp selected_inquiry(scope, requested_id, first_inquiry_id) when is_binary(requested_id) do
    Inquiries.get_owner_inquiry!(scope, requested_id)
  rescue
    Ecto.NoResultsError -> selected_inquiry(scope, nil, first_inquiry_id)
  end

  defp selected_inquiry(_scope, _requested_id, nil), do: nil

  defp selected_inquiry(scope, _requested_id, first_inquiry_id),
    do: Inquiries.get_owner_inquiry!(scope, first_inquiry_id)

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
    [
      Measures.square_metres(inquiry.area_needed_m2),
      title_place(inquiry),
      inquiry.move_in |> MoveIn.label() |> String.downcase()
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(", ")
  end

  defp title_place(%Inquiry{kind: :space_request, space_request: %SpaceRequest{} = request}),
    do: SpaceRequest.place_label(request.voivodeship)

  defp title_place(%Inquiry{kind: :visit_request, property: %Property{town: town}}), do: town
  defp title_place(%Inquiry{}), do: nil

  defp area_needed(%Inquiry{space_request: %SpaceRequest{} = request}) do
    Enum.join(
      [with_office_area(SpaceRequest.area_label(request), request) | requirement_labels(request)],
      ", "
    )
  end

  defp area_needed(%Inquiry{area_needed_m2: area_m2}), do: Measures.square_metres(area_m2)

  defp space_request_facts(%Inquiry{
         kind: :space_request,
         space_request: %SpaceRequest{} = request
       }),
       do: SpaceRequest.parameter_facts(request)

  defp space_request_facts(%Inquiry{}), do: []

  defp with_office_area(area, %SpaceRequest{office_area_m2: office_area_m2})
       when is_integer(office_area_m2) and office_area_m2 > 0,
       do: "#{area} + #{Measures.square_metres(office_area_m2)} biura"

  defp with_office_area(area, %SpaceRequest{}), do: area

  defp requirement_labels(%SpaceRequest{} = space_request) do
    space_request
    |> SpaceRequest.requirement_keys()
    |> Enum.map(&(&1 |> SpaceRequest.requirement_label() |> String.downcase()))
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

  defp status_pill_classes(:new), do: "border-[1.5px] border-brand bg-white text-brand-strong"
  defp status_pill_classes(:taken_up), do: "bg-brand-soft text-brand-strong"
  defp status_pill_classes(status) when status in [:qualified, :visit], do: "bg-ink text-white"
  defp status_pill_classes(:closed), do: "border border-dashed border-muted bg-white text-ink"
end
