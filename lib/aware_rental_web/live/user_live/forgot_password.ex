defmodule AwareRentalWeb.UserLive.ForgotPassword do
  @moduledoc false
  use AwareRentalWeb, :live_view

  on_mount {AwareRentalWeb.SEO, :noindex}

  import AwareRentalWeb.AccountComponents
  import AwareRentalWeb.FormComponents

  alias AwareRental.Accounts
  alias AwareRental.Measures

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Ustaw nowe hasło")
     |> assign(:form, to_form(%{"email" => ""}, as: :user))
     |> assign(:sent, false)
     |> assign(:link_validity, Accounts.password_link_validity_hours() |> Measures.hours())}
  end

  @impl true
  def handle_event("send", params, socket) do
    params
    |> submitted_email()
    |> Accounts.request_password_reset(&url(~p"/haslo/#{&1}"))

    {:noreply, assign(socket, :sent, true)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <%= if @sent do %>
        <.account_card id="reset-sent" title="Sprawdź skrzynkę">
          <:subtitle>
            Jeśli konto z tym adresem istnieje, wysłaliśmy na nie link do ustawienia hasła. Link jest ważny przez {@link_validity}
          </:subtitle>
          <.account_link id="back-to-login" href={~p"/logowanie"}>
            Wróć do logowania
          </.account_link>
        </.account_card>
      <% else %>
        <.account_card id="forgot-password" title="Ustaw nowe hasło">
          <:subtitle>
            Podaj e-mail konta. Wyślemy link do ustawienia nowego hasła.
          </:subtitle>

          <.form for={@form} id="forgot-password-form" phx-submit="send" class="flex flex-col gap-4">
            <.text_field
              field={@form[:email]}
              type="email"
              label="E-mail służbowy"
              autocomplete="username"
            />
            <.submit_button id="send-reset-link" class="mt-2 w-full" phx-disable-with="Wysyłanie…">
              Wyślij link
            </.submit_button>
          </.form>

          <div class="mt-4">
            <.account_link id="back-to-login" href={~p"/logowanie"}>
              Wróć do logowania
            </.account_link>
          </div>
        </.account_card>
      <% end %>
    </Layouts.app>
    """
  end

  defp submitted_email(%{"user" => %{"email" => email}}) when is_binary(email),
    do: String.trim(email)

  defp submitted_email(_params), do: nil
end
