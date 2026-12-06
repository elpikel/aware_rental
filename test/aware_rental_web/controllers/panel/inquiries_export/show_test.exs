defmodule AwareRentalWeb.Controllers.Panel.InquiriesExport.ShowTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import AwareRental.InquiriesFixtures
  import AwareRental.PropertiesFixtures

  alias AwareRental.Inquiries
  alias AwareRental.Repo
  alias AwareRental.SpaceRequests
  alias AwareRental.SpaceRequestsFixtures

  @header "Data,Nieruchomość,Źródło,Status,Powierzchnia m²,Termin,Firma,Osoba,E-mail,E-mail doradcy\r\n"

  test "the export downloads only the signed-in Owner's Inquiries as CSV, newest first, with a hidden company kept hidden and formulas defused",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, name: "Park Łódź", available_area_m2: 6_000})

    inquiry_at(
      property,
      %{
        "name" => "Anna Nowak",
        "company" => "=HYPERLINK(\"http://x\")",
        "email" => "anna@firma.pl",
        "area_needed_m2" => "2380",
        "move_in" => "now",
        "advisor_email" => "doradca@cbre.pl"
      },
      ~U[2026-12-03 10:00:00Z]
    )

    {:ok, _space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(%{
          "area_min_m2" => "5000",
          "move_in" => "within_12_months",
          "name" => "Jan Tajny",
          "company" => "Tajna Firma",
          "email" => "jan@tajna.pl",
          "advisor_email" => "doradca@jll.pl",
          "show_company" => "false"
        }),
        panel_options()
      )

    Oban.drain_queue(queue: :matching)

    hidden = Repo.get_by!(AwareRental.Inquiries.Inquiry, kind: :space_request)
    hidden |> Ecto.Changeset.change(inserted_at: ~U[2026-12-01 09:00:00Z]) |> Repo.update!()

    inquiry_at(property_fixture(), %{"company" => "Obca Firma"}, ~U[2026-12-04 10:00:00Z])

    conn =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> get(~p"/panel/zapytania.csv")

    assert response(conn, 200) ==
             "﻿" <>
               @header <>
               "03.12.2026,Park Łódź,Formularz na stronie nieruchomości,Nowe,2380,Od zaraz,\"'=HYPERLINK(\"\"http://x\"\")\",Anna Nowak,anna@firma.pl,doradca@cbre.pl\r\n" <>
               "01.12.2026,Park Łódź,Zapotrzebowanie,Nowe,5000,W ciągu 12 miesięcy,Firma ukryta,,,\r\n"

    assert get_resp_header(conn, "content-type") == ["text/csv; charset=utf-8"]

    assert get_resp_header(conn, "content-disposition") == [
             ~s(attachment; filename="zapytania-#{Date.to_iso8601(Date.utc_today())}.csv")
           ]
  end

  test "a hidden company's row leaves the person, the email and the adviser's email empty",
       %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, available_area_m2: 6_000})

    {:ok, _space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(%{
          "area_min_m2" => "5000",
          "name" => "Jan Tajny",
          "company" => "Tajna Firma",
          "email" => "jan@tajna.pl",
          "advisor_email" => "doradca@jll.pl",
          "show_company" => "false"
        }),
        panel_options()
      )

    Oban.drain_queue(queue: :matching)

    [_header, row] =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> get(~p"/panel/zapytania.csv")
      |> response(200)
      |> String.split("\r\n", trim: true)

    assert row |> String.split(",") |> Enum.take(-4) == ["Firma ukryta", "", "", ""]
    refute row =~ "doradca@jll.pl"
  end

  test "the export honours the status, Property and source filters and ignores unknown ones",
       %{conn: conn} do
    owner = owner_fixture()
    user = user_fixture(%{owner: owner})
    first = property_fixture(%{owner: owner, name: "A"})
    second = property_fixture(%{owner: owner, name: "B"})
    inquiry_at(first, %{"company" => "Nowa"}, ~U[2026-12-03 10:00:00Z])

    first
    |> inquiry_at(%{"company" => "Wizyta", "kind" => "visit_request"}, ~U[2026-12-02 10:00:00Z])
    |> Ecto.Changeset.change(status: :visit)
    |> Repo.update!()

    inquiry_at(second, %{"company" => "Druga"}, ~U[2026-12-01 10:00:00Z])
    foreign_property = property_fixture()

    companies = fn query ->
      conn
      |> log_in_user(user)
      |> get("/panel/zapytania.csv?" <> query)
      |> response(200)
      |> String.split("\r\n", trim: true)
      |> tl()
      |> Enum.map(&(&1 |> String.split(",") |> Enum.at(6)))
    end

    assert companies.("status=visit") == ["Wizyta"]
    assert companies.("nieruchomosc=#{second.id}") == ["Druga"]
    assert companies.("zrodlo=visit_request") == ["Wizyta"]
    assert companies.("status=new&nieruchomosc=#{first.id}&zrodlo=message") == ["Nowa"]

    assert companies.("status=deleted&nieruchomosc=#{foreign_property.id}&zrodlo=x") ==
             ["Nowa", "Wizyta", "Druga"]
  end

  test "the export holds every matching Inquiry, beyond the panel's first page of 50", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})

    companies =
      for index <- 1..55 do
        company = "Firma #{index}"

        inquiry_at(
          property,
          %{"company" => company},
          DateTime.add(~U[2026-12-01 10:00:00Z], -index, :minute)
        )

        company
      end

    rows =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> get(~p"/panel/zapytania.csv")
      |> response(200)
      |> String.split("\r\n", trim: true)
      |> tl()

    assert Enum.map(rows, &(&1 |> String.split(",") |> Enum.at(6))) == companies
  end

  test "an export longer than one batch holds every Inquiry once and in order, also when two share a time across the batch boundary",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    shared_time = DateTime.add(~U[2026-12-01 10:00:00Z], -500, :minute)

    created =
      for index <- 1..501 do
        inserted_at =
          if index == 501,
            do: shared_time,
            else: DateTime.add(~U[2026-12-01 10:00:00Z], -index, :minute)

        inquiry_at(property, %{"company" => "Firma #{index}"}, inserted_at)
      end

    {before_tie, [at_boundary, last_created]} = Enum.split(created, 499)
    expected = Enum.map(before_tie ++ [last_created, at_boundary], & &1.company)

    body =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> get(~p"/panel/zapytania.csv")
      |> response(200)

    rows = body |> String.split("\r\n", trim: true) |> tl()

    assert Enum.map(rows, &(&1 |> String.split(",") |> Enum.at(6))) == expected
    assert length(String.split(body, "\uFEFF")) == 2
  end

  test "a visitor who is not signed in is sent to the sign-in page", %{conn: conn} do
    conn = get(conn, ~p"/panel/zapytania.csv")

    assert redirected_to(conn) == "/logowanie"
  end

  test "the download tells search engines not to index it", %{conn: conn} do
    conn = conn |> log_in_user(user_fixture()) |> get(~p"/panel/zapytania.csv")

    assert get_resp_header(conn, "x-robots-tag") == ["noindex"]
  end

  defp inquiry_at(property, attrs, inserted_at) do
    {:ok, inquiry} =
      Inquiries.create_inquiry(property, valid_inquiry_attrs(attrs), panel_options())

    inquiry
    |> Ecto.Changeset.change(inserted_at: inserted_at)
    |> Repo.update!()
  end
end
