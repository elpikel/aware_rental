defmodule AwareRental.Properties do
  @moduledoc false

  import Ecto.Query

  require Logger

  alias AwareRental.Accounts.Scope
  alias AwareRental.Owners.Owner
  alias AwareRental.Properties.Filter
  alias AwareRental.Properties.MapArea
  alias AwareRental.Properties.Photo
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.Repo
  alias AwareRental.Storage

  @max_photo_bytes 8 * 1024 * 1024
  @max_photos 20

  @max_map_points 20_000

  @bigint_range -9_223_372_036_854_775_808..9_223_372_036_854_775_807

  def list_properties(%Filter{} = filter, %{limit: limit, offset: offset} = page)
      when is_integer(limit) and limit > 0 and is_integer(offset) and offset >= 0 do
    filter
    |> matching_query(today(page))
    |> where_inside(Map.get(page, :bounds))
    |> order_by(^result_order(filter.sort))
    |> limit(^limit)
    |> offset(^offset)
    |> Repo.all()
    |> with_cover_photo()
  end

  def count_properties(%Filter{} = filter, %{} = options) do
    filter
    |> matching_query(today(options))
    |> where_inside(Map.get(options, :bounds))
    |> Repo.aggregate(:count)
  end

  def matches?(%Filter{} = filter, %{} = options, property_id)
      when is_integer(property_id) and property_id in @bigint_range do
    filter
    |> matching_query(today(options))
    |> where([property: property], property.id == ^property_id)
    |> Repo.exists?()
  end

  def position_of(%Filter{} = filter, %{} = options, property_id)
      when is_integer(property_id) and property_id in @bigint_range do
    ranked =
      filter
      |> matching_query(today(options))
      |> where_inside(Map.get(options, :bounds))
      |> windows([], result_order: [order_by: ^result_order(filter.sort)])
      |> select([property: property], %{
        id: property.id,
        row_number: over(row_number(), :result_order)
      })

    ranked
    |> subquery()
    |> from(as: :ranked)
    |> where([ranked: ranked], ranked.id == ^property_id)
    |> select([ranked: ranked], ranked.row_number - 1)
    |> Repo.one()
  end

  def list_map_points(%Filter{} = filter, today \\ Date.utc_today()) do
    filter
    |> matching_query(today)
    |> order_by([property: property], asc: property.id)
    |> limit(^@max_map_points)
    |> select([property: property], %{
      id: property.id,
      name: property.name,
      status: property.status,
      latitude: property.latitude,
      longitude: property.longitude
    })
    |> Repo.all()
  end

  def bounding_box(%Filter{} = filter, today \\ Date.utc_today()) do
    filter
    |> matching_query(today)
    |> select([property: property], %{
      west: min(property.longitude),
      south: min(property.latitude),
      east: max(property.longitude),
      north: max(property.latitude)
    })
    |> Repo.one!()
    |> case do
      %{west: nil} -> nil
      bounding_box -> bounding_box
    end
  end

  def get_property!(id) do
    id
    |> stored_id!(Property)
    |> published_property_query()
    |> preload([:owner, :photos])
    |> Repo.one!()
  end

  def get_published_property(id) do
    case stored_id(id) do
      {:ok, property_id} ->
        property_id |> published_property_query() |> Repo.one() |> with_cover_photo()

      :error ->
        nil
    end
  end

  def get_property_for_path(id) when is_integer(id) and id in @bigint_range do
    Property
    |> from(as: :property)
    |> where([property: property], property.id == ^id)
    |> where_published()
    |> select([property: property], struct(property, [:id, :name]))
    |> Repo.one()
  end

  def get_property_for_path(_id), do: nil

  def list_sitemap_entries(limit) when is_integer(limit) and limit > 0 do
    Property
    |> from(as: :property)
    |> where_published()
    |> order_by([property: property], desc: property.updated_at, desc: property.id)
    |> limit(^limit)
    |> select([property: property], struct(property, [:id, :name, :updated_at]))
    |> Repo.all()
  end

  def list_owner_properties(%Scope{} = scope) do
    scope
    |> owner_properties_units_first_query()
    |> preload([:units, :photos])
    |> Repo.all()
  end

  def list_owner_properties(%Scope{} = scope, %{limit: limit, except_ids: except_ids})
      when is_integer(limit) and limit > 0 and is_list(except_ids) do
    scope
    |> owner_properties_units_first_query()
    |> where_id_not_in(except_ids)
    |> limit(^limit)
    |> preload([:units, :photos])
    |> Repo.all()
  end

  def count_owner_properties(%Scope{} = scope) do
    scope
    |> owner_properties_query()
    |> select([property: property], count(property.id))
    |> Repo.one!()
  end

  def list_owner_properties_without_rent(%Scope{} = scope) do
    scope
    |> owner_properties_by_name_query()
    |> where_published()
    |> where([property: property], is_nil(property.base_rent_eur_m2))
    |> Repo.all()
  end

  def list_owner_offers(%Scope{} = scope, status \\ nil) when is_atom(status) do
    scope
    |> owner_offers_query(status)
    |> Repo.all()
  end

  def list_owner_offers(%Scope{} = scope, status, %{limit: limit, except_ids: except_ids})
      when is_atom(status) and is_integer(limit) and limit > 0 and is_list(except_ids) do
    scope
    |> owner_offers_query(status)
    |> where_id_not_in(except_ids)
    |> limit(^limit)
    |> Repo.all()
  end

  def count_owner_offers(%Scope{} = scope, status) when is_atom(status) do
    scope
    |> owner_properties_query()
    |> where_published()
    |> where_status(status)
    |> select([property: property], count(property.id))
    |> Repo.one!()
  end

  def best_matches_for(%{voivodeship: voivodeship, area_min_m2: area_min_m2})
      when is_integer(area_min_m2) do
    Property
    |> from(as: :property)
    |> where_published()
    |> where_voivodeship(voivodeship)
    |> where(
      [property: property],
      coalesce(property.available_area_m2, property.total_area_m2) >= ^area_min_m2
    )
    |> distinct([property: property], asc: property.owner_id)
    |> order_by([property: property],
      asc: coalesce(property.available_area_m2, property.total_area_m2),
      asc: property.name,
      asc: property.id
    )
    |> Repo.all()
  end

  def get_owner_property!(%Scope{} = scope, property_id) do
    scope
    |> owner_property_query(property_id)
    |> preload([:units, :photos])
    |> Repo.one!()
  end

  def owner_summary(%Scope{} = scope) do
    scope
    |> owner_properties_query()
    |> where_published()
    |> select([property: property], %{
      properties: count(property.id),
      available_m2: coalesce(sum(property.available_area_m2), 0),
      views: coalesce(sum(property.views_count), 0),
      without_rent: filter(count(property.id), is_nil(property.base_rent_eur_m2))
    })
    |> Repo.one!()
  end

  def confirm_availability(%Scope{} = scope, property_id, today \\ Date.utc_today()) do
    case scope |> owner_property_query(property_id) |> Repo.one!() do
      %Property{status: :available} = property ->
        property
        |> Property.availability_confirmation_changeset(today)
        |> Repo.update()

      %Property{} ->
        {:error, :not_available}
    end
  end

  def set_completion_date(%Scope{} = scope, property_id, attrs) do
    scope
    |> owner_property_query(property_id)
    |> Repo.one!()
    |> Property.completion_date_changeset(attrs, Date.utc_today())
    |> Repo.update()
  end

  def set_base_rent(%Scope{} = scope, property_id, attrs) do
    scope
    |> owner_property_query(property_id)
    |> Repo.one!()
    |> Property.base_rent_changeset(attrs)
    |> Repo.update()
  end

  def availability_staleness(%Property{availability_confirmed_on: nil}, %Date{}),
    do: %{stale?: true, days: nil}

  def availability_staleness(%Property{availability_confirmed_on: confirmed_on}, %Date{} = today) do
    days = Date.diff(today, confirmed_on)
    %{stale?: days > availability_stale_after_days(), days: days}
  end

  def record_view(%Property{id: property_id}) do
    Property
    |> from(as: :property)
    |> where([property: property], property.id == ^property_id)
    |> Repo.update_all(inc: [views_count: 1])

    :ok
  end

  def get_owner_unit!(%Scope{} = scope, unit_id) do
    scope
    |> owner_unit_query(unit_id)
    |> Repo.one!()
  end

  def change_unit(%Unit{} = unit, attrs \\ %{}) do
    Unit.changeset(unit, attrs)
  end

  def create_unit(%Scope{} = scope, property_id, attrs) do
    property = scope |> owner_property_query(property_id) |> Repo.one!()

    write_unit(property.id, fn ->
      %Unit{property_id: property.id}
      |> Unit.changeset(attrs)
      |> Repo.insert()
    end)
  end

  def update_unit(%Scope{} = scope, unit_id, attrs) do
    unit = get_owner_unit!(scope, unit_id)

    write_unit(unit.property_id, fn ->
      unit
      |> Unit.changeset(attrs)
      |> Repo.update()
    end)
  end

  def delete_unit(%Scope{} = scope, unit_id) do
    unit = get_owner_unit!(scope, unit_id)

    write_unit(unit.property_id, fn -> Repo.delete(unit) end)
  end

  def replace_property_units(%Property{id: property_id}, units_attrs)
      when is_integer(property_id) and is_list(units_attrs) do
    write_unit(property_id, fn ->
      Unit
      |> from(as: :unit)
      |> where([unit: unit], unit.property_id == ^property_id)
      |> Repo.delete_all()

      insert_units_in_order(property_id, units_attrs, 0)
    end)
  end

  def import_units(%Scope{} = scope, property_id, %{
        additions: additions,
        updates: updates,
        base_rent: base_rent
      })
      when is_list(additions) and is_list(updates) do
    property = scope |> owner_property_query(property_id) |> Repo.one!()

    write_unit(property.id, fn ->
      with {:ok, added} <-
             insert_units_in_order(property.id, additions, next_unit_position(property.id)),
           {:ok, changed} <- update_property_units(property.id, updates),
           {:ok, _property} <- import_base_rent(property, base_rent) do
        {:ok, %{added: length(added), changed: length(changed)}}
      end
    end)
  end

  def create_published_property(%Owner{id: owner_id}, attrs) do
    %Property{owner_id: owner_id, published_at: DateTime.utc_now(:second)}
    |> Property.changeset(attrs)
    |> Repo.insert()
  end

  def change_property(%Property{} = property, attrs \\ %{}) do
    Property.changeset(property, attrs)
  end

  def save_draft(%Scope{owner: %Owner{id: owner_id}}, attrs) do
    %Property{owner_id: owner_id}
    |> Property.changeset(attrs)
    |> save_property(&Repo.insert/1)
  end

  def update_property(%Scope{} = scope, property_id, attrs) do
    scope
    |> owner_property_query(property_id)
    |> preload(:units)
    |> Repo.one!()
    |> Property.changeset(attrs)
    |> save_property(&Repo.update/1)
  end

  def publish_property(%Scope{} = scope, property_id, today \\ Date.utc_today()) do
    case scope |> owner_property_query(property_id) |> Repo.one!() do
      %Property{published_at: nil} = property ->
        property
        |> Property.publish_changeset(today)
        |> Repo.update()

      %Property{} = property ->
        {:ok, property}
    end
  end

  def delete_draft(%Scope{} = scope, property_id) do
    property = scope |> owner_property_query(property_id) |> Repo.one!()

    deleted =
      Repo.transact(fn ->
        case lock_property_for_delete(property.id) do
          %Property{published_at: nil} = draft -> delete_draft_rows(draft)
          %Property{} -> {:error, :published}
        end
      end)

    with {:ok, %{draft: draft, storage_keys: storage_keys}} <- deleted do
      delete_stored_files(storage_keys)
      {:ok, draft}
    end
  end

  def max_photo_bytes, do: @max_photo_bytes

  def max_photos, do: @max_photos

  def add_photo(%Scope{} = scope, property_id, %{path: path}) do
    property = scope |> owner_property_query(property_id) |> Repo.one!()

    with {:ok, image_type} <- check_photo_file(path) do
      Repo.transact(fn ->
        lock_property(property.id)

        with {:ok, position} <- next_photo_position(property.id) do
          store_photo(%{property_id: property.id, path: path, position: position}, image_type)
        end
      end)
    end
  end

  def delete_photo(%Scope{} = scope, photo_id) do
    photo = scope |> owner_photo_query(photo_id) |> Repo.one!()

    deleted =
      Repo.transact(fn ->
        lock_property(photo.property_id)

        scope
        |> owner_photo_query(photo.id)
        |> Repo.one!()
        |> Repo.delete()
      end)

    with {:ok, deleted_photo} <- deleted do
      delete_stored_files([deleted_photo.storage_key])
      {:ok, deleted_photo}
    end
  end

  def move_photo(%Scope{} = scope, photo_id, direction) when direction in [:up, :down] do
    photo = scope |> owner_photo_query(photo_id) |> Repo.one!()

    Repo.transact(fn ->
      lock_property(photo.property_id)

      photo.property_id
      |> property_photos()
      |> swap_with_neighbour(photo.id, direction)
      |> save_photo_positions()
    end)
  end

  defp owner_properties_query(%Scope{owner: %Owner{id: owner_id}}) do
    Property
    |> from(as: :property)
    |> where([property: property], property.owner_id == ^owner_id)
  end

  defp owner_properties_units_first_query(%Scope{} = scope) do
    property_units =
      Unit
      |> from(as: :unit)
      |> where([unit: unit], unit.property_id == parent_as(:property).id)

    scope
    |> owner_properties_query()
    |> order_by([property: property],
      desc: exists(subquery(property_units)),
      asc: property.name,
      asc: property.id
    )
  end

  defp where_id_not_in(query, []), do: query

  defp where_id_not_in(query, ids),
    do: where(query, [property: property], property.id not in ^ids)

  defp owner_offers_query(%Scope{} = scope, status) do
    scope
    |> owner_properties_by_name_query()
    |> where_published()
    |> where_status(status)
  end

  defp owner_properties_by_name_query(%Scope{} = scope) do
    scope
    |> owner_properties_query()
    |> order_by([property: property], asc: property.name, asc: property.id)
  end

  defp owner_property_query(%Scope{} = scope, property_id) do
    id = stored_id!(property_id, Property)

    scope
    |> owner_properties_query()
    |> where([property: property], property.id == ^id)
  end

  defp owner_photo_query(%Scope{owner: %Owner{id: owner_id}}, photo_id) do
    id = stored_id!(photo_id, Photo)

    Photo
    |> from(as: :photo)
    |> join(:inner, [photo: photo], property in assoc(photo, :property), as: :property)
    |> where([photo: photo], photo.id == ^id)
    |> where([property: property], property.owner_id == ^owner_id)
  end

  defp owner_unit_query(%Scope{owner: %Owner{id: owner_id}}, unit_id) do
    id = stored_id!(unit_id, Unit)

    Unit
    |> from(as: :unit)
    |> join(:inner, [unit: unit], property in assoc(unit, :property), as: :property)
    |> where([unit: unit], unit.id == ^id)
    |> where([property: property], property.owner_id == ^owner_id)
  end

  defp stored_id!(id, queryable) do
    case stored_id(id) do
      {:ok, stored_id} -> stored_id
      :error -> raise Ecto.NoResultsError, queryable: queryable
    end
  end

  defp stored_id(id) do
    case Ecto.Type.cast(:id, id) do
      {:ok, stored_id} when stored_id in @bigint_range -> {:ok, stored_id}
      _not_a_stored_id -> :error
    end
  end

  defp with_cover_photo(nil), do: nil

  defp with_cover_photo(%Property{} = property),
    do: [property] |> with_cover_photo() |> hd()

  defp with_cover_photo([]), do: []

  defp with_cover_photo(properties) when is_list(properties) do
    first_photos =
      Photo
      |> from(as: :photo)
      |> where([photo: photo], photo.property_id in ^Enum.map(properties, & &1.id))
      |> distinct([photo: photo], asc: photo.property_id)
      |> order_by([photo: photo], asc: photo.position, asc: photo.id)
      |> Repo.all()
      |> Map.new(&{&1.property_id, &1})

    Enum.map(properties, &%{&1 | cover_photo: Map.get(first_photos, &1.id)})
  end

  defp published_property_query(property_id) do
    Property
    |> from(as: :property)
    |> where([property: property], property.id == ^property_id)
    |> where_published()
  end

  defp matching_query(%Filter{} = filter, %Date{} = today) do
    Property
    |> from(as: :property)
    |> where_published()
    |> where_voivodeship(filter.voivodeship)
    |> where_area(filter)
    |> where_availability(filter, today)
    |> where_property_type(filter.property_type)
    |> where_clear_height(Filter.minimum_clear_height_m(filter))
    |> where_cold_storage(filter.cold_storage)
    |> where_heating(filter.heating)
    |> where_rent_given(filter.with_rent)
  end

  defp today(options), do: Map.get_lazy(options, :today, &Date.utc_today/0)

  defp where_inside(query, nil), do: query

  defp where_inside(query, %MapArea{} = area) do
    where(
      query,
      [property: property],
      property.longitude >= ^area.west and property.longitude <= ^area.east and
        property.latitude >= ^area.south and property.latitude <= ^area.north
    )
  end

  defp availability_stale_after_days,
    do: Application.fetch_env!(:aware_rental, :availability_stale_after_days)

  defp write_unit(property_id, write) do
    Repo.transact(fn ->
      lock_property(property_id)

      with {:ok, written} <- write.() do
        recalculate_unit_totals(property_id)
        {:ok, written}
      end
    end)
  end

  defp save_property(%Ecto.Changeset{} = changeset, write) do
    recalculate? =
      Map.has_key?(changeset.changes, :units) and
        Ecto.Changeset.get_assoc(changeset, :units, :struct) != []

    Repo.transact(fn ->
      with {:ok, property} <- write.(changeset) do
        {:ok, recalculate_from_units(property, recalculate?)}
      end
    end)
  end

  defp recalculate_from_units(property, false), do: property

  defp recalculate_from_units(%Property{} = property, true),
    do: struct(property, recalculate_unit_totals(property.id))

  defp lock_property_for_delete(property_id) do
    Property
    |> from(as: :property)
    |> where([property: property], property.id == ^property_id)
    |> lock("FOR UPDATE")
    |> preload(:photos)
    |> Repo.one!()
  end

  defp delete_draft_rows(%Property{photos: photos} = draft) do
    with {:ok, deleted} <- Repo.delete(draft) do
      {:ok, %{draft: deleted, storage_keys: Enum.map(photos, & &1.storage_key)}}
    end
  end

  defp delete_stored_files(storage_keys) do
    Enum.each(storage_keys, fn storage_key ->
      case Storage.delete(storage_key) do
        :ok ->
          :ok

        {:error, reason} ->
          Logger.error("Photo file #{storage_key} was not deleted: #{inspect(reason)}")
      end
    end)
  end

  defp check_photo_file(path) do
    case File.stat(path) do
      {:ok, %File.Stat{size: size}} when size > @max_photo_bytes -> {:error, :too_large}
      {:ok, %File.Stat{}} -> Photo.image_type(path)
      {:error, _reason} -> {:error, :not_an_image}
    end
  end

  defp next_photo_position(property_id) do
    photo_count =
      Photo
      |> from(as: :photo)
      |> where([photo: photo], photo.property_id == ^property_id)
      |> select([photo: photo], %{
        count: count(photo.id),
        next_position: coalesce(max(photo.position) + 1, 0)
      })
      |> Repo.one!()

    if photo_count.count >= @max_photos,
      do: {:error, :too_many},
      else: {:ok, photo_count.next_position}
  end

  defp store_photo(%{property_id: property_id, path: path, position: position}, image_type) do
    storage_key = Photo.storage_key(property_id, image_type.extension)

    with :ok <- Storage.store(path, storage_key) do
      %{
        property_id: property_id,
        storage_key: storage_key,
        content_type: image_type.content_type,
        position: position
      }
      |> Photo.create_changeset()
      |> Repo.insert()
      |> remove_file_unless_stored(storage_key)
    end
  end

  defp remove_file_unless_stored({:ok, photo}, _storage_key), do: {:ok, photo}

  defp remove_file_unless_stored({:error, changeset}, storage_key) do
    delete_stored_files([storage_key])
    {:error, changeset}
  end

  defp property_photos(property_id) do
    Photo
    |> from(as: :photo)
    |> where([photo: photo], photo.property_id == ^property_id)
    |> order_by([photo: photo], asc: photo.position, asc: photo.id)
    |> Repo.all()
  end

  defp swap_with_neighbour(photos, photo_id, direction) do
    index =
      Enum.find_index(photos, &(&1.id == photo_id)) ||
        raise Ecto.NoResultsError, queryable: Photo

    neighbour_index = if direction == :up, do: index - 1, else: index + 1

    if neighbour_index in 0..(length(photos) - 1)//1,
      do: Enum.slide(photos, index, neighbour_index),
      else: photos
  end

  defp save_photo_positions(photos) do
    photos
    |> Enum.with_index()
    |> Enum.reduce_while({:ok, []}, fn {photo, position}, {:ok, saved} ->
      case photo |> Ecto.Changeset.change(position: position) |> Repo.update() do
        {:ok, photo} -> {:cont, {:ok, [photo | saved]}}
        {:error, changeset} -> {:halt, {:error, changeset}}
      end
    end)
    |> case do
      {:ok, saved} -> {:ok, Enum.reverse(saved)}
      {:error, changeset} -> {:error, changeset}
    end
  end

  defp lock_property(property_id) do
    Property
    |> from(as: :property)
    |> where([property: property], property.id == ^property_id)
    |> lock("FOR NO KEY UPDATE")
    |> select([property: property], property.id)
    |> Repo.one!()
  end

  defp insert_units_in_order(property_id, units_attrs, first_position) do
    units_attrs
    |> Enum.with_index(first_position)
    |> Enum.reduce_while({:ok, []}, fn {unit_attrs, position}, {:ok, units} ->
      %Unit{property_id: property_id, position: position}
      |> Unit.changeset(unit_attrs)
      |> Repo.insert()
      |> case do
        {:ok, unit} -> {:cont, {:ok, [unit | units]}}
        {:error, changeset} -> {:halt, {:error, changeset}}
      end
    end)
    |> case do
      {:ok, units} -> {:ok, Enum.reverse(units)}
      {:error, changeset} -> {:error, changeset}
    end
  end

  defp next_unit_position(property_id) do
    Unit
    |> from(as: :unit)
    |> where([unit: unit], unit.property_id == ^property_id)
    |> select([unit: unit], coalesce(max(unit.position) + 1, 0))
    |> Repo.one!()
  end

  defp update_property_units(property_id, updates) do
    units_by_id =
      Unit
      |> from(as: :unit)
      |> where([unit: unit], unit.property_id == ^property_id)
      |> where([unit: unit], unit.id in ^Enum.map(updates, & &1.unit_id))
      |> Repo.all()
      |> Map.new(&{&1.id, &1})

    updates
    |> Enum.reduce_while({:ok, []}, fn %{unit_id: unit_id, attrs: attrs}, {:ok, changed} ->
      with {:ok, unit} <- Map.fetch(units_by_id, unit_id),
           {:ok, updated} <- unit |> Unit.changeset(attrs) |> Repo.update() do
        {:cont, {:ok, [updated | changed]}}
      else
        :error -> {:halt, {:error, :unit_not_found}}
        {:error, changeset} -> {:halt, {:error, changeset}}
      end
    end)
  end

  defp import_base_rent(%Property{} = property, nil), do: {:ok, property}

  defp import_base_rent(%Property{} = property, base_rent) do
    property
    |> Property.base_rent_changeset(%{base_rent_eur_m2: base_rent})
    |> Repo.update()
  end

  defp recalculate_unit_totals(property_id) do
    totals =
      Unit
      |> from(as: :unit)
      |> where([unit: unit], unit.property_id == ^property_id)
      |> select([unit: unit], %{
        available_area_m2: coalesce(filter(sum(unit.area_m2), unit.status == ^:available), 0),
        smallest_unit_m2: filter(min(unit.area_m2), unit.status == ^:available)
      })
      |> Repo.one!()

    Property
    |> from(as: :property)
    |> where([property: property], property.id == ^property_id)
    |> Repo.update_all(
      set: [
        available_area_m2: totals.available_area_m2,
        smallest_unit_m2: totals.smallest_unit_m2,
        updated_at: DateTime.utc_now(:second)
      ]
    )

    totals
  end

  defp where_published(query) do
    where(query, [property: property], not is_nil(property.published_at))
  end

  defp where_status(query, nil), do: query

  defp where_status(query, status) do
    where(query, [property: property], property.status == ^status)
  end

  defp where_voivodeship(query, nil), do: query

  defp where_voivodeship(query, voivodeship) do
    where(query, [property: property], property.voivodeship == ^voivodeship)
  end

  defp where_area(query, %Filter{area: nil}), do: query

  defp where_area(query, %Filter{area: :small_units}) do
    where(query, [property: property], property.smallest_unit_m2 <= 2_000)
  end

  defp where_area(query, %Filter{} = filter) do
    minimum_area_m2 = Filter.minimum_area_m2(filter)

    where(
      query,
      [property: property],
      coalesce(property.available_area_m2, property.total_area_m2) >= ^minimum_area_m2
    )
  end

  defp where_availability(query, %Filter{availability: nil}, _today), do: query

  defp where_availability(query, %Filter{availability: :now}, _today) do
    where(query, [property: property], property.status == ^:available)
  end

  defp where_availability(query, %Filter{} = filter, today) do
    latest_completion_date = Date.shift(today, month: Filter.months_ahead(filter))

    where(
      query,
      [property: property],
      property.status == ^:available or property.completion_date <= ^latest_completion_date
    )
  end

  defp where_property_type(query, nil), do: query

  defp where_property_type(query, property_type) do
    where(query, [property: property], property.property_type == ^property_type)
  end

  defp where_clear_height(query, nil), do: query

  defp where_clear_height(query, minimum_clear_height_m) do
    where(query, [property: property], property.clear_height_m >= ^minimum_clear_height_m)
  end

  defp where_cold_storage(query, false), do: query

  defp where_cold_storage(query, true),
    do: where(query, [property: property], property.cold_storage)

  defp where_heating(query, false), do: query
  defp where_heating(query, true), do: where(query, [property: property], property.heating)

  defp where_rent_given(query, false), do: query

  defp where_rent_given(query, true) do
    where(query, [property: property], not is_nil(property.base_rent_eur_m2))
  end

  defp result_order(sort) do
    sort_order(sort) ++ [asc: dynamic([property: property], property.id)]
  end

  defp sort_order(:match) do
    [
      asc: voivodeship_position(),
      asc: dynamic([property: property], property.name)
    ]
  end

  defp sort_order(:rent) do
    [
      asc_nulls_last: dynamic([property: property], property.base_rent_eur_m2),
      asc: dynamic([property: property], property.name)
    ]
  end

  defp sort_order(:area) do
    [
      desc:
        dynamic(
          [property: property],
          coalesce(property.available_area_m2, property.total_area_m2)
        ),
      asc: dynamic([property: property], property.name)
    ]
  end

  defp sort_order(:date) do
    [
      desc: dynamic([property: property], property.status == ^:available),
      asc_nulls_last: dynamic([property: property], property.completion_date),
      asc: dynamic([property: property], property.name)
    ]
  end

  defp voivodeship_position do
    voivodeship_order = Ecto.Enum.dump_values(Property, :voivodeship)

    dynamic(
      [property: property],
      fragment(
        "array_position(?::varchar[], ?::varchar)",
        type(^voivodeship_order, {:array, :string}),
        property.voivodeship
      )
    )
  end
end
