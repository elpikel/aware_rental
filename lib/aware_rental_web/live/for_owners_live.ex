defmodule AwareRentalWeb.ForOwnersLive do
  @moduledoc false
  use AwareRentalWeb, :live_view

  import AwareRentalWeb.FormComponents

  alias AwareRental.Accounts
  alias AwareRental.Accounts.OwnerRegistration
  alias AwareRentalWeb.SEO

  @benefits [
    %{
      id: "benefit-inquiries",
      icon: "hero-inbox-arrow-down",
      title: "Zapytania bez pośrednika",
      text:
        "Formularz ze strony nieruchomości trafia do Twojego działu najmu. Widzisz firmę, potrzebną powierzchnię i termin."
    },
    %{
      id: "benefit-occupancy",
      icon: "hero-squares-2x2",
      title: "Zajętość parków w jednym widoku",
      text:
        "Każdy park to pasek, każdy moduł to blok: wynajęte, w negocjacjach, wolne, w przygotowaniu. Z datami końca umów."
    },
    %{
      id: "benefit-demand",
      icon: "hero-map",
      title: "Popyt najemców w regionie",
      text:
        "Widzisz, jakiej powierzchni, gdzie i na kiedy szukają najemcy, oraz zapotrzebowania pasujące do Twoich wolnych modułów."
    }
  ]

  @steps [
    %{
      id: "step-add",
      title: "Dodaj oferty",
      text: "Ręcznie, plikiem CSV lub Excel albo przez API z Twojego systemu."
    },
    %{
      id: "step-confirm",
      title: "Potwierdzaj dostępność",
      text: "Jedno kliknięcie na park. Najemca widzi datę ostatniego potwierdzenia."
    },
    %{
      id: "step-answer",
      title: "Odpowiadaj na zapytania",
      text: "Wszystkie zapytania i prośby o wizytę w jednej liście, ze statusem."
    }
  ]

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> SEO.put(
       SEO.page(%{
         title: "Dla właścicieli magazynów",
         description:
           "Pokaż swoje magazyny i hale na mapie AwareRental. Zapytania od najemców trafiają prosto do Twojego działu najmu, bez pośrednika.",
         canonical_path: ~p"/dla-wlascicieli"
       })
     )
     |> assign(:benefits, @benefits)
     |> assign(:steps, @steps)
     |> show_empty_form()}
  end

  @impl true
  def handle_event("validate", params, socket) do
    changeset =
      params
      |> registration_params()
      |> Accounts.change_owner_registration()
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :form, to_form(changeset))}
  end

  def handle_event("submit", params, socket) do
    params
    |> intent()
    |> submit(registration_params(params))
    |> case do
      {:ok, outcome} -> {:noreply, assign(socket, :outcome, outcome)}
      {:error, changeset} -> {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  def handle_event("back_to_form", _params, socket) do
    {:noreply, show_empty_form(socket)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} current={:for_owners}>
      <div class="flex-1 bg-ground text-ink lg:min-h-0 lg:overflow-y-auto">
        <section id="for-owners-hero" class="relative overflow-hidden bg-ink text-white">
          <svg
            viewBox="0 0 32 32"
            aria-hidden="true"
            class="pointer-events-none absolute top-1/2 -right-16 hidden size-96 -translate-y-1/2 opacity-10 md:block lg:right-8"
          >
            <rect x="2" y="2" width="13" height="13" rx="3" fill="white" />
            <rect x="17" y="2" width="13" height="13" rx="3" fill="white" />
            <rect x="2" y="17" width="13" height="13" rx="3" fill="white" />
            <rect x="17" y="17" width="13" height="13" rx="3" class="fill-brand" />
          </svg>
          <div class="relative mx-auto max-w-6xl px-4 py-12 sm:px-8 sm:py-16 lg:py-20">
            <h1 class="max-w-2xl text-3xl font-extrabold leading-tight sm:text-5xl">
              Zapytania o najem prosto do Twojego działu najmu
            </h1>
            <p id="for-owners-intro" class="mt-4 max-w-xl text-lg leading-relaxed text-nav-muted">
              Wystaw wolne moduły i obiekty w budowie. Najemcy znajdują je na mapie i piszą do Ciebie, bez pośrednika po drodze.
            </p>
            <div class="mt-8 flex flex-col gap-3 sm:flex-row sm:items-center">
              <.button_link id="hero-register" href="#rejestracja">
                Załóż konto właściciela
              </.button_link>
              <.button_link id="hero-login" navigate={~p"/logowanie"} variant={:inverse}>
                Zaloguj się
              </.button_link>
            </div>
          </div>
        </section>

        <div class="mx-auto flex max-w-6xl flex-col gap-14 px-4 py-12 sm:px-8 lg:py-16">
          <section id="benefits" aria-labelledby="benefits-title">
            <h2 id="benefits-title" class="text-2xl font-extrabold sm:text-3xl">Co dostajesz</h2>
            <ul class="mt-6 grid gap-4 md:grid-cols-3">
              <li
                :for={benefit <- @benefits}
                id={benefit.id}
                class={[
                  "flex flex-col gap-3 rounded-xl bg-white p-6 shadow-sm ring-1 ring-line",
                  "transition duration-150 hover:-translate-y-0.5 hover:shadow-md"
                ]}
              >
                <span class="inline-flex size-10 items-center justify-center rounded-lg bg-brand-soft text-brand-strong">
                  <.icon name={benefit.icon} class="size-5" />
                </span>
                <h3 class="text-lg font-bold leading-snug">{benefit.title}</h3>
                <p class="leading-relaxed text-muted">{benefit.text}</p>
              </li>
            </ul>
          </section>

          <section id="how-it-works" aria-labelledby="how-it-works-title">
            <h2 id="how-it-works-title" class="text-2xl font-extrabold sm:text-3xl">Jak to działa</h2>
            <ol class="mt-6 grid gap-6 md:grid-cols-3">
              <li :for={{step, number} <- Enum.with_index(@steps, 1)} id={step.id} class="flex gap-4">
                <span
                  aria-hidden="true"
                  class="inline-flex size-10 shrink-0 items-center justify-center rounded-full bg-ink text-lg font-extrabold text-white"
                >
                  {number}
                </span>
                <div>
                  <h3 class="text-lg font-bold leading-snug">{step.title}</h3>
                  <p class="mt-1 leading-relaxed text-muted">{step.text}</p>
                </div>
              </li>
            </ol>
          </section>

          <section
            id="pricing"
            aria-labelledby="pricing-title"
            class="rounded-xl bg-white p-6 shadow-sm ring-1 ring-line sm:p-8"
          >
            <h2 id="pricing-title" class="text-2xl font-extrabold sm:text-3xl">Ile to kosztuje</h2>
            <p id="pricing-fee" class="mt-4 text-lg font-semibold">Rozliczenie: [MODEL OPŁAT].</p>
            <p id="pricing-tenant" class="mt-2 leading-relaxed text-muted">
              Najemca nie płaci nic. Wystawienie oferty i panel są w cenie.
            </p>
          </section>

          <section
            id="rejestracja"
            aria-labelledby="rejestracja-title"
            class="scroll-mt-6 rounded-xl bg-white p-6 shadow-sm ring-1 ring-line sm:p-8"
          >
            <h2 id="rejestracja-title" class="text-2xl font-extrabold sm:text-3xl">
              Załóż konto właściciela
            </h2>
            <p id="rejestracja-intro" class="mt-3 max-w-2xl leading-relaxed text-muted">
              Konta weryfikujemy ręcznie, żeby oferty wystawiali tylko faktyczni właściciele obiektów.
            </p>

            <%= case @outcome do %>
              <% nil -> %>
                <.form
                  for={@form}
                  id="owner-registration-form"
                  phx-change="validate"
                  phx-submit="submit"
                  class="mt-6 flex flex-col gap-6"
                >
                  <div class="grid gap-4 sm:grid-cols-2">
                    <.text_field
                      field={@form[:company]}
                      label="Firma"
                      autocomplete="organization"
                      maxlength={OwnerRegistration.max_length(:company)}
                    />
                    <.text_field
                      field={@form[:name]}
                      label="Imię i nazwisko"
                      autocomplete="name"
                      maxlength={OwnerRegistration.max_length(:name)}
                    />
                    <.text_field
                      field={@form[:email]}
                      type="email"
                      label="E-mail służbowy"
                      autocomplete="email"
                      maxlength={OwnerRegistration.max_length(:email)}
                    />
                    <.text_field
                      field={@form[:phone]}
                      type="tel"
                      label="Telefon"
                      autocomplete="tel"
                      inputmode="tel"
                      maxlength={OwnerRegistration.max_length(:phone)}
                    />
                  </div>
                  <div class="flex flex-col gap-3 sm:flex-row">
                    <.submit_button
                      id="register-submit"
                      name="intent"
                      value="register"
                      phx-disable-with="Wysyłanie…"
                    >
                      Załóż konto
                    </.submit_button>
                    <.submit_button
                      id="call-submit"
                      name="intent"
                      value="call"
                      variant={:secondary}
                      phx-disable-with="Wysyłanie…"
                    >
                      <.icon name="hero-phone" class="size-5" /> Umów rozmowę
                    </.submit_button>
                  </div>
                </.form>
              <% outcome -> %>
                <div
                  id={done_id(outcome)}
                  role="status"
                  class="mt-6 flex flex-col items-start gap-3 rounded-xl bg-brand-soft p-6 ring-1 ring-brand/40"
                >
                  <span class="inline-flex size-10 items-center justify-center rounded-full bg-brand text-ink">
                    <.icon name="hero-check" class="size-5" />
                  </span>
                  <h3 class="text-lg font-bold">{done_title(outcome)}</h3>
                  <p data-role="done-message" class="max-w-prose">{done_message(outcome)}</p>
                  <.action_button
                    id="back-to-form"
                    phx-click="back_to_form"
                    variant={:secondary}
                    size={:small}
                    class="mt-2"
                  >
                    Wróć do formularza
                  </.action_button>
                </div>
            <% end %>
          </section>
        </div>
      </div>
    </Layouts.app>
    """
  end

  defp show_empty_form(socket) do
    socket
    |> assign(:outcome, nil)
    |> assign(:form, %{} |> Accounts.change_owner_registration() |> to_form())
  end

  defp submit(:call, registration_params) do
    with {:ok, _call_request} <- Accounts.create_call_request(registration_params) do
      {:ok, :call_requested}
    end
  end

  defp submit(:register, registration_params) do
    with {:ok, :accepted} <- Accounts.register_owner_user(registration_params) do
      {:ok, :registered}
    end
  end

  defp intent(%{"intent" => "call"}), do: :call
  defp intent(_params), do: :register

  defp registration_params(%{"owner_registration" => %{} = registration_params}),
    do: registration_params

  defp registration_params(_params), do: %{}

  defp done_id(:registered), do: "registration-done"
  defp done_id(:call_requested), do: "call-done"

  defp done_title(:registered), do: "Zgłoszenie przyjęte"
  defp done_title(:call_requested), do: "Prośba o rozmowę wysłana"

  defp done_message(:registered), do: "Zweryfikujemy firmę i wyślemy link do ustawienia hasła."
  defp done_message(:call_requested), do: "Oddzwonimy na podany numer."
end
