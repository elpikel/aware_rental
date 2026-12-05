defmodule AwareRentalWeb.Controllers.Panel.ImportTemplate.ShowTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures

  test "the template downloads as CSV with the column headers and two example rows", %{
    conn: conn
  } do
    conn = conn |> log_in_user(user_fixture()) |> get(~p"/panel/zrodla-danych/szablon.csv")

    assert response(conn, 200) ==
             "﻿" <>
               "Nieruchomość,Moduł,Powierzchnia m2,Status,Najemca,Koniec umowy,Czynsz bazowy\r\n" <>
               "Przykład: Park Testowy (usuń ten wiersz),A1,2380,Dostępne,,,\"4,50\"\r\n" <>
               "Przykład: Park Testowy (usuń ten wiersz),A2,1200,Wynajęte,Firma Logistyczna sp. z o.o.,03.2029,\r\n"

    assert get_resp_header(conn, "content-type") == ["text/csv; charset=utf-8"]

    assert get_resp_header(conn, "content-disposition") == [
             ~s(attachment; filename="szablon-importu.csv")
           ]
  end

  test "a visitor who is not signed in is sent to the sign-in page", %{conn: conn} do
    conn = get(conn, ~p"/panel/zrodla-danych/szablon.csv")

    assert redirected_to(conn) == "/logowanie"
    assert Phoenix.Flash.get(conn.assigns.flash, :error) == "Zaloguj się, żeby otworzyć panel."
  end

  test "the download tells search engines not to index it", %{conn: conn} do
    conn = conn |> log_in_user(user_fixture()) |> get(~p"/panel/zrodla-danych/szablon.csv")

    assert get_resp_header(conn, "x-robots-tag") == ["noindex"]
  end
end
