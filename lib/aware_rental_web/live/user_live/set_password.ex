defmodule AwareRentalWeb.UserLive.SetPassword do
  @moduledoc false
  use AwareRentalWeb, :live_view

  on_mount {AwareRentalWeb.SEO, :noindex}

  import AwareRentalWeb.AccountComponents
  import AwareRentalWeb.FormComponents

  alias AwareRental.Accounts
  alias AwareRental.Accounts.User
  alias AwareRentalWeb.UserAuth

  @impl true
  def mount(%{"token" => token}, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Ustaw hasło")
      |> assign(:token, token)

    case Accounts.get_user_by_set_password_token(token) do
      %User{} = user -> {:ok, assign_form(socket, Accounts.change_user_password(user))}
      nil -> {:ok, assign(socket, :form, nil)}
    end
  end

  @impl true
  def handle_event("validate", params, %{assigns: %{form: %{}}} = socket) do
    changeset =
      socket.assigns.form.data
      |> Accounts.change_user_password(password_params(params))
      |> Map.put(:action, :validate)

    {:noreply, assign_form(socket, changeset)}
  end

  def handle_event("save", params, %{assigns: %{form: %{}}} = socket) do
    with %User{} = user <- Accounts.get_user_by_set_password_token(socket.assigns.token),
         {:ok, %{deleted_session_tokens: session_tokens}} <-
           Accounts.set_user_password(user, password_params(params)) do
      UserAuth.disconnect_sessions(session_tokens)

      {:noreply,
       socket
       |> put_flash(:info, "Hasło ustawione. Zaloguj się.")
       |> push_navigate(to: ~p"/logowanie")}
    else
      nil -> {:noreply, assign(socket, :form, nil)}
      {:error, changeset} -> {:noreply, assign_form(socket, changeset)}
    end
  end

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <%= if @form do %>
        <.account_card id="set-password" title="Ustaw hasło">
          <:subtitle>Hasło musi mieć co najmniej 12 znaków.</:subtitle>

          <.form
            for={@form}
            id="set-password-form"
            phx-change="validate"
            phx-submit="save"
            class="flex flex-col gap-4"
          >
            <.text_field
              field={@form[:password]}
              type="password"
              label="Nowe hasło"
              autocomplete="new-password"
            />
            <.text_field
              field={@form[:password_confirmation]}
              type="password"
              label="Powtórz hasło"
              autocomplete="new-password"
            />
            <.submit_button
              id="set-password-submit"
              class="mt-2 w-full"
              phx-disable-with="Zapisywanie…"
            >
              Ustaw hasło
            </.submit_button>
          </.form>
        </.account_card>
      <% else %>
        <.account_card id="invalid-link" title="Ten link jest nieprawidłowy lub wygasł.">
          <:subtitle>Wyślij sobie nowy link do ustawienia hasła.</:subtitle>
          <.account_link id="request-new-link" href={~p"/haslo/nowe"}>
            Wyślij nowy link
          </.account_link>
        </.account_card>
      <% end %>
    </Layouts.app>
    """
  end

  defp assign_form(socket, changeset), do: assign(socket, :form, to_form(changeset, as: :user))

  defp password_params(%{"user" => %{} = user_params}),
    do: Map.take(user_params, ["password", "password_confirmation"])

  defp password_params(_params), do: %{}
end
