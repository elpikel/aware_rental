defmodule AwareRental.Imports do
  @moduledoc false

  import Ecto.Query

  alias AwareRental.Accounts.Scope
  alias AwareRental.CSV
  alias AwareRental.Imports.Columns
  alias AwareRental.Imports.Import
  alias AwareRental.Imports.Row
  alias AwareRental.Owners.Owner
  alias AwareRental.Properties
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.Repo
  alias AwareRental.Xlsx

  @zip_signature <<0x50, 0x4B, 0x03, 0x04>>
  @first_data_row 2
  @first_unit_index 0
  @history_limit 50
  @reader_supervisor AwareRental.Imports.ReaderSupervisor
  @readers_busy "Trwa wczytywanie innych plików. Spróbuj ponownie za chwilę."
  @too_complex "Plik jest za duży albo zbyt złożony, żeby go wczytać."
  @api_fields %{
    property: "property",
    unit_label: "unit",
    area_m2: "area_m2",
    status: "status",
    tenant_name: "tenant",
    lease_end: "lease_end",
    base_rent: "base_rent"
  }
  @row_error_messages [
    missing_property: "brak nazwy nieruchomości.",
    invalid_property: "nieprawidłowa nazwa nieruchomości.",
    property_not_found: "nie znaleziono nieruchomości o tej nazwie.",
    ambiguous_property: "kilka Twoich nieruchomości ma tę nazwę.",
    missing_area: "brak powierzchni modułu.",
    invalid_area: "nieprawidłowa powierzchnia modułu.",
    missing_status: "brak statusu modułu.",
    unknown_status: "nieznany status modułu.",
    invalid_label: "nieprawidłowe oznaczenie modułu.",
    duplicate_unit: "zduplikowany moduł w pliku.",
    invalid_tenant: "nieprawidłowa nazwa najemcy.",
    invalid_lease_end: "nieprawidłowy koniec umowy (podaj miesiąc i rok, np. 03.2029).",
    invalid_rent: "nieprawidłowy czynsz bazowy.",
    invalid_unit: "moduł musi być obiektem z polami."
  ]

  def read_file(path) when is_binary(path) do
    limits = reader_limits()
    parent = self()
    reply_tag = make_ref()

    read = fn ->
      limit_heap(limits.max_heap_bytes)
      {:ok, _timer} = :timer.kill_after(limits.timeout_ms)
      send(parent, {reply_tag, read_rows_safely(path)})
    end

    case Task.Supervisor.start_child(@reader_supervisor, read) do
      {:ok, reader} ->
        await_reader(
          %{reader: reader, monitor: Process.monitor(reader), reply_tag: reply_tag},
          limits.timeout_ms
        )

      {:error, :max_children} ->
        {:error, @readers_busy}
    end
  end

  def preview(%Scope{} = scope, rows, mapping) when is_list(rows) and is_map(mapping) do
    plan = scope |> Properties.list_owner_properties() |> plan(rows, mapping)

    %{
      to_add: plan.to_add,
      to_change: plan.to_change,
      errors: plan.errors,
      unlabelled_additions?: Enum.any?(plan.to_add, &is_nil(&1.label)),
      summary: summary(plan)
    }
  end

  def apply(%Scope{} = scope, rows, mapping, %{kind: :file} = source)
      when is_list(rows) and is_map(mapping) do
    apply_plan_in_transaction(scope, source, &plan(&1, rows, mapping))
  end

  def apply_units(%Scope{} = scope, units) when is_list(units) do
    apply_plan_in_transaction(scope, %{kind: :api}, fn properties ->
      plan_entries(
        properties,
        units |> Enum.with_index(@first_unit_index) |> Enum.map(&unit_entry/1)
      )
    end)
  end

  def row_errors do
    Enum.map(@row_error_messages, fn {code, message} -> %{code: code, message: message} end)
  end

  def list_imports(%Scope{owner: %Owner{id: owner_id}}) do
    Import
    |> from(as: :import)
    |> where([import: import], import.owner_id == ^owner_id)
    |> order_by([import: import], desc: import.inserted_at, desc: import.id)
    |> limit(@history_limit)
    |> Repo.all()
  end

  defp reader_limits do
    config = Application.fetch_env!(:aware_rental, __MODULE__)

    %{
      max_heap_bytes: Keyword.fetch!(config, :reader_max_heap_bytes),
      timeout_ms: Keyword.fetch!(config, :reader_timeout_ms)
    }
  end

  defp limit_heap(max_heap_bytes) do
    Process.flag(:max_heap_size, %{
      size: div(max_heap_bytes, :erlang.system_info(:wordsize)),
      kill: true,
      error_logger: false,
      include_shared_binaries: true
    })
  end

  defp await_reader(
         %{reader: reader, monitor: monitor, reply_tag: reply_tag} = reading,
         timeout_ms
       ) do
    receive do
      {^reply_tag, result} ->
        Process.demonitor(monitor, [:flush])
        result

      {:DOWN, ^monitor, :process, ^reader, _reason} ->
        {:error, @too_complex}
    after
      timeout_ms -> stop_reader(reading)
    end
  end

  defp read_rows_safely(path) do
    read_rows(path)
  rescue
    _exception -> {:error, @too_complex}
  catch
    _kind, _reason -> {:error, @too_complex}
  end

  defp read_rows(path) do
    case File.open(path, [:read, :binary], &IO.binread(&1, byte_size(@zip_signature))) do
      {:ok, @zip_signature} -> Xlsx.read(path)
      {:ok, _text} -> path |> File.read!() |> CSV.decode()
      {:error, _reason} -> {:error, "Nie udało się odczytać pliku."}
    end
  end

  defp stop_reader(%{reader: reader, monitor: monitor, reply_tag: reply_tag}) do
    Process.exit(reader, :kill)

    receive do
      {:DOWN, ^monitor, :process, ^reader, _reason} -> :ok
    end

    receive do
      {^reply_tag, _late_result} -> :ok
    after
      0 -> :ok
    end

    {:error, @too_complex}
  end

  defp apply_plan_in_transaction(%Scope{owner: %Owner{id: owner_id}} = scope, source, plan_fun) do
    Repo.transact(fn ->
      plan = scope |> Properties.list_owner_properties() |> plan_fun.()

      if plan.to_add == [] and plan.to_change == [] do
        {:ok, %{added: 0, changed: 0, errors: plan.errors, import: nil}}
      else
        with {:ok, applied} <- apply_plan(scope, plan),
             {:ok, import} <-
               record_import(owner_id, source, Map.put(applied, :errors, plan.errors)) do
          {:ok,
           %{added: applied.added, changed: applied.changed, errors: plan.errors, import: import}}
        end
      end
    end)
  end

  defp plan(properties, rows, mapping) do
    columns = Columns.field_columns(mapping)
    missing_fields = Columns.required_fields() -- Map.keys(columns)

    if missing_fields == [] do
      entries =
        rows
        |> Enum.with_index(@first_data_row)
        |> Enum.reject(fn {cells, _row} -> not is_list(cells) or Row.blank?(cells) end)
        |> Enum.map(fn {cells, row} -> %{row: row, cells: cells, columns: columns} end)

      plan_entries(properties, entries)
    else
      %{
        to_add: [],
        to_change: [],
        errors: [
          %{row: nil, code: :missing_columns, message: missing_columns_message(missing_fields)}
        ]
      }
    end
  end

  defp unit_entry({%{} = unit, index}) do
    fields = Enum.filter(Columns.fields(), &Map.has_key?(unit, Map.fetch!(@api_fields, &1)))

    %{
      row: index,
      cells: Enum.map(fields, &api_cell(&1, Map.fetch!(unit, Map.fetch!(@api_fields, &1)))),
      columns: fields |> Enum.with_index() |> Map.new()
    }
  end

  defp unit_entry({_not_an_object, index}), do: %{row: index, cells: nil, columns: %{}}

  defp api_cell(:lease_end, value) when is_number(value), do: value
  defp api_cell(_field, value), do: api_cell(value)

  defp api_cell(nil), do: ""
  defp api_cell(value) when is_binary(value), do: value
  defp api_cell(value) when is_integer(value), do: Integer.to_string(value)
  defp api_cell(value) when is_float(value), do: Float.to_string(value)
  defp api_cell(value), do: value

  defp plan_entries(properties, entries) do
    properties_by_name = Enum.group_by(properties, &comparable(&1.name))
    initial = %{to_add: [], to_change: [], errors: [], taken_labels: MapSet.new()}

    entries
    |> Enum.reduce(initial, &plan_row(&2, &1, properties_by_name))
    |> then(fn plan ->
      %{
        to_add: Enum.reverse(plan.to_add),
        to_change: Enum.reverse(plan.to_change),
        errors: Enum.reverse(plan.errors)
      }
    end)
  end

  defp plan_row(plan, %{cells: cells, row: row, columns: columns}, properties_by_name) do
    with {:ok, parsed} <- Row.parse(cells, columns),
         {:ok, property} <- find_property(properties_by_name, parsed.property_name),
         {:ok, unit} <- find_unit(property, parsed.label),
         :ok <- check_label_free(plan.taken_labels, property, parsed.label),
         :ok <- check_unit(unit, parsed) do
      add_to_plan(plan, %{row: row, property: property, unit: unit, parsed: parsed})
    else
      {:error, code} -> %{plan | errors: [row_error(row, code) | plan.errors]}
    end
  end

  defp find_property(properties_by_name, name) do
    case Map.get(properties_by_name, comparable(name), []) do
      [%Property{} = property] -> {:ok, property}
      [] -> {:error, :property_not_found}
      _several -> {:error, :ambiguous_property}
    end
  end

  defp find_unit(%Property{}, nil), do: {:ok, nil}

  defp find_unit(%Property{units: units}, label) do
    {:ok, Enum.find(units, &(is_binary(&1.label) and comparable(&1.label) == comparable(label)))}
  end

  defp check_label_free(_taken_labels, _property, nil), do: :ok

  defp check_label_free(taken_labels, %Property{id: property_id}, label) do
    if MapSet.member?(taken_labels, {property_id, comparable(label)}),
      do: {:error, :duplicate_unit},
      else: :ok
  end

  defp check_unit(unit, parsed) do
    unit
    |> unit_changeset(parsed)
    |> case do
      %Ecto.Changeset{valid?: true} ->
        :ok

      %Ecto.Changeset{errors: [{field, _error} | _errors]} ->
        {:error, Row.unit_error_code(field)}
    end
  end

  defp unit_changeset(nil, parsed),
    do: Properties.change_unit(%Unit{}, Map.put(parsed.unit_attrs, :label, parsed.label))

  defp unit_changeset(%Unit{} = unit, parsed), do: Properties.change_unit(unit, parsed.unit_attrs)

  defp add_to_plan(plan, %{row: row, property: property, unit: unit, parsed: parsed}) do
    item = %{
      row: row,
      property_id: property.id,
      property_name: property.name,
      unit_id: unit && unit.id,
      label: parsed.label,
      unit_attrs: parsed.unit_attrs,
      base_rent: parsed.base_rent
    }

    plan = take_label(plan, property, parsed.label)

    if unit,
      do: %{plan | to_change: [item | plan.to_change]},
      else: %{plan | to_add: [item | plan.to_add]}
  end

  defp take_label(plan, _property, nil), do: plan

  defp take_label(plan, %Property{id: property_id}, label),
    do: %{plan | taken_labels: MapSet.put(plan.taken_labels, {property_id, comparable(label)})}

  defp apply_plan(scope, plan) do
    (plan.to_add ++ plan.to_change)
    |> Enum.sort_by(& &1.row)
    |> Enum.group_by(& &1.property_id)
    |> Enum.sort_by(fn {_property_id, [first | _items]} -> first.row end)
    |> Enum.reduce_while({:ok, %{added: 0, changed: 0}}, fn {property_id, items}, {:ok, totals} ->
      case Properties.import_units(scope, property_id, unit_changes(items)) do
        {:ok, counts} ->
          {:cont,
           {:ok, %{added: totals.added + counts.added, changed: totals.changed + counts.changed}}}

        {:error, reason} ->
          {:halt, {:error, reason}}
      end
    end)
  end

  defp unit_changes(items) do
    {updates, additions} = Enum.split_with(items, & &1.unit_id)

    %{
      additions: Enum.map(additions, &Map.put(&1.unit_attrs, :label, &1.label)),
      updates: Enum.map(updates, &%{unit_id: &1.unit_id, attrs: &1.unit_attrs}),
      base_rent: items |> Enum.map(& &1.base_rent) |> Enum.reject(&is_nil/1) |> List.last()
    }
  end

  defp record_import(owner_id, source, %{added: added, changed: changed, errors: errors}) do
    %{
      owner_id: owner_id,
      source: source.kind,
      filename: Map.get(source, :filename),
      added_count: added,
      changed_count: changed,
      error_count: length(errors)
    }
    |> Import.create_changeset()
    |> Repo.insert()
  end

  defp row_error(row, code),
    do: %{row: row, code: code, message: Keyword.fetch!(@row_error_messages, code)}

  defp summary(plan) do
    %{add: length(plan.to_add), change: length(plan.to_change), errors: length(plan.errors)}
  end

  defp missing_columns_message(missing_fields) do
    "Wskaż kolumny: #{Enum.map_join(missing_fields, ", ", &Columns.label/1)}."
  end

  defp comparable(text) do
    text
    |> String.trim()
    |> String.downcase()
  end
end
