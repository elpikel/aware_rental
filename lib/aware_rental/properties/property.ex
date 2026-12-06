defmodule AwareRental.Properties.Property do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  alias AwareRental.Owners.Owner
  alias AwareRental.Properties.Building
  alias AwareRental.Properties.Distance
  alias AwareRental.Properties.Photo
  alias AwareRental.Properties.Rate
  alias AwareRental.Properties.Unit
  alias AwareRental.Validations
  alias AwareRental.Voivodeships

  @statuses [:available, :under_construction, :planned]
  @statuses_with_completion_date [:under_construction, :planned]
  @property_types [:big_box, :small_units, :urban_logistics, :light_production]
  @min_leases [:months_12, :years_3, :years_5]
  @base_rent_decimal_places 2
  @max_clear_height_m 100
  @max_floor_load_t_m2 100
  @max_service_charge_pln_m2 1000
  @rate_fields [:base_rent_eur_m2, :service_charge_pln_m2]
  @poland %{min_latitude: 48.5, max_latitude: 55.5, min_longitude: 13.5, max_longitude: 24.5}
  @outside_poland_message "Wskaż miejsce w Polsce."
  @unit_figures [:available_area_m2, :smallest_unit_m2]
  @basic_fields [:name, :town, :voivodeship, :status, :total_area_m2]
  @max_text_lengths %{
    name: 160,
    town: 80,
    address: 200,
    summary: 200,
    column_grid: 60,
    fire_protection: 200,
    loading: 200,
    lighting: 200,
    certificate: 120,
    headline: 90,
    office_fit_out: 80,
    intended_use: 80,
    description: 5000
  }
  @text_fields Map.keys(@max_text_lengths)
  @max_distances 4
  @max_buildings 8
  @max_submitted_pairs 20
  @pair_lists [
    %{field: :distances, schema: Distance, max: @max_distances, too_many: "odległości"},
    %{field: :buildings, schema: Building, max: @max_buildings, too_many: "budynków"}
  ]
  @max_slug_length 80
  @slug_id ~r/\A([0-9]{1,19})(?:-|\z)/
  @slug_separators ~r/[^a-z0-9]+/
  @polish_letters %{
    "ą" => "a",
    "ć" => "c",
    "ę" => "e",
    "ł" => "l",
    "ń" => "n",
    "ó" => "o",
    "ś" => "s",
    "ź" => "z",
    "ż" => "z"
  }
  @form_fields [
    :name,
    :town,
    :voivodeship,
    :status,
    :total_area_m2,
    :available_area_m2,
    :summary,
    :latitude,
    :longitude,
    :smallest_unit_m2,
    :completion_date,
    :property_type,
    :clear_height_m,
    :cold_storage,
    :heating,
    :base_rent_eur_m2,
    :address,
    :description,
    :office_area_m2,
    :column_grid,
    :floor_load_t_m2,
    :fire_protection,
    :loading,
    :lighting,
    :certificate,
    :food_grade,
    :service_charge_pln_m2,
    :min_lease,
    :headline,
    :office_fit_out,
    :intended_use
  ]

  schema "properties" do
    belongs_to :owner, Owner
    field :voivodeship, Ecto.Enum, values: Voivodeships.slugs()
    field :name, :string
    field :town, :string
    field :status, Ecto.Enum, values: @statuses
    field :total_area_m2, :integer
    field :available_area_m2, :integer
    field :summary, :string
    field :latitude, :float
    field :longitude, :float
    field :smallest_unit_m2, :integer
    field :cover_photo, :any, virtual: true
    field :completion_date, :date
    field :property_type, Ecto.Enum, values: @property_types
    field :clear_height_m, :decimal
    field :cold_storage, :boolean, default: false
    field :heating, :boolean, default: false
    field :base_rent_eur_m2, Rate
    field :address, :string
    field :description, :string
    field :office_area_m2, :integer
    field :column_grid, :string
    field :floor_load_t_m2, :decimal
    field :fire_protection, :string
    field :loading, :string
    field :lighting, :string
    field :certificate, :string
    field :food_grade, :boolean, default: false
    field :service_charge_pln_m2, Rate
    field :min_lease, Ecto.Enum, values: @min_leases
    field :availability_confirmed_on, :date
    field :views_count, :integer, default: 0
    field :published_at, :utc_datetime

    field :headline, :string
    field :office_fit_out, :string
    field :intended_use, :string

    embeds_many :distances, Distance, on_replace: :delete
    embeds_many :buildings, Building, on_replace: :delete

    has_many :units, Unit, preload_order: [asc: :position, asc: :id], on_replace: :delete
    has_many :photos, Photo, preload_order: [asc: :position, asc: :id]

    timestamps(type: :utc_datetime)
  end

  def changeset(%__MODULE__{} = property, attrs) do
    property
    |> cast(attrs, @form_fields, message: &invalid_value_message/2)
    |> Validations.trim_text(@text_fields)
    |> Validations.validate_required_fields([:name])
    |> validate_texts()
    |> validate_figures()
    |> cast_pair_lists(attrs)
    |> cast_assoc(:units,
      with: &unit_changeset/3,
      sort_param: :units_sort,
      drop_param: :units_drop
    )
    |> take_unit_figures_from_units()
    |> validate_complete_when_published()
    |> foreign_key_constraint(:owner_id)
    |> check_constraints()
  end

  def publish_changeset(%__MODULE__{} = property, %Date{} = today) do
    property
    |> change(published_at: DateTime.utc_now(:second))
    |> confirm_availability_when_available(today)
    |> validate_complete()
    |> check_constraints()
  end

  def published?(%__MODULE__{published_at: published_at}), do: not is_nil(published_at)

  def max_length(field), do: Map.fetch!(@max_text_lengths, field)

  def max_distances, do: @max_distances

  def max_buildings, do: @max_buildings

  def in_poland?(latitude, longitude) when is_number(latitude) and is_number(longitude) do
    latitude >= @poland.min_latitude and latitude <= @poland.max_latitude and
      longitude >= @poland.min_longitude and longitude <= @poland.max_longitude
  end

  def in_poland?(_latitude, _longitude), do: false

  def outside_poland_message, do: @outside_poland_message

  def statuses, do: @statuses

  def status_from_param(status) when is_binary(status),
    do: Enum.find(@statuses, &(Atom.to_string(&1) == status))

  def status_from_param(_status), do: nil

  def base_rent_changeset(%__MODULE__{} = property, attrs) do
    property
    |> cast(attrs, [:base_rent_eur_m2], message: &invalid_value_message/2)
    |> validate_required([:base_rent_eur_m2], message: "Podaj stawkę")
    |> validate_base_rent()
    |> check_constraint(:base_rent_eur_m2, name: :properties_base_rent_eur_m2_not_negative)
  end

  def completion_date_changeset(%__MODULE__{} = property, attrs, %Date{} = today) do
    property
    |> cast(attrs, [:completion_date], message: &Validations.invalid_value_message/2)
    |> Validations.validate_required_fields([:completion_date])
    |> validate_completion_date_allowed()
    |> validate_change(:completion_date, fn :completion_date, completion_date ->
      if Date.before?(completion_date, today),
        do: [completion_date: "Termin oddania nie może być w przeszłości"],
        else: []
    end)
  end

  def availability_confirmation_changeset(%__MODULE__{} = property, %Date{} = today) do
    change(property, availability_confirmed_on: today)
  end

  def completion_date_settable?(%__MODULE__{status: status}),
    do: status in @statuses_with_completion_date

  def slug(%__MODULE__{id: id, name: name}) when is_integer(id) do
    id_part = Integer.to_string(id)
    name_length = @max_slug_length - String.length(id_part) - 1

    case name_slug(name, name_length) do
      "" -> id_part
      name_part -> id_part <> "-" <> name_part
    end
  end

  def id_from_slug(slug) when is_binary(slug) do
    case Regex.run(@slug_id, slug) do
      [_match, id] -> String.to_integer(id)
      nil -> nil
    end
  end

  def property_type_label(:big_box), do: "Big box"
  def property_type_label(:small_units), do: "Małe moduły (SBU)"
  def property_type_label(:urban_logistics), do: "Logistyka miejska"
  def property_type_label(:light_production), do: "Lekka produkcja"

  defp name_slug(nil, _max_length), do: ""

  defp name_slug(name, max_length) do
    name
    |> String.downcase()
    |> String.replace(Map.keys(@polish_letters), &Map.fetch!(@polish_letters, &1))
    |> String.replace(@slug_separators, "-")
    |> String.trim("-")
    |> String.slice(0, max_length)
    |> String.trim_trailing("-")
  end

  defp invalid_value_message(field, _metadata) when field in @rate_fields,
    do: "Podaj stawkę liczbą, np. 4,50"

  defp invalid_value_message(field, metadata),
    do: Validations.invalid_value_message(field, metadata)

  defp validate_texts(changeset) do
    @max_text_lengths
    |> Map.delete(:description)
    |> Enum.reduce(changeset, fn {field, max_length}, changeset ->
      Validations.validate_text(changeset, [field], max: max_length)
    end)
    |> Validations.validate_multiline_text(:description, max: max_length(:description))
  end

  defp validate_figures(changeset) do
    changeset
    |> Validations.validate_area(:total_area_m2)
    |> Validations.validate_area(:available_area_m2, allow_zero: true)
    |> Validations.validate_area(:smallest_unit_m2)
    |> Validations.validate_area(:office_area_m2, allow_zero: true)
    |> validate_number(:latitude,
      greater_than_or_equal_to: @poland.min_latitude,
      less_than_or_equal_to: @poland.max_latitude,
      message: @outside_poland_message
    )
    |> validate_number(:longitude,
      greater_than_or_equal_to: @poland.min_longitude,
      less_than_or_equal_to: @poland.max_longitude,
      message: @outside_poland_message
    )
    |> validate_number(:clear_height_m, greater_than: 0, message: "Podaj wartość większą od zera")
    |> validate_number(:clear_height_m,
      less_than_or_equal_to: @max_clear_height_m,
      message: "Najwyżej %{number} m"
    )
    |> validate_number(:floor_load_t_m2,
      greater_than: 0,
      message: "Podaj wartość większą od zera"
    )
    |> validate_number(:floor_load_t_m2,
      less_than_or_equal_to: @max_floor_load_t_m2,
      message: "Najwyżej %{number} t/m²"
    )
    |> validate_base_rent()
    |> validate_number(:service_charge_pln_m2,
      greater_than_or_equal_to: 0,
      message: "Podaj stawkę nie mniejszą od zera"
    )
    |> validate_number(:service_charge_pln_m2,
      less_than_or_equal_to: @max_service_charge_pln_m2,
      message: "Najwyżej %{number} zł/m²"
    )
  end

  defp validate_base_rent(changeset) do
    changeset
    |> validate_number(:base_rent_eur_m2,
      greater_than: 0,
      message: "Podaj stawkę większą od zera"
    )
    |> validate_number(:base_rent_eur_m2,
      less_than_or_equal_to: Validations.max_rate_eur_m2(),
      message: "Najwyżej %{number} €/m²"
    )
    |> validate_change(:base_rent_eur_m2, fn :base_rent_eur_m2, rent ->
      if decimal_places(rent) > @base_rent_decimal_places,
        do: [base_rent_eur_m2: "Najwyżej dwa miejsca po przecinku"],
        else: []
    end)
  end

  defp cast_pair_lists(changeset, attrs) do
    Enum.reduce(@pair_lists, changeset, &cast_pair_list(&2, attrs, &1))
  end

  defp cast_pair_list(changeset, attrs, %{field: field} = pair_list) do
    if submitted_pair_count(attrs, field) > @max_submitted_pairs do
      add_error(changeset, field, too_many_pairs_message(pair_list))
    else
      changeset
      |> cast_embed(field)
      |> validate_pair_count(pair_list)
      |> drop_blank_pairs_on_write(pair_list)
    end
  end

  defp submitted_pair_count(attrs, field) do
    case Map.get(attrs, Atom.to_string(field), Map.get(attrs, field)) do
      pairs when is_map(pairs) or is_list(pairs) -> Enum.count(pairs)
      _no_pairs -> 0
    end
  end

  defp validate_pair_count(changeset, %{field: field, max: max} = pair_list) do
    if length(given_pairs(changeset, pair_list)) > max,
      do: add_error(changeset, field, too_many_pairs_message(pair_list)),
      else: changeset
  end

  defp drop_blank_pairs_on_write(changeset, %{field: field} = pair_list) do
    prepare_changes(changeset, fn changeset ->
      if changed?(changeset, field),
        do:
          put_embed(
            changeset,
            field,
            Enum.map(given_pairs(changeset, pair_list), &apply_changes/1)
          ),
        else: changeset
    end)
  end

  defp given_pairs(changeset, %{field: field, schema: schema}) do
    changeset
    |> get_change(field, [])
    |> Enum.reject(&(&1.action == :replace or schema.blank?(&1)))
  end

  defp too_many_pairs_message(%{max: max, too_many: noun}), do: "Najwyżej #{max} #{noun}"

  defp unit_changeset(%Unit{} = unit, attrs, position) do
    unit
    |> Unit.changeset(attrs)
    |> put_change(:position, position)
  end

  defp take_unit_figures_from_units(changeset) do
    if units_given?(changeset),
      do: Enum.reduce(@unit_figures, changeset, &delete_change(&2, &1)),
      else: Enum.reduce(@unit_figures, changeset, &validate_not_above_total_area(&2, &1))
  end

  defp units_given?(changeset) do
    case get_assoc(changeset, :units, :struct) do
      [_unit | _units] -> true
      _no_units -> false
    end
  end

  defp validate_not_above_total_area(changeset, field) do
    area_m2 = get_field(changeset, field)
    total_area_m2 = get_field(changeset, :total_area_m2)

    if changed?(changeset, field) or changed?(changeset, :total_area_m2),
      do:
        add_error_when_above(changeset, field, %{area_m2: area_m2, total_area_m2: total_area_m2}),
      else: changeset
  end

  defp add_error_when_above(changeset, field, %{area_m2: area_m2, total_area_m2: total_area_m2})
       when is_integer(area_m2) and is_integer(total_area_m2) and area_m2 > total_area_m2,
       do: add_error(changeset, field, "Nie więcej niż powierzchnia całkowita")

  defp add_error_when_above(changeset, _field, _areas), do: changeset

  defp validate_complete_when_published(%Ecto.Changeset{data: property} = changeset) do
    if published?(property), do: validate_complete(changeset), else: changeset
  end

  defp validate_complete(changeset) do
    changeset
    |> Validations.validate_required_fields(@basic_fields)
    |> validate_required([:latitude, :longitude], message: "Wskaż położenie na mapie")
  end

  defp confirm_availability_when_available(changeset, today) do
    if get_field(changeset, :status) == :available,
      do: put_change(changeset, :availability_confirmed_on, today),
      else: changeset
  end

  defp check_constraints(changeset) do
    changeset
    |> check_constraint(:published_at,
      name: :properties_published_complete,
      message: "Uzupełnij podstawowe dane przed publikacją"
    )
    |> check_constraint(:total_area_m2, name: :properties_total_area_m2_positive)
    |> check_constraint(:available_area_m2, name: :properties_available_area_m2_not_negative)
    |> check_constraint(:latitude, name: :properties_latitude_range)
    |> check_constraint(:longitude, name: :properties_longitude_range)
    |> check_constraint(:smallest_unit_m2, name: :properties_smallest_unit_m2_positive)
    |> check_constraint(:clear_height_m, name: :properties_clear_height_m_positive)
    |> check_constraint(:base_rent_eur_m2, name: :properties_base_rent_eur_m2_not_negative)
    |> check_constraint(:office_area_m2, name: :properties_office_area_m2_not_negative)
    |> check_constraint(:floor_load_t_m2, name: :properties_floor_load_t_m2_positive)
    |> check_constraint(:service_charge_pln_m2,
      name: :properties_service_charge_pln_m2_not_negative
    )
  end

  defp decimal_places(%Decimal{} = rent) do
    rent
    |> Decimal.normalize()
    |> Map.fetch!(:exp)
    |> min(0)
    |> abs()
  end

  defp validate_completion_date_allowed(%Ecto.Changeset{data: property} = changeset) do
    if completion_date_settable?(property),
      do: changeset,
      else:
        add_error(
          changeset,
          :completion_date,
          "Termin oddania ustawisz tylko dla obiektu w budowie lub planowanego"
        )
  end
end
