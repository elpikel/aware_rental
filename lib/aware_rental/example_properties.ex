defmodule AwareRental.ExampleProperties do
  @moduledoc """
  The example Owners, Properties and Units of `priv/repo/seeds/properties.exs`, with the
  availability and completion dates of `priv/repo/seeds/conversations.exs`, the details of
  `priv/repo/seeds/details.exs` and the photos of `priv/repo/seeds/photos.exs` (files in
  `priv/repo/seeds/photos/`).

  Used by `priv/repo/seeds.exs` in development and by `AwareRental.Release.seed_example_properties/0`
  in a release. It creates no user, Inquiry or Space Request and sends no email. Loading twice adds
  nothing: an Owner is found by name, a Property by Owner and name, Units are added only to a
  Property that has none, photos only to a Property that has none, and a date or a detail is set
  only where none is stored.
  """
  import Ecto.Query

  alias AwareRental.Accounts.Scope
  alias AwareRental.Owners.Owner
  alias AwareRental.Properties
  alias AwareRental.Properties.Photo
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.Repo
  alias AwareRental.Storage

  @default_completion_months_ahead 12
  @detail_notes [:source, :from_park_page]

  @doc """
  Creates the missing example Owners, Properties and Units. Returns how many Properties it created.
  """
  def load do
    {:ok, created} =
      Repo.transact(fn ->
        created =
          "properties.exs"
          |> read_examples()
          |> Enum.group_by(& &1.owner)
          |> Enum.map(&load_owner_properties/1)
          |> Enum.sum()

        {:ok, created}
      end)

    created
  end

  @doc """
  Confirms the availability of the example Properties available now and gives those under
  construction or planned a completion date, each only where none is stored.
  """
  def set_dates(today \\ Date.utc_today()) do
    example_names = "properties.exs" |> read_examples() |> Enum.map(& &1.name)
    dates = read_examples("conversations.exs")

    {:ok, :ok} =
      Repo.transact(fn ->
        confirm_availability(example_names, dates.availability_confirmed_days_ago, today)
        set_completion_dates(example_names, dates.completion_months_ahead, today)
        {:ok, :ok}
      end)

    :ok
  end

  @doc """
  Fills the details (address, description, distances, technical data and so on) of the example
  Properties, each field only where the Property has nothing stored, so nothing an Owner typed is
  replaced. Returns how many Properties it changed.
  """
  def fill_details do
    details_by_name = read_examples("details.exs")
    owner_by_name = "properties.exs" |> read_examples() |> Map.new(&{&1.name, &1.owner})

    Property
    |> from(as: :property)
    |> where([property: property], property.name in ^Map.keys(details_by_name))
    |> order_by([property: property], asc: property.id)
    |> preload([:owner, :units])
    |> Repo.all()
    |> Enum.filter(&(&1.owner.name == owner_by_name[&1.name]))
    |> Enum.count(&fill_blank_fields(&1, Map.fetch!(details_by_name, &1.name)))
  end

  defp fill_blank_fields(%Property{} = property, details) do
    attrs =
      details
      |> Map.drop(@detail_notes)
      |> Map.filter(fn {field, _value} -> property |> Map.fetch!(field) |> blank?() end)

    if attrs != %{} do
      {:ok, _property} = property |> Property.changeset(attrs) |> Repo.update()
    end

    attrs != %{}
  end

  defp blank?(value), do: value in [nil, "", [], false]

  @doc """
  Gives each example Property without photos the photos listed for it. Returns how many photos it
  added.

  A stored photo whose file is gone (uploads lost with a container that had no persistent volume)
  is forgotten first, so a Property left with no photo that way gets its photos back.
  """
  def attach_photos do
    photos_by_name = read_examples("photos.exs")
    owner_by_name = "properties.exs" |> read_examples() |> Map.new(&{&1.name, &1.owner})

    Property
    |> from(as: :property)
    |> where([property: property], property.name in ^Map.keys(photos_by_name))
    |> order_by([property: property], asc: property.id)
    |> preload([:owner, :photos])
    |> Repo.all()
    |> Enum.filter(&(&1.owner.name == owner_by_name[&1.name]))
    |> Enum.map(&forget_photos_without_file/1)
    |> Enum.filter(&(&1.photos == []))
    |> Enum.map(&add_photos(&1, Map.fetch!(photos_by_name, &1.name)))
    |> Enum.sum()
  end

  defp forget_photos_without_file(%Property{photos: photos} = property) do
    {kept, lost} = Enum.split_with(photos, &Storage.exists?(&1.storage_key))
    lost_ids = Enum.map(lost, & &1.id)

    if lost_ids != [] do
      Photo
      |> from(as: :photo)
      |> where([photo: photo], photo.id in ^lost_ids)
      |> Repo.delete_all()
    end

    %{property | photos: kept}
  end

  defp add_photos(%Property{} = property, photos) do
    scope = Scope.for_owner(property.owner)

    Enum.each(photos, fn %{file: file} ->
      {:ok, _photo} =
        Properties.add_photo(scope, property.id, %{path: seeds_path(["photos", file])})
    end)

    length(photos)
  end

  defp load_owner_properties({owner_name, owner_properties}) do
    owner = find_or_create_owner(owner_name)

    Enum.count(owner_properties, fn property_attrs ->
      {units_attrs, property_attrs} = Map.pop(property_attrs, :units, [])

      {created_or_found, property} =
        find_or_create_property(owner, Map.delete(property_attrs, :owner))

      add_units_once(property, units_attrs)
      created_or_found == :created
    end)
  end

  defp find_or_create_owner(owner_name) do
    case Repo.get_by(Owner, name: owner_name) do
      nil -> %Owner{} |> Owner.changeset(%{name: owner_name}) |> Repo.insert!()
      owner -> owner
    end
  end

  defp find_or_create_property(%Owner{} = owner, property_attrs) do
    Property
    |> from(as: :property)
    |> where([property: property], property.owner_id == ^owner.id)
    |> where([property: property], property.name == ^property_attrs.name)
    |> Repo.one()
    |> case do
      nil ->
        {:ok, property} = Properties.create_published_property(owner, property_attrs)
        {:created, property}

      property ->
        {:found, property}
    end
  end

  defp add_units_once(_property, []), do: :no_units

  defp add_units_once(%Property{} = property, units_attrs) do
    has_units? =
      Unit
      |> from(as: :unit)
      |> where([unit: unit], unit.property_id == ^property.id)
      |> Repo.exists?()

    if not has_units? do
      {:ok, _units} = Properties.replace_property_units(property, units_attrs)
    end
  end

  defp confirm_availability(example_names, days_ago_by_name, today) do
    example_names
    |> examples_without(:availability_confirmed_on, [:available])
    |> Enum.with_index()
    |> Enum.each(fn {property, index} ->
      days_ago = Map.get(days_ago_by_name, property.name, rem(index * 3, 21))

      {:ok, _property} =
        property.owner
        |> Scope.for_owner()
        |> Properties.confirm_availability(property.id, Date.add(today, -days_ago))
    end)
  end

  defp set_completion_dates(example_names, months_ahead_by_name, today) do
    example_names
    |> examples_without(:completion_date, [:under_construction, :planned])
    |> Enum.each(fn property ->
      months_ahead =
        Map.get(months_ahead_by_name, property.name, @default_completion_months_ahead)

      {:ok, _property} =
        property.owner
        |> Scope.for_owner()
        |> Properties.set_completion_date(property.id, %{
          completion_date: Date.shift(today, month: months_ahead)
        })
    end)
  end

  defp examples_without(example_names, field, statuses) do
    Property
    |> from(as: :property)
    |> where([property: property], property.name in ^example_names)
    |> where([property: property], property.status in ^statuses)
    |> where([property: property], is_nil(field(property, ^field)))
    |> order_by([property: property], asc: property.name)
    |> preload(:owner)
    |> Repo.all()
  end

  defp read_examples(file_name) do
    {examples, _bindings} =
      [file_name]
      |> seeds_path()
      |> Code.eval_file()

    examples
  end

  defp seeds_path(segments),
    do: Application.app_dir(:aware_rental, ["priv", "repo", "seeds" | segments])
end
