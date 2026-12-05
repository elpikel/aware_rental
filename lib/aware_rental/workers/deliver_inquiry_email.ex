defmodule AwareRental.Workers.DeliverInquiryEmail do
  @moduledoc false

  use Oban.Worker, queue: :mailers, max_attempts: 5, unique: [period: 300]

  alias AwareRental.Inquiries
  alias AwareRental.JobResult

  def job(%{email: :tenant_confirmation, inquiry_id: inquiry_id}),
    do: new(%{inquiry_id: inquiry_id, email: "tenant_confirmation"})

  def job(%{
        email: :owner_notification,
        inquiry_id: inquiry_id,
        user_id: user_id,
        panel_url: panel_url
      }),
      do:
        new(%{
          inquiry_id: inquiry_id,
          email: "owner_notification",
          user_id: user_id,
          panel_url: panel_url
        })

  def job(%{email: :reply, inquiry_id: inquiry_id, message_id: message_id}),
    do: new(%{inquiry_id: inquiry_id, email: "reply", message_id: message_id})

  @impl Oban.Worker
  def perform(%Oban.Job{args: args}) do
    case delivery(args) do
      %{email: email, inquiry_id: inquiry_id} = delivery ->
        delivery
        |> Inquiries.deliver_email()
        |> JobResult.from("Inquiry #{inquiry_id} #{email} email delivery")

      nil ->
        {:cancel, :invalid_args}
    end
  end

  defp delivery(%{"email" => "tenant_confirmation", "inquiry_id" => inquiry_id})
       when is_integer(inquiry_id),
       do: %{email: :tenant_confirmation, inquiry_id: inquiry_id}

  defp delivery(%{
         "email" => "owner_notification",
         "inquiry_id" => inquiry_id,
         "user_id" => user_id,
         "panel_url" => panel_url
       })
       when is_integer(inquiry_id) and is_integer(user_id) and is_binary(panel_url),
       do: %{
         email: :owner_notification,
         inquiry_id: inquiry_id,
         user_id: user_id,
         panel_url: panel_url
       }

  defp delivery(%{"email" => "reply", "inquiry_id" => inquiry_id, "message_id" => message_id})
       when is_integer(inquiry_id) and is_integer(message_id),
       do: %{email: :reply, inquiry_id: inquiry_id, message_id: message_id}

  defp delivery(_args), do: nil
end
