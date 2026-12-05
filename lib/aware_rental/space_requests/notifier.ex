defmodule AwareRental.SpaceRequests.Notifier do
  @moduledoc false

  import Swoosh.Email

  alias AwareRental.EmailLayout
  alias AwareRental.Mailer
  alias AwareRental.Measures
  alias AwareRental.MoveIn
  alias AwareRental.Properties.Property
  alias AwareRental.SpaceRequests.SpaceRequest
  alias AwareRental.Voivodeships

  @thanks "dziękujemy za zgłoszenie zapotrzebowania. Właściciele z pasującą powierzchnią odpowiedzą na ten adres e-mail."

  def deliver_copy(%SpaceRequest{} = space_request) do
    new()
    |> to(space_request.email)
    |> copy_advisor(space_request.advisor_email)
    |> from({"AwareRental", Application.fetch_env!(:aware_rental, :mail_from)})
    |> subject("Twoje zapotrzebowanie na AwareRental")
    |> text_body(body(space_request))
    |> html_body(html(space_request))
    |> Mailer.deliver()
  end

  defp copy_advisor(email, nil), do: email
  defp copy_advisor(email, advisor_email), do: cc(email, advisor_email)

  defp body(%SpaceRequest{} = space_request) do
    """
    Dzień dobry #{space_request.name},

    #{@thanks}

    #{space_request |> request_lines() |> Enum.join("\n")}

    #{company_visibility(space_request.show_company)}

    Zespół AwareRental
    """
  end

  defp html(%SpaceRequest{} = space_request) do
    EmailLayout.render(%{
      heading: "Twoje zapotrzebowanie",
      preheader: "Dziękujemy za zgłoszenie zapotrzebowania.",
      paragraphs: ["Dzień dobry #{space_request.name},", @thanks],
      facts:
        parameters(space_request) ++
          [%{label: "Widoczność firmy", value: company_visibility(space_request.show_company)}],
      quote: other_requirements_quote(space_request.other_requirements),
      footer_note:
        "Dostajesz tę wiadomość, bo ten adres e-mail podano w zapotrzebowaniu na AwareRental."
    })
  end

  defp request_lines(%SpaceRequest{} = space_request) do
    lines = Enum.map(parameters(space_request), &"#{&1.label}: #{&1.value}")

    case other_requirements_quote(space_request.other_requirements) do
      nil -> lines
      %{label: label, text: text} -> lines ++ ["#{label}:\n#{text}"]
    end
  end

  defp parameters(%SpaceRequest{} = space_request) do
    [
      %{label: "Gdzie", value: where(space_request.voivodeship)},
      %{label: "Powierzchnia magazynu", value: area_range(space_request)},
      space_request.office_area_m2 &&
        %{label: "Biuro", value: Measures.square_metres(space_request.office_area_m2)},
      %{label: "Termin wprowadzenia", value: MoveIn.label(space_request.move_in)},
      %{
        label: "Długość najmu",
        value: SpaceRequest.lease_length_label(space_request.lease_length)
      },
      space_request.property_type &&
        %{label: "Typ obiektu", value: Property.property_type_label(space_request.property_type)},
      space_request.min_clear_height_m &&
        %{
          label: "Wysokość składowania",
          value: "od #{Measures.metres(space_request.min_clear_height_m)}"
        },
      ticked_requirements(space_request)
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp other_requirements_quote(nil), do: nil

  defp other_requirements_quote(other_requirements),
    do: %{label: "Inne wymagania", text: other_requirements}

  defp where(nil), do: "Cała Polska"
  defp where(voivodeship), do: "województwo #{Voivodeships.name(voivodeship)}"

  defp area_range(%SpaceRequest{area_min_m2: area_min_m2, area_max_m2: nil}),
    do: "od #{Measures.square_metres(area_min_m2)}"

  defp area_range(%SpaceRequest{area_min_m2: area_min_m2, area_max_m2: area_max_m2}),
    do: "od #{Measures.square_metres(area_min_m2)} do #{Measures.square_metres(area_max_m2)}"

  defp ticked_requirements(%SpaceRequest{} = space_request) do
    case Enum.filter(SpaceRequest.requirements(), &Map.fetch!(space_request, &1.field)) do
      [] -> nil
      ticked -> %{label: "Wymagania", value: Enum.map_join(ticked, ", ", & &1.label)}
    end
  end

  defp company_visibility(true), do: "Właściciele zobaczą nazwę Twojej firmy."

  defp company_visibility(false),
    do: "Właściciele zobaczą tylko parametry zapotrzebowania, bez nazwy firmy."
end
