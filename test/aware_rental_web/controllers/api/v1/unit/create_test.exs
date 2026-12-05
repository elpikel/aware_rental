defmodule AwareRentalWeb.Controllers.Api.V1.Unit.CreateTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import AwareRental.PropertiesFixtures

  alias AwareRental.Accounts.Scope
  alias AwareRental.ApiKeys
  alias AwareRental.Imports
  alias AwareRental.Imports.Import
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.Repo

  @unauthorized %{
    "error" => %{"code" => "unauthorized", "message" => "Missing or invalid API key."}
  }
  @invalid_request %{
    "error" => %{
      "code" => "invalid_request",
      "message" => "Send a JSON object with a \"units\" list of 1 to 5000 units."
    }
  }

  test "a valid key adds and updates the Owner's Units and answers with the counts", %{conn: conn} do
    owner = owner_fixture()
    park = property_fixture(%{owner: owner, name: "Park Łódź"})
    a1 = unit_fixture(%{property: park, label: "A1", area_m2: 1_000, status: :available})
    token = token_for(owner)

    conn =
      post_units(conn, token, %{
        "units" => [
          %{"property" => "Park Łódź", "unit" => "A1", "area_m2" => 1_200, "status" => "leased"},
          %{
            "property" => "Park Łódź",
            "unit" => "A2",
            "area_m2" => "2380",
            "status" => "available",
            "base_rent" => "4.50"
          },
          %{"property" => "Park Łódź", "unit" => "A3", "area_m2" => 900, "status" => "unknown"}
        ]
      })

    assert json_response(conn, 200) == %{
             "added" => 1,
             "changed" => 1,
             "errors" => [
               %{"index" => 2, "code" => "unknown_status", "message" => "nieznany status modułu."}
             ]
           }

    assert %Unit{area_m2: 1_200, status: :leased} = Repo.reload!(a1)

    assert %Property{available_area_m2: 2_380, smallest_unit_m2: 2_380, base_rent_eur_m2: rent} =
             Repo.reload!(park)

    assert Decimal.equal?(rent, Decimal.new("4.50"))
  end

  test "a call that changed something is recorded in the import history as an API import", %{
    conn: conn
  } do
    owner = owner_fixture()
    property_fixture(%{owner: owner, name: "Park"})

    post_units(conn, token_for(owner), %{
      "units" => [
        %{"property" => "Park", "area_m2" => 500, "status" => "available"},
        %{"property" => "Nieznany", "area_m2" => 500, "status" => "available"}
      ]
    })

    assert [
             %Import{
               source: :api,
               filename: nil,
               added_count: 1,
               changed_count: 0,
               error_count: 1
             }
           ] =
             Imports.list_imports(Scope.for_owner(owner))
  end

  test "a call where every unit is an error records nothing", %{conn: conn} do
    owner = owner_fixture()

    conn =
      post_units(conn, token_for(owner), %{
        "units" => [%{"property" => "Nieznany", "area_m2" => 500, "status" => "available"}]
      })

    assert json_response(conn, 200) == %{
             "added" => 0,
             "changed" => 0,
             "errors" => [
               %{
                 "index" => 0,
                 "code" => "property_not_found",
                 "message" => "nie znaleziono nieruchomości o tej nazwie."
               }
             ]
           }

    assert Imports.list_imports(Scope.for_owner(owner)) == []
  end

  test "every row error comes back with its index, code and message", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, name: "Park"})

    conn =
      post_units(conn, token_for(owner), %{
        "units" => [
          %{"area_m2" => 100, "status" => "available"},
          %{"property" => "Park", "status" => "available"},
          %{"property" => "Park", "area_m2" => "-5", "status" => "available"},
          %{"property" => "Park", "area_m2" => 100},
          %{"property" => "Park", "area_m2" => 100, "status" => "available", "lease_end" => "x"},
          %{"property" => "Park", "area_m2" => 100, "status" => "available", "base_rent" => "x"},
          %{"property" => "Park", "unit" => "A1", "area_m2" => 100, "status" => "available"},
          %{"property" => "Park", "unit" => "a1", "area_m2" => 100, "status" => "available"}
        ]
      })

    assert json_response(conn, 200)["errors"] == [
             %{
               "index" => 0,
               "code" => "missing_property",
               "message" => "brak nazwy nieruchomości."
             },
             %{"index" => 1, "code" => "missing_area", "message" => "brak powierzchni modułu."},
             %{
               "index" => 2,
               "code" => "invalid_area",
               "message" => "nieprawidłowa powierzchnia modułu."
             },
             %{"index" => 3, "code" => "missing_status", "message" => "brak statusu modułu."},
             %{
               "index" => 4,
               "code" => "invalid_lease_end",
               "message" => "nieprawidłowy koniec umowy (podaj miesiąc i rok, np. 03.2029)."
             },
             %{
               "index" => 5,
               "code" => "invalid_rent",
               "message" => "nieprawidłowy czynsz bazowy."
             },
             %{
               "index" => 7,
               "code" => "duplicate_unit",
               "message" => "zduplikowany moduł w pliku."
             }
           ]
  end

  test "values that are objects, lists or booleans are row errors, never a crash", %{conn: conn} do
    owner = owner_fixture()
    park = property_fixture(%{owner: owner, name: "Park"})
    valid = %{"property" => "Park", "area_m2" => 100, "status" => "available"}

    conn =
      post_units(conn, token_for(owner), %{
        "units" => [
          Map.put(valid, "property", ["Park"]),
          Map.put(valid, "unit", %{"a" => 1}),
          Map.put(valid, "area_m2", false),
          Map.put(valid, "status", true),
          Map.put(valid, "tenant", %{}),
          Map.put(valid, "lease_end", []),
          Map.put(valid, "base_rent", [4.5]),
          [1, 2],
          nil
        ]
      })

    assert json_response(conn, 200)
           |> Map.fetch!("errors")
           |> Enum.map(&{&1["index"], &1["code"]}) ==
             [
               {0, "invalid_property"},
               {1, "invalid_label"},
               {2, "invalid_area"},
               {3, "unknown_status"},
               {4, "invalid_tenant"},
               {5, "invalid_lease_end"},
               {6, "invalid_rent"},
               {7, "invalid_unit"},
               {8, "invalid_unit"}
             ]

    assert Repo.reload!(park).smallest_unit_m2 == nil
  end

  test "a Property of another Owner with the same name is not found and never touched", %{
    conn: conn
  } do
    owner = owner_fixture()
    other_owner = owner_fixture()
    other_park = property_fixture(%{owner: other_owner, name: "Park Wspólny"})
    other_unit = unit_fixture(%{property: other_park, label: "A1", area_m2: 1_000})

    conn =
      post_units(conn, token_for(owner), %{
        "units" => [
          %{"property" => "Park Wspólny", "unit" => "A1", "area_m2" => 5, "status" => "leased"}
        ]
      })

    assert json_response(conn, 200) == %{
             "added" => 0,
             "changed" => 0,
             "errors" => [
               %{
                 "index" => 0,
                 "code" => "property_not_found",
                 "message" => "nie znaleziono nieruchomości o tej nazwie."
               }
             ]
           }

    assert %Unit{area_m2: 1_000, status: :available} = Repo.reload!(other_unit)
    assert Imports.list_imports(Scope.for_owner(other_owner)) == []
  end

  test "a missing, wrong, malformed or revoked key gets the same 401", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, name: "Park"})
    {:ok, %{token: revoked}} = ApiKeys.create_key(Scope.for_owner(owner))
    :ok = ApiKeys.revoke_key(Scope.for_owner(owner))

    body =
      Jason.encode!(%{"units" => [%{"property" => "Park", "area_m2" => 5, "status" => "leased"}]})

    unknown = "ar_" <> Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)

    for authorization <- [
          nil,
          "Bearer " <> revoked,
          "Bearer " <> unknown,
          "Basic " <> Base.encode64("user:pass"),
          "Bearer",
          "Bearer not-a-key"
        ] do
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> then(
          &if authorization, do: put_req_header(&1, "authorization", authorization), else: &1
        )
        |> post(~p"/api/v1/units", body)

      assert json_response(response, 401) == @unauthorized
      assert get_resp_header(response, "www-authenticate") == ["Bearer"]
    end

    assert Imports.list_imports(Scope.for_owner(owner)) == []
  end

  test "a signed-in browser session alone does not authenticate the API", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, name: "Park"})

    conn =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> put_req_header("content-type", "application/json")
      |> post(
        ~p"/api/v1/units",
        Jason.encode!(%{
          "units" => [%{"property" => "Park", "area_m2" => 5, "status" => "leased"}]
        })
      )

    assert json_response(conn, 401) == @unauthorized
  end

  test "no units, more than 5 000 units, units that are not a list or a body that is not an object get 422",
       %{conn: conn} do
    owner = owner_fixture()
    token = token_for(owner)
    unit = %{"property" => "Nieznany", "area_m2" => 5, "status" => "leased"}

    for body <- [
          %{"units" => []},
          %{"units" => List.duplicate(unit, 5_001)},
          %{"units" => unit},
          %{"units" => "Park"},
          %{},
          [unit]
        ] do
      assert conn |> post_units(token, body) |> json_response(422) == @invalid_request
    end

    assert conn
           |> post_units(token, %{"units" => List.duplicate(unit, 5_000)})
           |> json_response(200)
           |> Map.fetch!("errors")
           |> length() == 5_000
  end

  test "a body that is not JSON gets 415", %{conn: conn} do
    token = token_for(owner_fixture())

    conn =
      conn
      |> put_req_header("authorization", "Bearer " <> token)
      |> put_req_header("content-type", "text/plain")
      |> post(~p"/api/v1/units", "units=1")

    assert json_response(conn, 415) == %{
             "error" => %{
               "code" => "unsupported_media_type",
               "message" => "Send the body as application/json."
             }
           }
  end

  test "a body over 2 MB gets 413 in the API's error shape", %{conn: conn} do
    token = token_for(owner_fixture())
    body = Jason.encode!(%{"units" => [%{"tenant" => String.duplicate("x", 2 * 1024 * 1024)}]})

    assert {413, _headers, response} =
             assert_error_sent(413, fn ->
               conn
               |> put_req_header("authorization", "Bearer " <> token)
               |> put_req_header("content-type", "application/json")
               |> post(~p"/api/v1/units", body)
             end)

    assert Jason.decode!(response) == %{
             "error" => %{
               "code" => "request_entity_too_large",
               "message" => "Request Entity Too Large"
             }
           }
  end

  test "a request that does not accept JSON gets 406 not_acceptable in the API's error shape",
       %{conn: conn} do
    token = token_for(owner_fixture())

    assert {406, _headers, response} =
             assert_error_sent(406, fn ->
               conn
               |> put_req_header("accept", "text/html")
               |> put_req_header("authorization", "Bearer " <> token)
               |> put_req_header("content-type", "application/json")
               |> post(~p"/api/v1/units", Jason.encode!(%{"units" => []}))
             end)

    assert %{"error" => %{"code" => "not_acceptable"}} = Jason.decode!(response)
  end

  test "a lease end sent as a JSON number is refused as invalid_lease_end", %{conn: conn} do
    owner = owner_fixture()
    park = property_fixture(%{owner: owner, name: "Park"})

    conn =
      post_units(conn, token_for(owner), %{
        "units" => [
          %{
            "property" => "Park",
            "unit" => "A1",
            "area_m2" => 100,
            "status" => "leased",
            "lease_end" => 47_000
          }
        ]
      })

    assert json_response(conn, 200) == %{
             "added" => 0,
             "changed" => 0,
             "errors" => [
               %{
                 "index" => 0,
                 "code" => "invalid_lease_end",
                 "message" => "nieprawidłowy koniec umowy (podaj miesiąc i rok, np. 03.2029)."
               }
             ]
           }

    assert Repo.preload(park, :units, force: true).units == []
  end

  test "API answers tell search engines not to index them", %{conn: conn} do
    conn = post_units(conn, "nieprawidlowy", %{"units" => []})

    assert get_resp_header(conn, "x-robots-tag") == ["noindex"]
  end

  defp token_for(owner) do
    {:ok, %{token: token}} = ApiKeys.create_key(Scope.for_owner(owner))
    token
  end

  defp post_units(conn, token, body) do
    conn
    |> put_req_header("authorization", "Bearer " <> token)
    |> put_req_header("content-type", "application/json")
    |> post(~p"/api/v1/units", Jason.encode!(body))
  end
end
