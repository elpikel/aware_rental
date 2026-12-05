defmodule AwareRentalWeb.Panel.DataSourcesLive do
  @moduledoc false
  use AwareRentalWeb, :live_view

  import AwareRentalWeb.FormComponents
  import AwareRentalWeb.PropertyComponents, only: [format_date: 1]

  alias AwareRental.ApiKeys
  alias AwareRental.ApiKeys.Secret
  alias AwareRental.Imports
  alias AwareRental.Imports.Columns
  alias AwareRental.Imports.Import
  alias AwareRental.Measures

  @max_file_bytes 10 * 1024 * 1024
  @errors_shown 50
  @skip "skip"
  @unit_forms %{one: "moduł", few: "moduły", many: "modułów"}
  @row_forms %{one: "wiersz", few: "wiersze", many: "wierszy"}
  @error_row_forms %{one: "wiersz z błędem", few: "wiersze z błędami", many: "wierszy z błędami"}
  @more_error_forms %{one: "kolejny", few: "kolejne", many: "kolejnych"}

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Źródła danych")
     |> assign(:max_file_size, Measures.megabytes(@max_file_bytes))
     |> assign(:units_endpoint, AwareRentalWeb.Endpoint.url() <> ~p"/api/v1/units")
     |> assign(:row_errors, Imports.row_errors())
     |> assign(:new_api_token, nil)
     |> refresh_api_key()
     |> start_over()
     |> refresh_history()
     |> allow_upload(:file,
       accept: ~w(.csv .xlsx),
       max_entries: 1,
       max_file_size: @max_file_bytes
     )}
  end

  @impl true
  def handle_event("validate_upload", _params, socket), do: {:noreply, socket}

  def handle_event("cancel_upload", %{"ref" => ref}, socket) do
    if Enum.any?(socket.assigns.uploads.file.entries, &(&1.ref == ref)),
      do: {:noreply, cancel_upload(socket, :file, ref)},
      else: {:noreply, socket}
  end

  def handle_event("upload", _params, socket) do
    case uploaded_entries(socket, :file) do
      {[entry | _entries], _in_progress} ->
        read = consume_uploaded_entry(socket, entry, &{:ok, Imports.read_file(&1.path)})
        {:noreply, show_file(socket, entry.client_name, read)}

      {[], _in_progress} ->
        {:noreply, socket}
    end
  end

  def handle_event("change_mapping", params, %{assigns: %{sheet: %{} = sheet}} = socket) do
    mapping = mapping_from_params(params["mapping"], socket.assigns.mapping, sheet)
    {:noreply, show_preview(socket, mapping)}
  end

  def handle_event("change_mapping", _params, socket), do: {:noreply, socket}

  def handle_event("confirm_import", _params, %{assigns: %{sheet: %{} = sheet}} = socket) do
    source = %{kind: :file, filename: sheet.filename}

    case Imports.apply(socket.assigns.current_scope, sheet.rows, socket.assigns.mapping, source) do
      {:ok, result} ->
        {:noreply,
         socket
         |> start_over()
         |> assign(:result, result)
         |> refresh_history()}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Nie udało się zapisać importu. Spróbuj ponownie.")}
    end
  end

  def handle_event("confirm_import", _params, socket), do: {:noreply, socket}

  def handle_event("start_over", _params, socket), do: {:noreply, start_over(socket)}

  def handle_event("connect_api", _params, socket) do
    case ApiKeys.active_key(socket.assigns.current_scope) do
      nil -> {:noreply, create_api_key(socket)}
      key -> {:noreply, assign(socket, :api_key, key)}
    end
  end

  def handle_event("rotate_api_key", _params, socket), do: {:noreply, create_api_key(socket)}

  def handle_event("disconnect_api", _params, socket) do
    :ok = ApiKeys.revoke_key(socket.assigns.current_scope)
    {:noreply, socket |> assign(:new_api_token, nil) |> refresh_api_key()}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.panel flash={@flash} current_scope={@current_scope} current={:data_sources}>
      <div class="flex-1 bg-ground text-ink">
        <div class="mx-auto max-w-5xl px-4 py-6 sm:px-8 lg:py-10">
          <p id="owner-name" class="text-sm font-semibold text-muted">
            {@current_scope.owner.name}
          </p>
          <h1 class="mt-1 text-3xl font-extrabold leading-tight sm:text-4xl">Źródła danych</h1>
          <p id="data-sources-intro" class="mt-3 max-w-2xl leading-relaxed text-muted">
            Utrzymuj oferty aktualne bez ręcznego przepisywania: plikiem albo połączeniem z Twoim systemem.
          </p>

          <section
            id="file-import"
            aria-labelledby="file-import-heading"
            class="mt-8 rounded-xl bg-white p-5 shadow-sm ring-1 ring-line sm:p-6"
          >
            <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
              <div>
                <h2 id="file-import-heading" class="text-xl font-extrabold">
                  Import pliku CSV lub Excel
                </h2>
                <p class="mt-1 text-sm text-muted">
                  Jeden wiersz to jeden moduł. Zmiany zapisujemy dopiero po zatwierdzeniu podglądu.
                </p>
              </div>
              <.button_link
                id="download-template"
                href={~p"/panel/zrodla-danych/szablon.csv"}
                variant={:secondary}
                size={:small}
                class="shrink-0 self-start"
              >
                <.icon name="hero-arrow-down-tray" class="size-4" /> Pobierz szablon
              </.button_link>
            </div>

            <%= cond do %>
              <% @result -> %>
                <.import_done result={@result} />
              <% @sheet -> %>
                <.import_preview
                  sheet={@sheet}
                  preview={@preview}
                  mapping_form={@mapping_form}
                  columns={@columns}
                />
              <% true -> %>
                <.upload_form
                  uploads={@uploads}
                  file_error={@file_error}
                  max_file_size={@max_file_size}
                />
            <% end %>
          </section>

          <.api_connection
            api_key={@api_key}
            new_api_token={@new_api_token}
            units_endpoint={@units_endpoint}
            row_errors={@row_errors}
          />

          <section
            id="import-history"
            aria-labelledby="import-history-heading"
            class="mt-6 rounded-xl bg-white p-5 shadow-sm ring-1 ring-line sm:p-6"
          >
            <h2 id="import-history-heading" class="text-xl font-extrabold">Historia importów</h2>
            <div class="mt-4 overflow-x-auto">
              <table id="import-history-table" class="w-full min-w-[36rem] text-left text-sm">
                <thead class="border-b border-line text-xs font-semibold text-muted">
                  <tr>
                    <th scope="col" class="px-3 py-3">Data</th>
                    <th scope="col" class="px-3 py-3">Źródło</th>
                    <th scope="col" class="px-3 py-3 text-right">Dodane</th>
                    <th scope="col" class="px-3 py-3 text-right">Zmienione</th>
                    <th scope="col" class="px-3 py-3 text-right">Błędy</th>
                  </tr>
                </thead>
                <tbody id="imports" phx-update="stream" class="divide-y divide-line">
                  <tr id="no-imports" class="hidden only:table-row">
                    <td colspan="5" class="px-3 py-6 text-center text-muted">
                      Nie było jeszcze żadnego importu.
                    </td>
                  </tr>
                  <tr
                    :for={{dom_id, import} <- @streams.imports}
                    id={dom_id}
                    class="transition-colors duration-150 hover:bg-ground"
                  >
                    <td data-role="date" class="px-3 py-3 whitespace-nowrap">
                      {format_date(DateTime.to_date(import.inserted_at))}
                    </td>
                    <td data-role="source" class="max-w-xs truncate px-3 py-3">
                      {source_label(import)}
                    </td>
                    <td data-role="added" class="px-3 py-3 text-right">
                      {Measures.whole_number(import.added_count)}
                    </td>
                    <td data-role="changed" class="px-3 py-3 text-right">
                      {Measures.whole_number(import.changed_count)}
                    </td>
                    <td data-role="errors" class="px-3 py-3 text-right">
                      {Measures.whole_number(import.error_count)}
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
          </section>
        </div>
      </div>
    </Layouts.panel>
    """
  end

  attr :api_key, :any, required: true
  attr :new_api_token, :any, required: true, doc: "a Secret holding the new token, or nil"
  attr :units_endpoint, :string, required: true
  attr :row_errors, :list, required: true

  defp api_connection(assigns) do
    ~H"""
    <section
      id="api"
      aria-labelledby="api-heading"
      class="mt-6 scroll-mt-6 rounded-xl bg-white p-5 shadow-sm ring-1 ring-line sm:p-6"
    >
      <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
        <div>
          <h2 id="api-heading" class="text-xl font-extrabold">API lub CRM</h2>
          <p id="api-intro" class="mt-1 text-sm text-muted">
            Twój system wysyła zmiany dostępności, a AwareRental aktualizuje oferty sam.
          </p>
        </div>
        <span
          id="api-status"
          class={[
            "shrink-0 self-start rounded-full px-3 py-1 text-sm font-semibold",
            if(@api_key,
              do: "bg-brand-soft text-brand-strong",
              else: "border border-dashed border-border text-muted"
            )
          ]}
        >
          {if @api_key, do: "Połączono", else: "Niepołączone"}
        </span>
      </div>

      <div
        :if={@new_api_token}
        id="new-api-key"
        role="status"
        class="mt-5 flex flex-col gap-2 rounded-xl bg-brand-soft p-4"
      >
        <label for="new-api-key-value" class="text-sm font-bold">Twój nowy klucz dostępu</label>
        <input
          id="new-api-key-value"
          type="text"
          readonly
          value={@new_api_token.value}
          autocomplete="off"
          spellcheck="false"
          class="min-h-11 w-full rounded-lg border border-border bg-white px-3 font-mono text-sm"
        />
        <p id="new-api-key-warning" class="text-sm font-semibold">
          Skopiuj klucz teraz. Nie pokażemy go ponownie.
        </p>
      </div>

      <%= if @api_key do %>
        <dl id="api-key-details" class="mt-5 grid gap-2 text-sm sm:grid-cols-2">
          <div>
            <dt class="text-muted">Klucz dostępu</dt>
            <dd id="api-key-prefix" class="font-mono font-semibold">{@api_key.token_prefix}…</dd>
          </div>
          <div>
            <dt class="text-muted">Ostatnie użycie</dt>
            <dd id="api-key-last-used" class="font-semibold">{last_used(@api_key.last_used_at)}</dd>
          </div>
        </dl>
        <div class="mt-4 flex flex-col gap-2 sm:flex-row">
          <.action_button
            id="rotate-api-key"
            phx-click="rotate_api_key"
            data-confirm="Stary klucz przestanie działać. Kontynuować?"
            variant={:secondary}
            size={:small}
          >
            Wygeneruj nowy klucz
          </.action_button>
          <.action_button
            id="disconnect-api"
            phx-click="disconnect_api"
            data-confirm="Klucz przestanie działać, a Twój system nie będzie mógł wysyłać zmian. Rozłączyć?"
            variant={:secondary}
            size={:small}
          >
            Rozłącz
          </.action_button>
        </div>
      <% else %>
        <.action_button
          id="connect-api"
          phx-click="connect_api"
          phx-disable-with="Łączenie…"
          size={:small}
          class="mt-5"
        >
          Połącz
        </.action_button>
      <% end %>

      <div id="api-how-to" class="mt-6 border-t border-line pt-5">
        <h3 class="font-bold">Jak wysłać dane</h3>
        <p class="mt-1 text-sm text-muted">
          Wyślij moduły jako JSON metodą POST na adres:
        </p>
        <p id="api-endpoint" class="mt-2 break-all rounded-lg bg-ground px-3 py-2 font-mono text-sm">
          {@units_endpoint}
        </p>
        <pre
          id="api-curl-example"
          phx-no-curly-interpolation
          class="mt-3 overflow-x-auto rounded-lg bg-ink p-4 text-xs leading-relaxed text-white"
        >curl -X POST <%= @units_endpoint %> \
    -H "Authorization: Bearer ar_YOUR_KEY" \
    -H "Content-Type: application/json" \
    -d '{"units": [{"property": "Park Łódź", "unit": "A1", "area_m2": 2380, "status": "available"}]}'</pre>
        <a
          id="api-docs-link"
          href="#api-reference"
          class="mt-3 inline-flex min-h-11 items-center gap-1 text-sm font-bold text-brand-strong underline-offset-4 hover:underline"
        >
          <.icon name="hero-book-open" class="size-4" /> Pola i kody błędów
        </a>
      </div>

      <div id="api-reference" class="mt-4 scroll-mt-6">
        <h3 class="font-bold">Pola modułu</h3>
        <div class="mt-2 overflow-x-auto rounded-xl ring-1 ring-line">
          <table id="api-fields" class="w-full min-w-[36rem] text-left text-sm">
            <thead class="border-b border-line bg-ground text-xs font-semibold text-muted">
              <tr>
                <th scope="col" class="px-3 py-2">Pole</th>
                <th scope="col" class="px-3 py-2">Wymagane</th>
                <th scope="col" class="px-3 py-2">Opis</th>
              </tr>
            </thead>
            <tbody class="divide-y divide-line">
              <tr :for={field <- api_fields()} id={"api-field-#{field.name}"}>
                <th scope="row" data-role="name" class="px-3 py-2 font-mono font-semibold">
                  {field.name}
                </th>
                <td data-role="required" class="px-3 py-2">
                  {if field.required?, do: "tak", else: "nie"}
                </td>
                <td data-role="description" class="px-3 py-2 text-muted">{field.description}</td>
              </tr>
            </tbody>
          </table>
        </div>
        <p class="mt-2 text-sm text-muted">
          Do 5000 modułów i 2 MB w jednym wywołaniu. Moduł z oznaczeniem, które już istnieje w nieruchomości, zostaje zaktualizowany; bez oznaczenia zawsze dodaje nowy moduł.
        </p>

        <h3 class="mt-5 font-bold">Kody błędów</h3>
        <ul id="api-error-codes" class="mt-2 flex flex-col gap-1 text-sm">
          <li :for={error <- request_errors()} id={"api-error-#{error.code}"}>
            <code data-role="code" class="font-mono font-semibold">{error.code}</code>
            <span data-role="description" class="text-muted">{error.description}</span>
          </li>
          <li :for={error <- @row_errors} id={"api-error-#{error.code}"}>
            <code data-role="code" class="font-mono font-semibold">{error.code}</code>
            <span data-role="description" class="text-muted">{error.message}</span>
          </li>
        </ul>
      </div>
    </section>
    """
  end

  attr :uploads, :map, required: true
  attr :file_error, :string, required: true
  attr :max_file_size, :string, required: true

  defp upload_form(assigns) do
    ~H"""
    <.form
      for={%{}}
      id="import-form"
      phx-change="validate_upload"
      phx-submit="upload"
      class="mt-5"
    >
      <label
        id="file-drop-zone"
        for={@uploads.file.ref}
        phx-drop-target={@uploads.file.ref}
        class={[
          "flex cursor-pointer flex-col items-center gap-2 rounded-xl border-2 border-dashed border-border bg-ground px-4 py-8 text-center",
          "transition-colors duration-150 hover:border-brand hover:bg-brand-soft/40",
          "has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-brand"
        ]}
      >
        <.icon name="hero-document-arrow-up" class="size-8 text-muted" />
        <span class="font-semibold">Przeciągnij plik tutaj</span>
        <span class="text-sm text-muted">.csv, .xlsx, do {@max_file_size}</span>
        <span class="mt-2 inline-flex min-h-11 items-center rounded-lg bg-white px-4 text-sm font-bold ring-1 ring-border">
          Wybierz plik
        </span>
        <.live_file_input upload={@uploads.file} class="sr-only" />
      </label>

      <p
        :for={error <- upload_errors(@uploads.file)}
        data-role="upload-error"
        class="mt-2 text-[13px] font-medium text-danger"
      >
        {upload_error_message(error)}
      </p>

      <ul id="pending-file" class="mt-4 flex flex-col gap-3">
        <li
          :for={entry <- @uploads.file.entries}
          id={"pending-file-#{entry.ref}"}
          class="flex items-center gap-3 rounded-xl bg-ground p-3 ring-1 ring-line"
        >
          <.icon name="hero-document-text" class="size-6 shrink-0 text-muted" />
          <div class="min-w-0 flex-1">
            <p data-role="name" class="truncate text-sm font-semibold">{entry.client_name}</p>
            <progress
              value={entry.progress}
              max="100"
              class="mt-1 h-1.5 w-full accent-[var(--color-brand-strong)]"
            >
              {entry.progress}%
            </progress>
            <p
              :for={error <- upload_errors(@uploads.file, entry)}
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
              "transition-colors duration-150 hover:bg-white hover:text-ink",
              "focus-visible:outline-2 focus-visible:outline-brand"
            ]}
          >
            <.icon name="hero-x-mark" class="size-5" />
          </button>
        </li>
      </ul>

      <p
        :if={@file_error}
        id="file-error"
        role="alert"
        class="mt-4 rounded-xl bg-danger-soft p-4 text-sm font-medium text-danger"
      >
        {@file_error}
      </p>

      <.submit_button id="upload-file" size={:small} class="mt-4" phx-disable-with="Wczytywanie…">
        Wgraj plik
      </.submit_button>
    </.form>
    """
  end

  attr :sheet, :map, required: true
  attr :preview, :map, required: true
  attr :mapping_form, Phoenix.HTML.Form, required: true
  attr :columns, :list, required: true

  defp import_preview(assigns) do
    assigns =
      assign(assigns, %{
        shown_errors: Enum.take(assigns.preview.errors, @errors_shown),
        hidden_error_count: max(length(assigns.preview.errors) - @errors_shown, 0),
        importable?: assigns.preview.summary.add + assigns.preview.summary.change > 0
      })

    ~H"""
    <div id="import-preview" class="mt-5">
      <p id="import-file" class="flex flex-wrap items-baseline gap-x-3 gap-y-1">
        <span data-role="name" class="font-bold break-all">{@sheet.filename}</span>
        <span data-role="rows" class="text-sm text-muted">
          {Measures.counted(length(@sheet.rows), row_forms())}
        </span>
      </p>

      <ul id="import-counts" class="mt-3 flex flex-wrap gap-2">
        <li
          id="count-add"
          class="rounded-full bg-brand-soft px-3 py-1 text-sm font-semibold text-brand-strong"
        >
          Do dodania: {@preview.summary.add}
        </li>
        <li
          id="count-change"
          class="rounded-full bg-ground px-3 py-1 text-sm font-semibold ring-1 ring-line"
        >
          Do zmiany: {@preview.summary.change}
        </li>
        <li
          id="count-errors"
          class={[
            "rounded-full px-3 py-1 text-sm font-semibold",
            if(@preview.summary.errors > 0,
              do: "bg-danger-soft text-danger",
              else: "bg-ground text-muted ring-1 ring-line"
            )
          ]}
        >
          Błędy: {@preview.summary.errors}
        </li>
      </ul>

      <.form for={@mapping_form} id="mapping-form" phx-change="change_mapping" class="mt-5">
        <div class="overflow-x-auto rounded-xl ring-1 ring-line">
          <table id="column-mapping" class="w-full min-w-[36rem] text-left text-sm">
            <thead class="border-b border-line bg-ground text-xs font-semibold text-muted">
              <tr>
                <th scope="col" class="px-3 py-3">Kolumna w pliku</th>
                <th scope="col" class="px-3 py-3">Pole</th>
                <th scope="col" class="px-3 py-3">Przykład</th>
              </tr>
            </thead>
            <tbody class="divide-y divide-line">
              <tr :for={column <- @columns} id={"column-#{column.index}"}>
                <th scope="row" data-role="header" class="px-3 py-2 font-semibold">
                  {column.header}
                </th>
                <td class="w-56 px-3 py-2">
                  <.select_field
                    field={@mapping_form[Integer.to_string(column.index)]}
                    label={"Pole dla kolumny #{column.header}"}
                    label_hidden
                    options={mapping_options()}
                  />
                </td>
                <td data-role="example" class="max-w-xs truncate px-3 py-2 text-muted">
                  {column.example}
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </.form>

      <p
        :if={@preview.unlabelled_additions?}
        id="unlabelled-note"
        class="mt-4 text-sm text-muted"
      >
        Wiersze bez oznaczenia modułu zawsze dodają nowy moduł.
      </p>

      <ul
        :if={@preview.errors != []}
        id="import-errors"
        class="mt-4 flex flex-col gap-1 rounded-xl bg-danger-soft p-4 text-sm text-danger"
      >
        <li :for={error <- @shown_errors} data-role="import-error">{error_line(error)}</li>
        <li :if={@hidden_error_count > 0} id="more-import-errors" class="font-semibold">
          i {Measures.counted(@hidden_error_count, more_error_forms())}
        </li>
      </ul>

      <div class="mt-5 flex flex-col-reverse gap-2 sm:flex-row sm:justify-end">
        <.action_button
          id="cancel-import"
          phx-click="start_over"
          variant={:secondary}
          size={:small}
        >
          Anuluj
        </.action_button>
        <.action_button
          id="confirm-import"
          phx-click="confirm_import"
          phx-disable-with="Zapisywanie…"
          disabled={!@importable?}
          size={:small}
        >
          Zatwierdź import
        </.action_button>
      </div>
    </div>
    """
  end

  attr :result, :map, required: true

  defp import_done(assigns) do
    ~H"""
    <div
      id="import-done"
      role="status"
      class="mt-5 flex flex-col items-start gap-3 rounded-xl bg-brand-soft p-5"
    >
      <p class="flex items-center gap-2 font-bold">
        <.icon name="hero-check-circle" class="size-5 text-brand-strong" /> Import zapisany
      </p>
      <p id="import-done-counts" class="text-sm">{done_message(@result)}</p>
      <div class="flex flex-col gap-2 sm:flex-row">
        <.button_link id="import-done-panel-link" navigate={~p"/panel"} variant={:dark} size={:small}>
          Zobacz w panelu
        </.button_link>
        <.action_button id="import-another" phx-click="start_over" variant={:secondary} size={:small}>
          Wgraj kolejny plik
        </.action_button>
      </div>
    </div>
    """
  end

  defp start_over(socket) do
    socket
    |> assign(:sheet, nil)
    |> assign(:mapping, %{})
    |> assign(:mapping_form, nil)
    |> assign(:columns, [])
    |> assign(:preview, nil)
    |> assign(:result, nil)
    |> assign(:file_error, nil)
  end

  defp create_api_key(socket) do
    case ApiKeys.create_key(socket.assigns.current_scope) do
      {:ok, %{key: key, token: token}} ->
        socket
        |> assign(:api_key, key)
        |> assign(:new_api_token, %Secret{value: token})

      {:error, _reason} ->
        socket
        |> refresh_api_key()
        |> put_flash(:error, "Nie udało się utworzyć klucza. Spróbuj ponownie.")
    end
  end

  defp refresh_api_key(socket),
    do: assign(socket, :api_key, ApiKeys.active_key(socket.assigns.current_scope))

  defp last_used(nil), do: "Jeszcze nieużywany"
  defp last_used(%DateTime{} = used_at), do: Calendar.strftime(used_at, "%d.%m.%Y, %H:%M")

  defp api_fields do
    [
      %{
        name: "property",
        required?: true,
        description: "Nazwa Twojej nieruchomości, tak jak w panelu."
      },
      %{
        name: "unit",
        required?: false,
        description: "Oznaczenie modułu, np. A1. Bez niego moduł zawsze jest dodawany."
      },
      %{name: "area_m2", required?: true, description: "Powierzchnia w m², liczba całkowita."},
      %{
        name: "status",
        required?: true,
        description: "available, negotiating, leased albo in_preparation."
      },
      %{name: "tenant", required?: false, description: "Nazwa najemcy; null czyści."},
      %{
        name: "lease_end",
        required?: false,
        description:
          "Koniec umowy jako tekst: YYYY-MM, MM.YYYY, YYYY-MM-DD albo DD.MM.YYYY (liczy się miesiąc); null czyści."
      },
      %{
        name: "base_rent",
        required?: false,
        description: "Czynsz bazowy nieruchomości w €/m²/mies."
      }
    ]
  end

  defp request_errors do
    [
      %{
        code: "unauthorized",
        description: "brak klucza albo klucz nieprawidłowy lub wyłączony (401)."
      },
      %{
        code: "invalid_request",
        description: "brak listy units, pusta lista albo ponad 5000 modułów (422)."
      },
      %{
        code: "unsupported_media_type",
        description: "treść nie jest wysłana jako application/json (415)."
      },
      %{
        code: "not_acceptable",
        description: "nagłówek Accept nie dopuszcza odpowiedzi JSON (406)."
      },
      %{code: "request_entity_too_large", description: "treść większa niż 2 MB (413)."},
      %{code: "bad_request", description: "treść nie jest poprawnym JSON-em (400)."},
      %{code: "not_found", description: "nie ma takiego adresu (404)."},
      %{
        code: "internal_server_error",
        description: "błąd po naszej stronie; nic nie zapisano, spróbuj ponownie (500)."
      }
    ]
  end

  defp refresh_history(socket) do
    stream(socket, :imports, Imports.list_imports(socket.assigns.current_scope), reset: true)
  end

  defp show_file(socket, filename, {:ok, [header | rows]}) do
    sheet = %{filename: filename, header: header, rows: rows}

    socket
    |> assign(:sheet, sheet)
    |> assign(:columns, file_columns(sheet))
    |> show_preview(Columns.guess_mapping(header))
  end

  defp show_file(socket, _filename, {:error, message}), do: assign(socket, :file_error, message)

  defp show_preview(socket, mapping) do
    socket
    |> assign(:mapping, mapping)
    |> assign(:mapping_form, mapping_form(mapping, socket.assigns.columns))
    |> assign(
      :preview,
      Imports.preview(socket.assigns.current_scope, socket.assigns.sheet.rows, mapping)
    )
  end

  defp file_columns(%{header: header, rows: rows}) do
    column_count = [header | rows] |> Enum.map(&length/1) |> Enum.max()
    example_row = Enum.find(rows, [], &Enum.any?(&1, fn cell -> String.trim(cell) != "" end))

    Enum.map(0..(column_count - 1)//1, fn index ->
      %{
        index: index,
        header: column_header(Enum.at(header, index), index),
        example: Enum.at(example_row, index)
      }
    end)
  end

  defp column_header(header, index) when is_binary(header) do
    case String.trim(header) do
      "" -> "Kolumna #{index + 1}"
      text -> text
    end
  end

  defp column_header(_header, index), do: "Kolumna #{index + 1}"

  defp mapping_from_params(%{} = params, mapping, sheet) do
    Map.new(file_columns(sheet), fn %{index: index} ->
      case Map.fetch(params, Integer.to_string(index)) do
        {:ok, value} -> {index, Columns.field_from_param(value)}
        :error -> {index, Map.get(mapping, index)}
      end
    end)
  end

  defp mapping_from_params(_params, mapping, _sheet), do: mapping

  defp mapping_form(mapping, columns) do
    columns
    |> Map.new(fn %{index: index} ->
      {Integer.to_string(index), mapping |> Map.get(index) |> mapping_value()}
    end)
    |> to_form(as: :mapping)
  end

  defp mapping_value(nil), do: @skip
  defp mapping_value(field), do: Atom.to_string(field)

  defp mapping_options do
    [
      %{value: @skip, label: "Pomiń"}
      | Enum.map(Columns.fields(), &%{value: &1, label: Columns.label(&1)})
    ]
  end

  defp error_line(%{row: nil, message: message}), do: message

  defp error_line(%{row: row, message: message}),
    do: "Wiersz #{row}: #{message} Ten wiersz zostanie pominięty."

  defp done_message(%{added: added, changed: changed, errors: errors}) do
    changes =
      "Dodano #{Measures.counted(added, @unit_forms)}, zmieniono #{Measures.whole_number(changed)}"

    case length(errors) do
      0 -> changes <> "."
      error_count -> "#{changes}, pominięto #{Measures.counted(error_count, @error_row_forms)}."
    end
  end

  defp row_forms, do: @row_forms

  defp more_error_forms, do: @more_error_forms

  defp source_label(%Import{source: :api}), do: "API"
  defp source_label(%Import{source: :file, filename: nil}), do: "Plik"
  defp source_label(%Import{source: :file, filename: filename}), do: "Plik: #{filename}"

  defp upload_error_message(:too_large),
    do: "Plik jest za duży (do #{Measures.megabytes(@max_file_bytes)})."

  defp upload_error_message(:not_accepted), do: "Wgraj plik .csv albo .xlsx."
  defp upload_error_message(:too_many_files), do: "Wgraj jeden plik naraz."
  defp upload_error_message(_error), do: "Nie udało się wgrać pliku."
end
