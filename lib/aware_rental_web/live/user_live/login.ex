defmodule AwareRentalWeb.UserLive.Login do
  @moduledoc false
  use AwareRentalWeb, :live_view

  on_mount {AwareRentalWeb.SEO, :noindex}

  import AwareRentalWeb.AccountComponents
  import AwareRentalWeb.FormComponents

  alias AwareRental.Accounts.Scope
  alias AwareRentalWeb.UserAuth

  @impl true
  def mount(_params, _session, %{assigns: %{current_scope: %Scope{}}} = socket) do
    {:ok, redirect(socket, to: UserAuth.signed_in_path())}
  end

  def mount(_params, _session, socket) do
    email = Phoenix.Flash.get(socket.assigns.flash, :email)

    {:ok,
     socket
     |> assign(:page_title, "Logowanie właściciela")
     |> assign(:form, to_form(%{"email" => email}, as: :user))
     |> assign(:trigger_submit, false)}
  end

  @impl true
  def handle_event("submit", _params, socket) do
    {:noreply, assign(socket, :trigger_submit, true)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <.account_card id="login" title="Logowanie właściciela">
        <:subtitle>
          Panel jest dla właścicieli obiektów. Najemcy korzystają z wyszukiwarki bez konta.
        </:subtitle>

        <.form
          for={@form}
          id="login-form"
          action={~p"/logowanie"}
          phx-submit="submit"
          phx-trigger-action={@trigger_submit}
          class="flex flex-col gap-4"
        >
          <.text_field
            field={@form[:email]}
            type="email"
            label="E-mail służbowy"
            autocomplete="username"
          />
          <.text_field
            field={@form[:password]}
            type="password"
            label="Hasło"
            autocomplete="current-password"
          />
          <.submit_button id="login-submit" class="mt-2 w-full">Zaloguj</.submit_button>
        </.form>

        <div class="mt-4 flex flex-col items-start gap-1">
          <.account_link id="forgot-password-link" href={~p"/haslo/nowe"}>
            Nie pamiętam hasła
          </.account_link>
          <p id="owner-account-hint" class="flex flex-wrap items-center gap-x-1.5 text-sm text-muted">
            Nie masz konta?
            <.account_link id="register-link" href={~p"/dla-wlascicieli#rejestracja"}>
              Załóż konto właściciela
            </.account_link>
          </p>
        </div>
      </.account_card>
    </Layouts.app>
    """
  end
end
