defmodule AwareRental.SpaceRequests.SpaceRequest do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Measures
  alias AwareRental.MoveIn
  alias AwareRental.Properties.Property
  alias AwareRental.Validations
  alias AwareRental.Voivodeships

  @lease_lengths [:undecided, :up_to_12_months, :years_1_3, :years_3_5, :over_5_years]
  @clear_heights_m [8, 10, 12]
  @requirements [
    %{field: :cold_storage, label: "Chłodnia"},
    %{field: :heating, label: "Ogrzewanie"},
    %{field: :food_grade, label: "Standard spożywczy"},
    %{field: :high_power, label: "Duża moc przyłączeniowa"},
    %{field: :loading_docks, label: "Doki załadunkowe"}
  ]
  @requirement_fields Enum.map(@requirements, & &1.field)
  @demand_property_type :light_production
  @demand_requirements @requirement_fields ++ [@demand_property_type]
  @parameter_fields [:voivodeship, :area_min_m2, :move_in, :property_type | @requirement_fields]
  @max_text_length 160
  @max_other_requirements_length 2000

  schema "space_requests" do
    field :voivodeship, Ecto.Enum, values: Voivodeships.slugs()
    field :area_min_m2, :integer
    field :area_max_m2, :integer
    field :office_area_m2, :integer
    field :move_in, Ecto.Enum, values: MoveIn.values()
    field :lease_length, Ecto.Enum, values: @lease_lengths, default: :undecided
    field :property_type, Ecto.Enum, values: Ecto.Enum.values(Property, :property_type)
    field :min_clear_height_m, :integer
    field :cold_storage, :boolean, default: false
    field :heating, :boolean, default: false
    field :food_grade, :boolean, default: false
    field :high_power, :boolean, default: false
    field :loading_docks, :boolean, default: false
    field :other_requirements, :string
    field :name, :string
    field :company, :string
    field :email, :string
    field :phone, :string
    field :advisor_email, :string
    field :show_company, :boolean, default: true

    timestamps(type: :utc_datetime)
  end

  def changeset(%__MODULE__{} = space_request, attrs) do
    space_request
    |> cast(
      attrs,
      [
        :voivodeship,
        :area_min_m2,
        :area_max_m2,
        :office_area_m2,
        :move_in,
        :lease_length,
        :property_type,
        :min_clear_height_m,
        :other_requirements,
        :name,
        :company,
        :email,
        :phone,
        :advisor_email,
        :show_company
      ] ++ @requirement_fields,
      message: &Validations.invalid_value_message/2
    )
    |> Validations.trim_text([
      :other_requirements,
      :name,
      :company,
      :email,
      :phone,
      :advisor_email
    ])
    |> Validations.validate_required_fields(
      [:area_min_m2, :move_in, :lease_length, :name, :company, :email, :phone, :show_company] ++
        @requirement_fields
    )
    |> Validations.validate_text([:name, :company], max: @max_text_length)
    |> Validations.validate_multiline_text(:other_requirements,
      max: @max_other_requirements_length
    )
    |> Validations.validate_email(:email)
    |> Validations.validate_email(:advisor_email)
    |> Validations.validate_phone(:phone)
    |> Validations.validate_area(:area_min_m2)
    |> Validations.validate_area(:area_max_m2)
    |> validate_area_max_not_below_min()
    |> Validations.validate_area(:office_area_m2, allow_zero: true)
    |> validate_inclusion(:min_clear_height_m, @clear_heights_m,
      message: Validations.invalid_value_message(:min_clear_height_m, [])
    )
    |> check_constraint(:area_min_m2, name: :space_requests_area_min_m2_positive)
    |> check_constraint(:area_max_m2, name: :space_requests_area_max_m2_not_below_min)
    |> check_constraint(:office_area_m2, name: :space_requests_office_area_m2_not_negative)
  end

  def clear_heights_m, do: @clear_heights_m

  def max_length(field) when field in [:name, :company], do: @max_text_length
  def max_length(:other_requirements), do: @max_other_requirements_length
  def max_length(:phone), do: Validations.max_phone_length()
  def max_length(field) when field in [:email, :advisor_email], do: Validations.max_email_length()

  def requirements, do: @requirements

  def demand_requirements, do: @demand_requirements

  def demand_property_type, do: @demand_property_type

  def parameter_fields, do: @parameter_fields

  def requirement_keys(%__MODULE__{} = space_request) do
    Enum.filter(@demand_requirements, &requirement?(space_request, &1))
  end

  def requirement_label(@demand_property_type),
    do: Property.property_type_label(@demand_property_type)

  def requirement_label(requirement),
    do: Enum.find_value(@requirements, &(&1.field == requirement && &1.label))

  def place_label(nil), do: "Cała Polska"
  def place_label(voivodeship), do: Voivodeships.name(voivodeship)

  def field_label(:lease_length), do: "Długość najmu"
  def field_label(:property_type), do: "Typ obiektu"
  def field_label(:min_clear_height_m), do: "Wysokość składowania"

  def clear_height_label(clear_height_m), do: "od #{Measures.metres(clear_height_m)}"

  def area_label(%__MODULE__{area_min_m2: area_min_m2, area_max_m2: area_max_m2})
      when is_integer(area_max_m2) and area_max_m2 > area_min_m2,
      do: "#{Measures.whole_number(area_min_m2)}–#{Measures.square_metres(area_max_m2)}"

  def area_label(%__MODULE__{area_min_m2: area_min_m2}), do: Measures.square_metres(area_min_m2)

  def parameter_facts(%__MODULE__{} = space_request) do
    [
      %{field: :lease_length, value: lease_length_label(space_request.lease_length)},
      space_request.property_type &&
        %{
          field: :property_type,
          value: Property.property_type_label(space_request.property_type)
        },
      space_request.min_clear_height_m &&
        %{
          field: :min_clear_height_m,
          value: clear_height_label(space_request.min_clear_height_m)
        }
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.map(&%{label: field_label(&1.field), value: &1.value})
  end

  def lease_length_label(:undecided), do: "Do ustalenia"
  def lease_length_label(:up_to_12_months), do: "Do 12 miesięcy"
  def lease_length_label(:years_1_3), do: "1–3 lata"
  def lease_length_label(:years_3_5), do: "3–5 lat"
  def lease_length_label(:over_5_years), do: "Ponad 5 lat"

  defp requirement?(%__MODULE__{property_type: property_type}, @demand_property_type),
    do: property_type == @demand_property_type

  defp requirement?(%__MODULE__{} = space_request, field), do: Map.fetch!(space_request, field)

  defp validate_area_max_not_below_min(changeset) do
    area_min_m2 = get_field(changeset, :area_min_m2)

    validate_change(changeset, :area_max_m2, fn :area_max_m2, area_max_m2 ->
      if is_integer(area_min_m2) and area_max_m2 < area_min_m2,
        do: [area_max_m2: "Podaj wartość nie mniejszą niż powierzchnia od"],
        else: []
    end)
  end
end
