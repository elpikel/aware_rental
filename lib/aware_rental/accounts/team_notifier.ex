defmodule AwareRental.Accounts.TeamNotifier do
  @moduledoc false

  import Swoosh.Email

  alias AwareRental.Accounts.CallRequest
  alias AwareRental.Accounts.User
  alias AwareRental.EmailLayout
  alias AwareRental.Mailer
  alias AwareRental.Owners.Owner

  @registration_intro "Nowe zgłoszenie konta właściciela na AwareRental."
  @call_request_intro "Właściciel prosi o rozmowę. Oddzwońcie na podany numer."
  @team_footer_note "Dostajesz tę wiadomość, bo ten adres jest skrzynką zespołu AwareRental."

  def deliver_owner_registration(%User{owner: %Owner{} = owner} = user) do
    registration = %{company: owner.name, name: user.name, email: user.email, phone: user.phone}
    command = approval_command(registration.email)

    team_email()
    |> subject("Nowe zgłoszenie właściciela")
    |> text_body("""
    #{@registration_intro}

    #{contact_lines(registration)}

    #{command.label}
    #{command.text}
    """)
    |> html_body(
      EmailLayout.render(%{
        heading: "Nowe zgłoszenie właściciela",
        preheader: @registration_intro,
        paragraphs: [@registration_intro],
        facts: contact_facts(registration),
        command: command,
        footer_note: @team_footer_note
      })
    )
    |> Mailer.deliver()
  end

  def deliver_call_request(%CallRequest{} = call_request) do
    team_email()
    |> subject("Prośba o rozmowę")
    |> text_body("""
    #{@call_request_intro}

    #{contact_lines(call_request)}
    """)
    |> html_body(
      EmailLayout.render(%{
        heading: "Prośba o rozmowę",
        preheader: @call_request_intro,
        paragraphs: [@call_request_intro],
        facts: contact_facts(call_request),
        footer_note: @team_footer_note
      })
    )
    |> Mailer.deliver()
  end

  defp team_email do
    new()
    |> to(Application.fetch_env!(:aware_rental, :team_email))
    |> from({"AwareRental", Application.fetch_env!(:aware_rental, :mail_from)})
  end

  defp approval_command(email) do
    %{
      label: "Po weryfikacji firmy zatwierdź konto poleceniem:",
      text: "#{Application.fetch_env!(:aware_rental, :approve_owner_command)} '#{email}'"
    }
  end

  defp contact_lines(contact),
    do: contact |> contact_facts() |> Enum.map_join("\n", &"#{&1.label}: #{&1.value}")

  defp contact_facts(contact) do
    [
      %{label: "Firma", value: contact.company},
      %{label: "Imię i nazwisko", value: contact.name},
      %{label: "E-mail", value: contact.email},
      %{label: "Telefon", value: contact.phone}
    ]
  end
end
