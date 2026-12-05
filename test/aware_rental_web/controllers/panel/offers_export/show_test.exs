defmodule AwareRentalWeb.Controllers.Panel.OffersExport.ShowTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import AwareRental.PropertiesFixtures

  @header "Nieruchomość,Miejscowość,Województwo,Całkowita m²,Dostępne m²,Czynsz bazowy €/m²,Status\r\n"

  test "the export leaves out the Owner's drafts", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, name: "Park A", town: "Pruszków", base_rent_eur_m2: "4.5"})

    draft_property_fixture(%{
      owner: owner,
      name: "Szkic",
      town: "Opole",
      voivodeship: :opolskie,
      status: :available,
      total_area_m2: 5_000,
      latitude: 50.67,
      longitude: 17.92
    })

    conn = conn |> log_in_user(user_fixture(%{owner: owner})) |> get(~p"/panel/oferty.csv")

    assert response(conn, 200) ==
             "\uFEFF" <>
               @header <>
               "Park A,Pruszków,mazowieckie,12000,3000,\"4,50\",Dostępne od zaraz\r\n"
  end

  test "the export downloads only the signed-in Owner's offers as CSV, by name", %{conn: conn} do
    owner = owner_fixture()

    property_fixture(%{
      owner: owner,
      name: "Park Łódź",
      town: "Stryków",
      voivodeship: :lodzkie,
      total_area_m2: 46_751,
      available_area_m2: 2_380,
      base_rent_eur_m2: "4.5"
    })

    property_fixture(%{
      owner: owner,
      name: "Park Bydgoszcz",
      town: "Bydgoszcz",
      voivodeship: :kujawsko_pomorskie,
      status: :planned,
      total_area_m2: 240_000,
      available_area_m2: nil
    })

    other_owner = owner_fixture()
    property_fixture(%{owner: other_owner, name: "Obcy park"})
    user_fixture(%{owner: other_owner})

    conn = conn |> log_in_user(user_fixture(%{owner: owner})) |> get(~p"/panel/oferty.csv")

    assert response(conn, 200) ==
             "\uFEFF" <>
               @header <>
               "Park Bydgoszcz,Bydgoszcz,kujawsko-pomorskie,240000,,,Planowane\r\n" <>
               "Park Łódź,Stryków,łódzkie,46751,2380,\"4,50\",Dostępne od zaraz\r\n"

    assert get_resp_header(conn, "content-type") == ["text/csv; charset=utf-8"]

    assert get_resp_header(conn, "content-disposition") == [
             ~s(attachment; filename="oferty-#{Date.to_iso8601(Date.utc_today())}.csv")
           ]
  end

  test "the export honours the status filter and ignores an unknown one", %{conn: conn} do
    owner = owner_fixture()
    user = user_fixture(%{owner: owner})

    property_fixture(%{
      owner: owner,
      name: "A",
      town: "Pruszków",
      total_area_m2: 1_000,
      available_area_m2: 1_000
    })

    property_fixture(%{
      owner: owner,
      name: "B",
      town: "Pruszków",
      status: :under_construction,
      total_area_m2: 2_000,
      available_area_m2: nil
    })

    filtered =
      conn |> log_in_user(user) |> get(~p"/panel/oferty.csv?#{%{status: "under_construction"}}")

    assert response(filtered, 200) ==
             "\uFEFF" <> @header <> "B,Pruszków,mazowieckie,2000,,,W budowie\r\n"

    for status <- ["sold", ""] do
      unfiltered =
        build_conn() |> log_in_user(user) |> get(~p"/panel/oferty.csv?#{%{status: status}}")

      assert response(unfiltered, 200) ==
               "\uFEFF" <>
                 @header <>
                 "A,Pruszków,mazowieckie,1000,1000,,Dostępne od zaraz\r\n" <>
                 "B,Pruszków,mazowieckie,2000,,,W budowie\r\n"
    end
  end

  test "a Property name that looks like a formula is exported with a leading quote", %{conn: conn} do
    owner = owner_fixture()

    property_fixture(%{
      owner: owner,
      name: "=cmd|' /C calc'!A0",
      town: "+Pruszków",
      total_area_m2: 1_000,
      available_area_m2: 500
    })

    conn = conn |> log_in_user(user_fixture(%{owner: owner})) |> get(~p"/panel/oferty.csv")

    assert response(conn, 200) ==
             "\uFEFF" <>
               @header <>
               "'=cmd|' /C calc'!A0,'+Pruszków,mazowieckie,1000,500,,Dostępne od zaraz\r\n"
  end

  test "an Owner without Properties gets the header row only", %{conn: conn} do
    property_fixture()

    conn = conn |> log_in_user(user_fixture()) |> get(~p"/panel/oferty.csv")

    assert response(conn, 200) == "\uFEFF" <> @header
  end

  test "the export holds every offer, beyond the panel's first page of 50", %{conn: conn} do
    owner = owner_fixture()

    names =
      for index <- 1..52 do
        name = "Park #{String.pad_leading(Integer.to_string(index), 3, "0")}"
        property_fixture(%{owner: owner, name: name})
        name
      end

    rows =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> get(~p"/panel/oferty.csv")
      |> response(200)
      |> String.split("\r\n", trim: true)
      |> tl()

    assert Enum.map(rows, &(&1 |> String.split(",") |> hd())) == names
  end

  test "a visitor who is not signed in is sent to the sign-in page", %{conn: conn} do
    property_fixture()

    conn = get(conn, ~p"/panel/oferty.csv")

    assert redirected_to(conn) == "/logowanie"
    assert Phoenix.Flash.get(conn.assigns.flash, :error) == "Zaloguj się, żeby otworzyć panel."
  end

  test "the download tells search engines not to index it", %{conn: conn} do
    conn = conn |> log_in_user(user_fixture()) |> get(~p"/panel/oferty.csv")

    assert get_resp_header(conn, "x-robots-tag") == ["noindex"]
  end
end
