defmodule AwareRentalWeb.Panel.RentsLiveTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import AwareRental.PropertiesFixtures
  import Phoenix.LiveViewTest

  alias AwareRental.Repo

  @nbsp "\u00A0"

  test "the rents page lists only the Owner's Properties without a rent, by name", %{conn: conn} do
    owner = owner_fixture()
    lublin = property_fixture(%{owner: owner, name: "Park Lublin", voivodeship: :lubelskie})
    krakow = property_fixture(%{owner: owner, name: "Park Kraków", total_area_m2: 17_970})
    property_fixture(%{owner: owner, name: "Park z czynszem", base_rent_eur_m2: 4})
    foreign = property_fixture(%{name: "Obcy park"})

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel/stawki")

    assert text(view, "h1") == "Uzupełnij stawki"
    assert page_title(view) == "Uzupełnij stawki · AwareRental"
    assert row_ids(view) == ["properties-#{krakow.id}", "properties-#{lublin.id}"]
    refute has_element?(view, "#properties-#{foreign.id}")
    assert text(view, "#rents-missing-count") == "Brakuje stawek: 2"

    assert text(view, "#properties-#{krakow.id} [data-role='details']") ==
             "Warszawa, mazowieckie · 17#{@nbsp}970#{@nbsp}m²"

    assert text(view, "#rent-form-#{lublin.id} label") == "Czynsz bazowy (€/m²/mies.)"
    assert text(view, "#save-rent-#{lublin.id}") == "Zapisz"
  end

  test "saving a rent removes the row, updates the counter and the public page shows the rate", %{
    conn: conn
  } do
    owner = owner_fixture()
    saved = property_fixture(%{owner: owner, name: "A"})
    other = property_fixture(%{owner: owner, name: "B"})

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel/stawki")

    view
    |> form("#rent-form-#{saved.id}", rent: %{base_rent_eur_m2: "4,50"})
    |> render_submit()

    assert Decimal.equal?(Repo.reload!(saved).base_rent_eur_m2, "4.50")
    assert row_ids(view) == ["properties-#{other.id}"]
    assert text(view, "#rents-missing-count") == "Brakuje stawek: 1"
    assert text(view, "#flash-info") == "Zapisano stawkę dla A."

    {:ok, public_view, _html} =
      live(build_conn(), ~p"/nieruchomosci/#{AwareRental.Properties.Property.slug(saved)}")

    assert text(public_view, "#key-fact-base-rent [data-role='value']") == "4,50#{@nbsp}€"
  end

  test "after the last rent is saved the page says every offer has a rent and links back", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel/stawki")

    view |> form("#rent-form-#{property.id}", rent: %{base_rent_eur_m2: "3"}) |> render_submit()

    assert text(view, "#rents-done p") == "Wszystkie oferty mają stawkę."
    assert attribute(view, "#rents-done-back-link", "href") == "/panel"
    refute has_element?(view, "#rents-missing-count")
    assert row_ids(view) == []
  end

  test "an Owner with every rent given sees the empty state", %{conn: conn} do
    owner = owner_fixture()
    property_fixture(%{owner: owner, base_rent_eur_m2: 4})

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel/stawki")

    assert text(view, "#rents-done p") == "Wszystkie oferty mają stawkę."
    assert row_ids(view) == []
  end

  test "a blank, invalid or hostile rent is shown as an error in its row and nothing is saved", %{
    conn: conn
  } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel/stawki")

    for {value, message} <- [
          {"", "Podaj stawkę"},
          {"0", "Podaj stawkę większą od zera"},
          {"1500", "Najwyżej 1000 €/m²"},
          {"4,555", "Najwyżej dwa miejsca po przecinku"},
          {"=HYPERLINK(\"x\")", "Podaj stawkę liczbą, np. 4,50"}
        ] do
      view
      |> form("#rent-form-#{property.id}", rent: %{base_rent_eur_m2: value})
      |> render_submit()

      assert text(view, "#rent-#{property.id}_base_rent_eur_m2-error") == message
      assert attribute(view, "#rent-#{property.id}_base_rent_eur_m2", "value") == value
    end

    render_submit(view, "save_rent", %{"property_id" => property.id, "rent" => "x"})
    render_submit(view, "save_rent", %{"property_id" => property.id, "rent" => %{"x" => "4"}})

    assert row_ids(view) == ["properties-#{property.id}"]
    assert text(view, "#rents-missing-count") == "Brakuje stawek: 1"
    assert Repo.reload!(property).base_rent_eur_m2 == nil
  end

  test "a rent for another Owner's or a malformed Property id is not found and changes nothing",
       %{
         conn: conn
       } do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner})
    foreign = property_fixture()

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel/stawki")

    for property_id <- [foreign.id, "1 OR 1=1", "99999999999999999999", ["1"], nil] do
      render_submit(view, "save_rent", %{
        "property_id" => property_id,
        "rent" => %{"base_rent_eur_m2" => "4"}
      })

      assert text(view, "#flash-error") == "Nie znaleziono."
    end

    render_submit(view, "save_rent", %{})

    assert Repo.reload!(foreign).base_rent_eur_m2 == nil
    assert Repo.reload!(property).base_rent_eur_m2 == nil
    assert row_ids(view) == ["properties-#{property.id}"]
    refute has_element?(view, "#properties-#{foreign.id}")
  end

  test "a failed rent for the Owner's Property that is not listed adds no row", %{conn: conn} do
    owner = owner_fixture()
    listed = property_fixture(%{owner: owner, name: "A"})
    with_rent = property_fixture(%{owner: owner, name: "B", base_rent_eur_m2: 4})

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(~p"/panel/stawki")

    render_submit(view, "save_rent", %{
      "property_id" => with_rent.id,
      "rent" => %{"base_rent_eur_m2" => "0"}
    })

    assert row_ids(view) == ["properties-#{listed.id}"]
    assert Decimal.equal?(Repo.reload!(with_rent).base_rent_eur_m2, 4)
  end

  test "a visitor who is not signed in is sent to the sign-in page", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/logowanie"}}} = live(conn, ~p"/panel/stawki")
  end

  defp row_ids(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#missing-rents > li")
    |> LazyHTML.attribute("id")
  end

  defp attribute(view, selector, name) do
    view
    |> element(selector)
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.attribute(name)
    |> List.first()
  end

  defp text(view, selector) do
    view
    |> element(selector)
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.text()
    |> String.split()
    |> Enum.join(" ")
  end
end
