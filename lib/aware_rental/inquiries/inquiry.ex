defmodule AwareRental.Inquiries.Inquiry do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Inquiries.Message
  alias AwareRental.MoveIn
  alias AwareRental.Properties.Property
  alias AwareRental.SpaceRequests.SpaceRequest
  alias AwareRental.Validations

  @form_kinds [:message, :visit_request]
  @kinds @form_kinds ++ [:space_request]
  @statuses [:new, :taken_up, :qualified, :visit, :closed]
  @max_text_length 160
  @hidden_company "Firma ukryta"

  schema "inquiries" do
    belongs_to :property, Property
    belongs_to :space_request, SpaceRequest
    has_many :messages, Message, preload_order: [asc: :inserted_at, asc: :id]
    field :kind, Ecto.Enum, values: @kinds, default: :message
    field :status, Ecto.Enum, values: @statuses, default: :new
    field :name, :string
    field :company, :string
    field :email, :string
    field :area_needed_m2, :integer
    field :move_in, Ecto.Enum, values: MoveIn.values()
    field :advisor_email, :string
    field :show_company, :boolean, default: true
    field :message, :string, virtual: true

    timestamps(type: :utc_datetime)
  end

  def changeset(%__MODULE__{} = inquiry, attrs) do
    inquiry
    |> cast(
      attrs,
      [:kind, :name, :company, :email, :area_needed_m2, :move_in, :advisor_email, :message],
      message: &Validations.invalid_value_message/2
    )
    |> Validations.trim_text([:name, :company, :email, :advisor_email, :message])
    |> update_change(:message, &blank_to_nil/1)
    |> Validations.validate_required_fields([
      :kind,
      :name,
      :company,
      :email,
      :area_needed_m2,
      :move_in
    ])
    |> validate_inclusion(:kind, @form_kinds,
      message: Validations.invalid_value_message(:kind, [])
    )
    |> Validations.validate_text([:name, :company], max: @max_text_length)
    |> Validations.validate_multiline_text(:message, max: Message.max_body_length())
    |> Validations.validate_email(:email)
    |> Validations.validate_email(:advisor_email)
    |> Validations.validate_area(:area_needed_m2)
    |> check_constraint(:area_needed_m2, name: :inquiries_area_needed_m2_positive)
    |> foreign_key_constraint(:property_id)
  end

  def space_request_changeset(%SpaceRequest{} = space_request, %Property{id: property_id}) do
    %__MODULE__{
      property_id: property_id,
      space_request_id: space_request.id,
      kind: :space_request,
      status: :new,
      name: space_request.name,
      company: space_request.company,
      email: space_request.email,
      advisor_email: space_request.advisor_email,
      area_needed_m2: space_request.area_min_m2,
      move_in: space_request.move_in,
      show_company: space_request.show_company
    }
    |> change()
    |> unique_constraint([:space_request_id, :property_id],
      name: :inquiries_space_request_id_property_id_index
    )
    |> foreign_key_constraint(:property_id)
    |> foreign_key_constraint(:space_request_id)
  end

  def status_changeset(%__MODULE__{} = inquiry, attrs) do
    inquiry
    |> cast(attrs, [:status], empty_values: [], message: &Validations.invalid_value_message/2)
    |> Validations.validate_required_fields([:status])
  end

  def tenant_label(%__MODULE__{show_company: false}), do: @hidden_company
  def tenant_label(%__MODULE__{company: company}), do: company

  def tenant_contact(%__MODULE__{show_company: false}), do: nil

  def tenant_contact(%__MODULE__{} = inquiry) do
    %{
      name: inquiry.name,
      email: inquiry.email,
      advisor_email: inquiry.advisor_email,
      phone: tenant_phone(inquiry.space_request)
    }
  end

  def advisor_in_conversation?(%__MODULE__{advisor_email: advisor_email}),
    do: is_binary(advisor_email)

  def statuses, do: @statuses

  def kinds, do: @kinds

  def form_kinds, do: @form_kinds

  def max_length(field) when field in [:name, :company], do: @max_text_length
  def max_length(field) when field in [:email, :advisor_email], do: Validations.max_email_length()
  def max_length(:message), do: Message.max_body_length()

  def status_label(:new), do: "Nowe"
  def status_label(:taken_up), do: "Podjęte"
  def status_label(:qualified), do: "Zakwalifikowane"
  def status_label(:visit), do: "Wizyta"
  def status_label(:closed), do: "Zamknięte"

  def source_label(:message), do: "Formularz na stronie nieruchomości"
  def source_label(:visit_request), do: "Prośba o wizytę"
  def source_label(:space_request), do: "Zapotrzebowanie"

  def source_detail_label(:space_request), do: "Zapotrzebowanie najemcy"
  def source_detail_label(kind), do: source_label(kind)

  def source_short_label(:message), do: "Formularz"
  def source_short_label(:visit_request), do: "Prośba o wizytę"
  def source_short_label(:space_request), do: "Zapotrzebowanie"

  defp tenant_phone(%SpaceRequest{phone: phone}), do: phone
  defp tenant_phone(_space_request), do: nil

  defp blank_to_nil(""), do: nil
  defp blank_to_nil(text), do: text
end
