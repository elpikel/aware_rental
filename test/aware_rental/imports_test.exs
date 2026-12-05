defmodule AwareRental.ImportsTest do
  use AwareRental.DataCase, async: false

  alias AwareRental.Accounts.Scope
  alias AwareRental.AccountsFixtures
  alias AwareRental.Imports
  alias AwareRental.Imports.Columns
  alias AwareRental.Imports.Import
  alias AwareRental.Properties
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.PropertiesFixtures
  alias AwareRental.Repo
  alias AwareRental.XlsxFixtures

  @file_source %{kind: :file, filename: "oferty.csv"}

  @tag :tmp_dir
  test "a file is read as xlsx when it is a zip and as CSV otherwise, whatever its name", %{
    tmp_dir: tmp_dir
  } do
    xlsx = XlsxFixtures.rows_xlsx_binary([["Nieruchomość", "Moduł"], ["Park", "A1"]])

    assert tmp_dir |> XlsxFixtures.write_file("oferty.csv", xlsx) |> Imports.read_file() ==
             {:ok, [["Nieruchomość", "Moduł"], ["Park", "A1"]]}

    assert tmp_dir
           |> XlsxFixtures.write_file("oferty.xlsx", "Nieruchomość;Moduł\nPark;A1\n")
           |> Imports.read_file() == {:ok, [["Nieruchomość", "Moduł"], ["Park", "A1"]]}

    assert tmp_dir |> XlsxFixtures.write_file("zip.csv", "PK\x03\x04junk") |> Imports.read_file() ==
             {:error, "Plik nie jest prawidłowym plikiem .xlsx."}

    assert Imports.read_file(Path.join(tmp_dir, "missing.csv")) ==
             {:error, "Nie udało się odczytać pliku."}
  end

  @tag :tmp_dir
  test "a file that needs more memory than the configured reader heap is refused", %{
    tmp_dir: tmp_dir
  } do
    path = many_rows_csv(tmp_dir)
    put_reader_config(reader_max_heap_bytes: 64 * 1024)

    assert Imports.read_file(path) ==
             {:error, "Plik jest za duży albo zbyt złożony, żeby go wczytać."}

    refute_received _any_message
  end

  @tag :tmp_dir
  test "a file that takes longer than the configured reader time is refused and the reader stopped",
       %{tmp_dir: tmp_dir} do
    path = many_rows_csv(tmp_dir)
    put_reader_config(reader_timeout_ms: 0)

    assert Imports.read_file(path) ==
             {:error, "Plik jest za duży albo zbyt złożony, żeby go wczytać."}

    refute_received _any_message
  end

  @tag :tmp_dir
  test "a reader whose caller has gone away is still stopped at the configured reader time",
       %{tmp_dir: tmp_dir} do
    header = Enum.map(1..40, &"Kolumna #{&1}")
    rows = for _row <- 1..1_000, do: Enum.map(1..40, &(&1 * 1.5))

    path =
      XlsxFixtures.write_file(
        tmp_dir,
        "oferty.xlsx",
        XlsxFixtures.rows_xlsx_binary([header | rows])
      )

    put_reader_config(reader_timeout_ms: 50)
    test_process = self()
    caller = spawn(fn -> send(test_process, {:read, Imports.read_file(path)}) end)
    reader = started_reader()
    reader_monitor = Process.monitor(reader)
    Process.exit(caller, :kill)

    assert_receive {:DOWN, ^reader_monitor, :process, ^reader, :killed}, 1_000
    refute_received {:read, _result}
  end

  @tag :tmp_dir
  test "within the configured limits the same file is read", %{tmp_dir: tmp_dir} do
    path = many_rows_csv(tmp_dir)

    assert {:ok, [["a", "b"] | rows]} = Imports.read_file(path)
    assert length(rows) == 4_000
    refute_received _any_message
  end

  @tag :tmp_dir
  test "while four files are being read a fifth is refused until one of them finishes", %{
    tmp_dir: tmp_dir
  } do
    path = XlsxFixtures.write_file(tmp_dir, "oferty.csv", "a,b\nPark,1200\n")

    readers =
      for _reader <- 1..4 do
        {:ok, reader} =
          Task.Supervisor.start_child(AwareRental.Imports.ReaderSupervisor, fn ->
            receive do
              :finish -> :ok
            end
          end)

        reader
      end

    assert Imports.read_file(path) ==
             {:error, "Trwa wczytywanie innych plików. Spróbuj ponownie za chwilę."}

    :ok = Task.Supervisor.terminate_child(AwareRental.Imports.ReaderSupervisor, hd(readers))

    assert Imports.read_file(path) == {:ok, [["a", "b"], ["Park", "1200"]]}

    for reader <- tl(readers) do
      :ok = Task.Supervisor.terminate_child(AwareRental.Imports.ReaderSupervisor, reader)
    end
  end

  @tag :tmp_dir
  test "a hostile CSV of separators gets its column error within the reader's memory", %{
    tmp_dir: tmp_dir
  } do
    path = XlsxFixtures.write_file(tmp_dir, "przecinki.csv", String.duplicate(",", 10_000_000))

    assert Imports.read_file(path) == {:error, "Plik ma więcej niż 40\u00A0kolumn."}
  end

  test "a preview sorts rows into Units to add and Units to change and writes nothing" do
    %{scope: scope, owner: owner} = owner_with_scope()
    park = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Łódź"})
    a1 = PropertiesFixtures.unit_fixture(%{property: park, label: "A1", area_m2: 1_000})
    other_owner = PropertiesFixtures.owner_fixture()
    PropertiesFixtures.property_fixture(%{owner: other_owner, name: "Park Łódź"})

    preview =
      Imports.preview(
        scope,
        [
          ["Park Łódź", "A1", "1200", "Wynajęte", "Firma", "03.2029", ""],
          ["Park Łódź", "A2", "2 380", "Dostępne", "", "", "4,50"]
        ],
        mapping()
      )

    assert preview == %{
             to_add: [
               %{
                 row: 3,
                 property_id: park.id,
                 property_name: "Park Łódź",
                 unit_id: nil,
                 label: "A2",
                 unit_attrs: %{
                   area_m2: 2_380,
                   status: :available,
                   tenant_name: nil,
                   lease_end: nil
                 },
                 base_rent: Decimal.new("4.50")
               }
             ],
             to_change: [
               %{
                 row: 2,
                 property_id: park.id,
                 property_name: "Park Łódź",
                 unit_id: a1.id,
                 label: "A1",
                 unit_attrs: %{
                   area_m2: 1_200,
                   status: :leased,
                   tenant_name: "Firma",
                   lease_end: ~D[2029-03-01]
                 },
                 base_rent: nil
               }
             ],
             errors: [],
             unlabelled_additions?: false,
             summary: %{add: 1, change: 1, errors: 0}
           }

    assert unit_rows(park) == [%{label: "A1", area_m2: 1_000, status: :available, position: 0}]
    assert Repo.aggregate(Import, :count) == 0
  end

  test "Property names and Unit labels match ignoring case and spaces, drafts included" do
    %{scope: scope, owner: owner} = owner_with_scope()
    draft = PropertiesFixtures.draft_property_fixture(%{owner: owner, name: "Park Szkic"})
    {:ok, _draft} = Properties.update_property(scope, draft.id, %{"total_area_m2" => "9000"})
    unit = PropertiesFixtures.unit_fixture(%{property: draft, label: "Hala B"})

    preview =
      Imports.preview(
        scope,
        [["  park SZKIC ", "hala b ", "500", "Dostępne", "", "", ""]],
        mapping()
      )

    assert [%{property_id: property_id, unit_id: unit_id, row: 2}] = preview.to_change
    assert property_id == draft.id
    assert unit_id == unit.id
  end

  test "a row without a Unit label always adds a Unit and the preview says so" do
    %{scope: scope, owner: owner} = owner_with_scope()
    park = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})
    PropertiesFixtures.unit_fixture(%{property: park})

    preview =
      Imports.preview(
        scope,
        [
          ["Park", "", "500", "Dostępne", "", "", ""],
          ["Park", "", "500", "Dostępne", "", "", ""]
        ],
        mapping()
      )

    assert Enum.map(preview.to_add, & &1.row) == [2, 3]
    assert preview.unlabelled_additions?
    assert preview.summary == %{add: 2, change: 0, errors: 0}
  end

  test "row numbers are the file's rows, the header being row 1, with blank rows skipped" do
    %{scope: scope, owner: owner} = owner_with_scope()
    PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})

    preview =
      Imports.preview(
        scope,
        [
          ["", "", "", "", "", "", ""],
          [" "],
          ["Park", "B1", "100", "Dostępne"],
          ["Park", "B2", "", "Dostępne"]
        ],
        mapping()
      )

    assert Enum.map(preview.to_add, & &1.row) == [4]
    assert preview.errors == [%{row: 5, code: :missing_area, message: "brak powierzchni modułu."}]
  end

  test "rows with a missing or invalid value are listed as errors with their row number" do
    %{scope: scope, owner: owner} = owner_with_scope()
    PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})

    preview =
      Imports.preview(
        scope,
        [
          ["", "A1", "100", "Dostępne", "", "", ""],
          ["Park", "A2", "", "Dostępne", "", "", ""],
          ["Park", "A3", "sto", "Dostępne", "", "", ""],
          ["Park", "A4", "100", "", "", "", ""],
          ["Park", "A5", "100", "Sprzedane", "", "", ""],
          ["Park", "A6", "100", "Wynajęte", "", "2029", ""],
          ["Park", "A7", "100", "Wynajęte", "", "marzec", ""],
          ["Park", "A8", "100", "Dostępne", "", "", "4,555"],
          ["Park", String.duplicate("x", 41), "100", "Dostępne", "", "", ""],
          ["Park", "A10", "100", "Wynajęte", "Firma\u0007", "", ""],
          ["Park", "A11", "10000001", "Dostępne", "", "", ""]
        ],
        mapping()
      )

    assert preview.errors == [
             %{row: 2, code: :missing_property, message: "brak nazwy nieruchomości."},
             %{row: 3, code: :missing_area, message: "brak powierzchni modułu."},
             %{row: 4, code: :invalid_area, message: "nieprawidłowa powierzchnia modułu."},
             %{row: 5, code: :missing_status, message: "brak statusu modułu."},
             %{row: 6, code: :unknown_status, message: "nieznany status modułu."},
             %{
               row: 7,
               code: :invalid_lease_end,
               message: "nieprawidłowy koniec umowy (podaj miesiąc i rok, np. 03.2029)."
             },
             %{
               row: 8,
               code: :invalid_lease_end,
               message: "nieprawidłowy koniec umowy (podaj miesiąc i rok, np. 03.2029)."
             },
             %{row: 9, code: :invalid_rent, message: "nieprawidłowy czynsz bazowy."},
             %{row: 10, code: :invalid_label, message: "nieprawidłowe oznaczenie modułu."},
             %{row: 11, code: :invalid_tenant, message: "nieprawidłowa nazwa najemcy."},
             %{row: 12, code: :invalid_area, message: "nieprawidłowa powierzchnia modułu."}
           ]

    assert preview.to_add == []
    assert preview.summary == %{add: 0, change: 0, errors: 11}
  end

  test "a Property name another Owner uses, or none uses, is not found, and never revealed" do
    %{scope: scope} = owner_with_scope()
    other_owner = PropertiesFixtures.owner_fixture()
    PropertiesFixtures.property_fixture(%{owner: other_owner, name: "Obcy Park"})

    preview =
      Imports.preview(
        scope,
        [
          ["Obcy Park", "A1", "100", "Dostępne", "", "", ""],
          ["Nieznany", "A1", "100", "Dostępne", "", "", ""]
        ],
        mapping()
      )

    assert preview.errors == [
             %{
               row: 2,
               code: :property_not_found,
               message: "nie znaleziono nieruchomości o tej nazwie."
             },
             %{
               row: 3,
               code: :property_not_found,
               message: "nie znaleziono nieruchomości o tej nazwie."
             }
           ]
  end

  test "a name shared by two of the Owner's Properties is an error" do
    %{scope: scope, owner: owner} = owner_with_scope()
    PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})
    PropertiesFixtures.draft_property_fixture(%{owner: owner, name: "park"})

    preview = Imports.preview(scope, [["Park", "A1", "100", "Dostępne"]], mapping())

    assert preview.errors == [
             %{
               row: 2,
               code: :ambiguous_property,
               message: "kilka Twoich nieruchomości ma tę nazwę."
             }
           ]
  end

  test "a later row for the same Property and Unit label in one file is an error" do
    %{scope: scope, owner: owner} = owner_with_scope()
    PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "Park 2"})

    preview =
      Imports.preview(
        scope,
        [
          ["Park", "A1", "100", "Dostępne"],
          ["Park 2", "A1", "100", "Dostępne"],
          ["park", " a1", "200", "Wynajęte"]
        ],
        mapping()
      )

    assert Enum.map(preview.to_add, & &1.row) == [2, 3]

    assert preview.errors == [
             %{row: 4, code: :duplicate_unit, message: "zduplikowany moduł w pliku."}
           ]
  end

  test "a mapping without a required field gives one error and no rows" do
    %{scope: scope, owner: owner} = owner_with_scope()
    PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})

    preview =
      Imports.preview(scope, [["Park", "A1", "100", "Dostępne"]], %{
        0 => :property,
        1 => :unit_label
      })

    assert preview == %{
             to_add: [],
             to_change: [],
             errors: [
               %{
                 row: nil,
                 code: :missing_columns,
                 message: "Wskaż kolumny: Powierzchnia m2, Status."
               }
             ],
             unlabelled_additions?: false,
             summary: %{add: 0, change: 0, errors: 1}
           }
  end

  test "applying adds new Units after the existing ones, updates labelled Units and sets the rent" do
    %{scope: scope, owner: owner} = owner_with_scope()

    park =
      PropertiesFixtures.property_fixture(%{owner: owner, name: "Park", total_area_m2: 50_000})

    PropertiesFixtures.unit_fixture(%{property: park, label: "A1", area_m2: 1_000})

    PropertiesFixtures.unit_fixture(%{
      property: park,
      label: "A2",
      area_m2: 2_000,
      tenant_name: "Stary"
    })

    other_owner = PropertiesFixtures.owner_fixture()
    foreign = PropertiesFixtures.property_fixture(%{owner: other_owner, name: "Park"})

    foreign_unit =
      PropertiesFixtures.unit_fixture(%{property: foreign, label: "A1", area_m2: 700})

    assert {:ok,
            %{
              added: 2,
              changed: 1,
              errors: [%{row: 5, code: :missing_area, message: "brak powierzchni modułu."}],
              import: %Import{} = import
            }} =
             Imports.apply(
               scope,
               [
                 ["Park", "a2", "2500", "Wynajęte", "Nowy Najemca", "2029-03", "4,50"],
                 ["Park", "B1", "3000", "Dostępne", "", "", ""],
                 ["Park", "", "1500", "Dostępne", "", "", "5,10"],
                 ["Park", "B2", "", "Dostępne", "", "", "9"]
               ],
               mapping(),
               @file_source
             )

    assert unit_rows(park) == [
             %{label: "A1", area_m2: 1_000, status: :available, position: 0},
             %{label: "A2", area_m2: 2_500, status: :leased, position: 0},
             %{label: "B1", area_m2: 3_000, status: :available, position: 1},
             %{label: nil, area_m2: 1_500, status: :available, position: 2}
           ]

    assert %Unit{tenant_name: "Nowy Najemca", lease_end: ~D[2029-03-01]} =
             Repo.get_by!(Unit, property_id: park.id, label: "A2")

    updated = Repo.reload!(park)
    assert Decimal.equal?(updated.base_rent_eur_m2, "5.10")
    assert %Property{available_area_m2: 5_500, smallest_unit_m2: 1_000} = updated

    assert %Import{
             source: :file,
             filename: "oferty.csv",
             added_count: 2,
             changed_count: 1,
             error_count: 1
           } = Repo.reload!(import)

    assert import.owner_id == owner.id
    assert Repo.reload!(foreign_unit).area_m2 == 700
    assert Repo.reload!(foreign).base_rent_eur_m2 == nil
  end

  test "a change without a tenant or lease end column leaves them as they were" do
    %{scope: scope, owner: owner} = owner_with_scope()
    park = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})

    unit =
      PropertiesFixtures.unit_fixture(%{
        property: park,
        label: "A1",
        status: :leased,
        tenant_name: "Firma",
        lease_end: ~D[2028-01-01]
      })

    assert {:ok, %{added: 0, changed: 1}} =
             Imports.apply(
               scope,
               [["Park", "A1", "1800", "Wynajęte"]],
               %{0 => :property, 1 => :unit_label, 2 => :area_m2, 3 => :status},
               @file_source
             )

    assert %Unit{area_m2: 1_800, tenant_name: "Firma", lease_end: ~D[2028-01-01]} =
             Repo.reload!(unit)
  end

  test "after an import each touched Property's available area and smallest Unit follow its Units" do
    %{scope: scope, owner: owner} = owner_with_scope()

    first =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        name: "Pierwszy",
        available_area_m2: 3_000,
        smallest_unit_m2: 3_000
      })

    second =
      PropertiesFixtures.property_fixture(%{owner: owner, name: "Drugi", available_area_m2: 900})

    untouched =
      PropertiesFixtures.property_fixture(%{owner: owner, name: "Inny", available_area_m2: 777})

    {:ok, _result} =
      Imports.apply(
        scope,
        [
          ["Pierwszy", "A", "2000", "Dostępne"],
          ["Pierwszy", "B", "800", "Dostępne"],
          ["Pierwszy", "C", "5000", "Wynajęte"],
          ["Drugi", "X", "4000", "W negocjacjach"]
        ],
        mapping(),
        @file_source
      )

    assert %Property{available_area_m2: 2_800, smallest_unit_m2: 800} = Repo.reload!(first)
    assert %Property{available_area_m2: 0, smallest_unit_m2: nil} = Repo.reload!(second)
    assert %Property{available_area_m2: 777} = Repo.reload!(untouched)
  end

  test "applying a file whose every row is an error writes nothing and records no import" do
    %{scope: scope, owner: owner} = owner_with_scope()
    park = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})

    assert Imports.apply(
             scope,
             [
               ["Nieznany", "A1", "100", "Dostępne"],
               ["Park", "A2", "", "Dostępne"]
             ],
             mapping(),
             @file_source
           ) ==
             {:ok,
              %{
                added: 0,
                changed: 0,
                errors: [
                  %{
                    row: 2,
                    code: :property_not_found,
                    message: "nie znaleziono nieruchomości o tej nazwie."
                  },
                  %{row: 3, code: :missing_area, message: "brak powierzchni modułu."}
                ],
                import: nil
              }}

    assert unit_rows(park) == []
    assert Imports.list_imports(scope) == []
  end

  test "applying works out the rows again against the Units as they are now" do
    %{scope: scope, owner: owner} = owner_with_scope()
    park = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})
    rows = [["Park", "A1", "1500", "Wynajęte"]]

    assert %{summary: %{add: 1, change: 0}} = Imports.preview(scope, rows, mapping())

    unit = PropertiesFixtures.unit_fixture(%{property: park, label: "A1", area_m2: 1_000})

    assert {:ok, %{added: 0, changed: 1}} = Imports.apply(scope, rows, mapping(), @file_source)
    assert %Unit{area_m2: 1_500, status: :leased} = Repo.reload!(unit)
    assert length(unit_rows(park)) == 1
  end

  test "units from the API are applied for the Owner of an API scope and recorded as an API import" do
    owner = PropertiesFixtures.owner_fixture()
    park = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})
    a1 = PropertiesFixtures.unit_fixture(%{property: park, label: "A1", area_m2: 1_000})

    assert {:ok, %{added: 1, changed: 1, errors: [], import: import}} =
             Imports.apply_units(Scope.for_owner(owner), [
               %{"property" => "Park", "unit" => "A1", "area_m2" => 1_200, "status" => "leased"},
               %{
                 "property" => " park ",
                 "unit" => "B1",
                 "area_m2" => "800",
                 "status" => "Dostępne"
               }
             ])

    assert %Import{source: :api, filename: nil, added_count: 1, changed_count: 1} = import
    assert %Unit{area_m2: 1_200, status: :leased} = Repo.reload!(a1)

    assert unit_rows(park) == [
             %{label: "A1", area_m2: 1_200, status: :leased, position: 0},
             %{label: "B1", area_m2: 800, status: :available, position: 1}
           ]
  end

  test "an API unit leaves the tenant and lease end alone when it leaves the field out, and clears them when null" do
    owner = PropertiesFixtures.owner_fixture()
    park = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})

    a1 =
      PropertiesFixtures.unit_fixture(%{
        property: park,
        label: "A1",
        area_m2: 1_000,
        status: :leased,
        tenant_name: "Firma",
        lease_end: ~D[2029-03-01]
      })

    scope = Scope.for_owner(owner)

    assert {:ok, %{changed: 1}} =
             Imports.apply_units(scope, [
               %{"property" => "Park", "unit" => "A1", "area_m2" => 1_100, "status" => "leased"}
             ])

    assert %Unit{area_m2: 1_100, tenant_name: "Firma", lease_end: ~D[2029-03-01]} =
             Repo.reload!(a1)

    assert {:ok, %{changed: 1}} =
             Imports.apply_units(scope, [
               %{
                 "property" => "Park",
                 "unit" => "A1",
                 "area_m2" => 1_100,
                 "status" => "available",
                 "tenant" => nil,
                 "lease_end" => nil,
                 "base_rent" => 4.5
               }
             ])

    assert %Unit{tenant_name: nil, lease_end: nil, status: :available} = Repo.reload!(a1)
    assert %Property{base_rent_eur_m2: rent} = Repo.reload!(park)
    assert Decimal.equal?(rent, Decimal.new("4.5"))
  end

  test "API units with values that are not text or numbers are row errors numbered from 0" do
    owner = PropertiesFixtures.owner_fixture()
    park = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})
    valid = %{"property" => "Park", "area_m2" => 100, "status" => "available"}

    assert {:ok, %{added: 0, changed: 0, errors: errors, import: nil}} =
             Imports.apply_units(Scope.for_owner(owner), [
               Map.put(valid, "property", %{"name" => "Park"}),
               Map.put(valid, "unit", ["A1"]),
               Map.put(valid, "area_m2", true),
               Map.put(valid, "status", %{}),
               Map.put(valid, "tenant", false),
               Map.put(valid, "lease_end", [2029, 3]),
               Map.put(valid, "base_rent", %{"eur" => 4}),
               "not an object",
               %{},
               Map.put(valid, "area_m2", 1.5e300)
             ])

    assert Enum.map(errors, &{&1.row, &1.code}) == [
             {0, :invalid_property},
             {1, :invalid_label},
             {2, :invalid_area},
             {3, :unknown_status},
             {4, :invalid_tenant},
             {5, :invalid_lease_end},
             {6, :invalid_rent},
             {7, :invalid_unit},
             {8, :missing_property},
             {9, :invalid_area}
           ]

    assert unit_rows(park) == []
  end

  test "an API lease end sent as a JSON number is a row error while text dates in four formats are read" do
    owner = PropertiesFixtures.owner_fixture()
    park = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})
    valid = %{"property" => "Park", "area_m2" => 100, "status" => "available"}

    assert {:ok, %{added: 4, changed: 0, errors: errors}} =
             Imports.apply_units(Scope.for_owner(owner), [
               Map.merge(valid, %{"unit" => "A1", "lease_end" => 46_000}),
               Map.merge(valid, %{"unit" => "A2", "lease_end" => 46_000.5}),
               Map.merge(valid, %{"unit" => "A3", "lease_end" => "2029-03"}),
               Map.merge(valid, %{"unit" => "A4", "lease_end" => "03.2029"}),
               Map.merge(valid, %{"unit" => "A5", "lease_end" => "2029-03-15"}),
               Map.merge(valid, %{"unit" => "A6", "lease_end" => "15.03.2029"})
             ])

    assert Enum.map(errors, &{&1.row, &1.code}) == [
             {0, :invalid_lease_end},
             {1, :invalid_lease_end}
           ]

    assert unit_lease_ends(park.id) == [
             %{label: "A3", lease_end: ~D[2029-03-01]},
             %{label: "A4", lease_end: ~D[2029-03-01]},
             %{label: "A5", lease_end: ~D[2029-03-01]},
             %{label: "A6", lease_end: ~D[2029-03-01]}
           ]
  end

  @tag :tmp_dir
  test "a lease end of digits alone is refused from a CSV file and the API, and read as a date only from an xlsx cell with a date format",
       %{tmp_dir: tmp_dir} do
    %{scope: scope, owner: owner} = owner_with_scope()
    PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})
    header = Columns.template_header()

    {:ok, [_header | csv_rows]} =
      tmp_dir
      |> XlsxFixtures.write_file(
        "oferty.csv",
        Enum.join(header, ";") <>
          "\nPark;A1;100;Wynajęte;Firma;46000;\nPark;A2;100;Wynajęte;Firma;2029;\n"
      )
      |> Imports.read_file()

    assert Enum.map(Imports.preview(scope, csv_rows, mapping()).errors, &{&1.row, &1.code}) == [
             {2, :invalid_lease_end},
             {3, :invalid_lease_end}
           ]

    xlsx_rows_xml =
      header
      |> Enum.with_index()
      |> Enum.map_join(fn {label, column} ->
        ~s(<c r="#{<<?A + column>>}1" t="inlineStr"><is><t>#{label}</t></is></c>)
      end)
      |> then(&~s(<row r="1">#{&1}</row>))
      |> Kernel.<>(xlsx_unit_row(2, ~s(<c r="F2" s="1"><v>47192</v></c>)))
      |> Kernel.<>(xlsx_unit_row(3, ~s(<c r="F3" s="0"><v>47192</v></c>)))

    {:ok, [_header | xlsx_rows]} =
      tmp_dir
      |> XlsxFixtures.write_file(
        "oferty.xlsx",
        xlsx_rows_xml
        |> XlsxFixtures.sheet_xml()
        |> XlsxFixtures.workbook_entries()
        |> Map.put(
          "xl/styles.xml",
          XlsxFixtures.styles_xml(%{cell_formats: [0, 14], custom_formats: %{}})
        )
        |> XlsxFixtures.xlsx_binary()
      )
      |> Imports.read_file()

    xlsx_preview = Imports.preview(scope, xlsx_rows, mapping())

    assert Enum.map(xlsx_preview.to_add, &{&1.label, &1.unit_attrs.lease_end}) == [
             {"A1", ~D[2029-03-01]}
           ]

    assert Enum.map(xlsx_preview.errors, &{&1.row, &1.code}) == [{3, :invalid_lease_end}]

    valid = %{"property" => "Park", "area_m2" => 100, "status" => "leased", "tenant" => "Firma"}

    assert {:ok, %{added: 0, errors: api_errors}} =
             Imports.apply_units(Scope.for_owner(owner), [
               Map.merge(valid, %{"unit" => "A1", "lease_end" => "46000"}),
               Map.merge(valid, %{"unit" => "A2", "lease_end" => "2029"})
             ])

    assert Enum.map(api_errors, &{&1.row, &1.code}) == [
             {0, :invalid_lease_end},
             {1, :invalid_lease_end}
           ]
  end

  test "the recorded file name is the base name without control characters, at most 160 long" do
    %{scope: scope, owner: owner} = owner_with_scope()
    PropertiesFixtures.property_fixture(%{owner: owner, name: "Park"})

    for {filename, recorded} <- [
          {"C:\\Users\\anna\\oferty\u0007.xlsx", "oferty.xlsx"},
          {"../../etc/passwd", "passwd"},
          {" \u0000 ", nil},
          {String.duplicate("ą", 200) <> ".csv", String.duplicate("ą", 160)},
          {String.duplicate("a\u0328", 200) <> ".csv", String.duplicate("ą", 160)},
          {"bad\xFFname.csv", "bad\uFFFDname.csv"}
        ] do
      {:ok, %{import: import}} =
        Imports.apply(
          scope,
          [["Park", "", "100", "Dostępne"]],
          mapping(),
          %{kind: :file, filename: filename}
        )

      assert import.filename == recorded
    end
  end

  test "the import history lists only the Owner's own imports, newest first, at most 50" do
    %{scope: scope, owner: owner} = owner_with_scope()
    other_owner = PropertiesFixtures.owner_fixture()
    insert_import(%{owner_id: other_owner.id, inserted_at: ~U[2026-12-04 10:00:00Z]})
    older = insert_import(%{owner_id: owner.id, inserted_at: ~U[2026-12-01 10:00:00Z]})
    newer = insert_import(%{owner_id: owner.id, inserted_at: ~U[2026-12-03 10:00:00Z]})

    assert Enum.map(Imports.list_imports(scope), & &1.id) == [newer.id, older.id]

    for day <- 1..55 do
      insert_import(%{
        owner_id: owner.id,
        inserted_at: DateTime.add(~U[2026-10-01 10:00:00Z], day, :day)
      })
    end

    imports = Imports.list_imports(scope)

    assert length(imports) == 50
    assert hd(imports).id == newer.id
  end

  defp owner_with_scope do
    owner = PropertiesFixtures.owner_fixture()
    %{owner: owner, scope: AccountsFixtures.scope_fixture(%{owner: owner})}
  end

  defp mapping, do: Columns.guess_mapping(Columns.template_header())

  defp insert_import(%{owner_id: owner_id, inserted_at: inserted_at}) do
    %{owner_id: owner_id, source: :file, filename: "plik.csv"}
    |> Import.create_changeset()
    |> Ecto.Changeset.put_change(:inserted_at, inserted_at)
    |> Repo.insert!()
  end

  defp unit_rows(%Property{id: property_id}) do
    Unit
    |> from(as: :unit)
    |> where([unit: unit], unit.property_id == ^property_id)
    |> order_by([unit: unit], asc: unit.position, asc: unit.id)
    |> select([unit: unit], %{
      label: unit.label,
      area_m2: unit.area_m2,
      status: unit.status,
      position: unit.position
    })
    |> Repo.all()
  end

  defp unit_lease_ends(property_id) do
    Unit
    |> from(as: :unit)
    |> where([unit: unit], unit.property_id == ^property_id)
    |> order_by([unit: unit], asc: unit.label)
    |> select([unit: unit], %{label: unit.label, lease_end: unit.lease_end})
    |> Repo.all()
  end

  defp many_rows_csv(tmp_dir) do
    XlsxFixtures.write_file(
      tmp_dir,
      "oferty.csv",
      "a,b\n" <> String.duplicate("Park Łódź,1200\n", 4_000)
    )
  end

  defp xlsx_unit_row(row, lease_end_cell) do
    cells =
      ["Park", "A#{row - 1}", "100", "Wynajęte", "Firma"]
      |> Enum.with_index()
      |> Enum.map_join(fn {text, column} ->
        ~s(<c r="#{<<?A + column>>}#{row}" t="inlineStr"><is><t>#{text}</t></is></c>)
      end)

    ~s(<row r="#{row}">#{cells}#{lease_end_cell}</row>)
  end

  defp started_reader do
    case Task.Supervisor.children(AwareRental.Imports.ReaderSupervisor) do
      [reader] -> reader
      [] -> started_reader()
    end
  end

  defp put_reader_config(overrides) do
    original = Application.fetch_env!(:aware_rental, Imports)
    on_exit(fn -> Application.put_env(:aware_rental, Imports, original) end)
    Application.put_env(:aware_rental, Imports, Keyword.merge(original, overrides))
  end
end
