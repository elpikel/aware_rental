defmodule AwareRental.Inquiries.Notifier do
  @moduledoc false

  import Swoosh.Email

  alias AwareRental.Accounts.User
  alias AwareRental.EmailLayout
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Mailer
  alias AwareRental.Measures
  alias AwareRental.MoveIn
  alias AwareRental.Owners.Owner
  alias AwareRental.SpaceRequests.SpaceRequest
  alias AwareRental.Validations

  @tenant_footer_note "Dostajesz tę wiadomość, bo ten adres e-mail podano w zapytaniu na AwareRental."
  @tenant_message_label "Treść wiadomości"
  @message_label "Wiadomość"
  @answer_in_panel_label "Odpowiedz w panelu"

  def deliver_confirmation(%Inquiry{property: property} = inquiry) do
    new()
    |> to(inquiry.email)
    |> copy_advisor(inquiry.advisor_email)
    |> from(sender())
    |> subject(subject_line(inquiry.kind, Validations.strip_control_characters(property.name)))
    |> text_body(body(inquiry))
    |> html_body(confirmation_html(inquiry))
    |> Mailer.deliver()
  end

  def deliver_owner_notification(%Inquiry{property: property} = inquiry, %{
        to: owner_user_email,
        panel_url: panel_url
      }) do
    new()
    |> to(owner_user_email)
    |> from(sender())
    |> subject("Nowe zapytanie: #{Validations.strip_control_characters(property.name)}")
    |> text_body(owner_notification_body(inquiry, panel_url))
    |> html_body(owner_notification_html(inquiry, panel_url))
    |> Mailer.deliver()
  end

  def deliver_reply(%Inquiry{property: property} = inquiry, %{
        body: reply_body,
        user: %User{} = user,
        owner: %Owner{} = owner
      }) do
    new()
    |> to(inquiry.email)
    |> copy_advisor(inquiry.advisor_email)
    |> from(sender())
    |> reply_to(user.email)
    |> subject("Odpowiedź w sprawie: #{Validations.strip_control_characters(property.name)}")
    |> text_body("""
    #{reply_body}

    #{signature(user, owner)}
    """)
    |> html_body(
      reply_html(%{property: property, body: reply_body, signature: signature(user, owner)})
    )
    |> Mailer.deliver()
  end

  defp sender, do: {"AwareRental", Application.fetch_env!(:aware_rental, :mail_from)}

  defp copy_advisor(email, nil), do: email
  defp copy_advisor(email, advisor_email), do: cc(email, advisor_email)

  defp subject_line(:message, property_name), do: "Twoje zapytanie o #{property_name}"
  defp subject_line(:visit_request, property_name), do: "Twoja prośba o wizytę: #{property_name}"

  defp body(%Inquiry{property: property} = inquiry) do
    """
    Dzień dobry #{inquiry.name},

    #{opening(inquiry.kind)} #{property.name} (#{property.town}).

    #{inquiry |> need_facts() |> fact_lines()}
    #{@tenant_message_label |> message_quote(inquiry.message) |> message_section()}
    #{owner_routing(property)}

    Zespół AwareRental
    """
  end

  defp confirmation_html(%Inquiry{property: property} = inquiry) do
    EmailLayout.render(%{
      heading: confirmation_heading(inquiry.kind),
      preheader: "#{inquiry.kind |> opening() |> String.capitalize()} #{property.name}.",
      paragraphs: [
        "Dzień dobry #{inquiry.name},",
        "#{opening(inquiry.kind)} #{property.name} (#{property.town})."
      ],
      facts: [
        %{label: "Nieruchomość", value: property.name},
        %{label: "Miejscowość", value: property.town} | need_facts(inquiry)
      ],
      quote: message_quote(@tenant_message_label, inquiry.message),
      closing_paragraphs: [owner_routing(property)],
      footer_note: @tenant_footer_note
    })
  end

  defp owner_routing(property),
    do:
      "Twoja wiadomość trafiła do działu najmu #{property.owner.name}. Odpowiedź przyjdzie na ten adres e-mail."

  defp owner_notification_body(%Inquiry{property: property} = inquiry, panel_url) do
    """
    Dzień dobry,

    jest nowe zapytanie o #{property.name}.

    #{inquiry |> owner_facts() |> fact_lines()}
    #{@message_label |> message_quote(inquiry.message) |> message_section()}
    #{@answer_in_panel_label}: #{panel_url}

    Zespół AwareRental
    """
  end

  defp owner_notification_html(%Inquiry{property: property} = inquiry, panel_url) do
    EmailLayout.render(%{
      heading: "Nowe zapytanie",
      preheader: "Jest nowe zapytanie o #{property.name}.",
      paragraphs: ["Dzień dobry,", "jest nowe zapytanie o #{property.name}."],
      facts: owner_facts(inquiry),
      quote: message_quote(@message_label, inquiry.message),
      action: %{label: @answer_in_panel_label, url: panel_url},
      footer_note: "Dostajesz tę wiadomość, bo masz konto w panelu właściciela AwareRental."
    })
  end

  defp reply_html(%{property: property, body: reply_body, signature: signature}) do
    EmailLayout.render(%{
      heading: "Odpowiedź w sprawie: #{property.name}",
      preheader: "Właściciel odpowiedział na Twoje zapytanie o #{property.name}.",
      quote: message_quote(@message_label, reply_body),
      closing_paragraphs: [signature],
      footer_note: @tenant_footer_note
    })
  end

  defp signature(%User{} = user, %Owner{} = owner), do: "#{user.name}, #{owner.name}"

  defp need_facts(%Inquiry{} = inquiry) do
    [
      %{label: "Potrzebna powierzchnia", value: Measures.square_metres(inquiry.area_needed_m2)},
      %{label: "Termin wprowadzenia", value: MoveIn.label(inquiry.move_in)}
    ]
  end

  defp owner_facts(%Inquiry{} = inquiry) do
    [%{label: "Źródło", value: Inquiry.source_label(inquiry.kind)}] ++
      owner_need_facts(inquiry) ++ [%{label: "Firma", value: Inquiry.tenant_label(inquiry)}]
  end

  defp owner_need_facts(%Inquiry{kind: :space_request, space_request: %SpaceRequest{}} = inquiry) do
    [
      %{label: "Potrzebna powierzchnia", value: SpaceRequest.area_label(inquiry.space_request)},
      %{label: "Termin wprowadzenia", value: MoveIn.label(inquiry.move_in)}
      | SpaceRequest.parameter_facts(inquiry.space_request)
    ]
  end

  defp owner_need_facts(%Inquiry{} = inquiry), do: need_facts(inquiry)

  defp fact_lines(facts), do: Enum.map_join(facts, "\n", &"#{&1.label}: #{&1.value}")

  defp message_quote(_label, nil), do: nil
  defp message_quote(label, message), do: %{label: label, text: message}

  defp message_section(nil), do: ""
  defp message_section(%{label: label, text: text}), do: "\n#{label}:\n#{text}\n"

  defp opening(:message), do: "dziękujemy za zapytanie o"
  defp opening(:visit_request), do: "dziękujemy za prośbę o wizytę w nieruchomości"

  defp confirmation_heading(:message), do: "Dziękujemy za zapytanie"
  defp confirmation_heading(:visit_request), do: "Dziękujemy za prośbę o wizytę"
end
