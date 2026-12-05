defmodule AwareRental.Accounts.UserNotifier do
  @moduledoc false

  import Swoosh.Email

  alias AwareRental.Accounts.User
  alias AwareRental.EmailLayout
  alias AwareRental.Mailer
  alias AwareRental.Measures

  def deliver_set_password_instructions(%User{} = user, %{
        url: url,
        validity_hours: validity_hours
      }) do
    email =
      new()
      |> to(user.email)
      |> from({"AwareRental", Application.fetch_env!(:aware_rental, :mail_from)})
      |> subject("Ustaw hasło do AwareRental")
      |> text_body("""
      Dzień dobry #{user.name},

      żeby ustawić hasło do panelu właściciela AwareRental, otwórz ten link:

      #{url}

      #{validity_note(validity_hours)}

      Zespół AwareRental
      """)
      |> html_body(
        EmailLayout.render(%{
          heading: "Ustaw hasło",
          preheader: "Ustaw hasło do panelu właściciela AwareRental.",
          paragraphs: [
            "Dzień dobry #{user.name},",
            "żeby ustawić hasło do panelu właściciela AwareRental, użyj przycisku poniżej."
          ],
          action: %{label: "Ustaw hasło", url: url},
          closing_paragraphs: [validity_note(validity_hours)],
          footer_note:
            "Dostajesz tę wiadomość, bo ten adres e-mail ma konto w panelu właściciela AwareRental."
        })
      )

    with {:ok, _metadata} <- Mailer.deliver(email) do
      {:ok, email}
    end
  end

  defp validity_note(validity_hours),
    do:
      "Link jest ważny przez #{Measures.hours(validity_hours)} i działa tylko raz. Jeśli to nie Ty prosisz o ustawienie hasła, zignoruj tę wiadomość."
end
