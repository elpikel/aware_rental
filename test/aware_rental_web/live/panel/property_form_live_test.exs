defmodule AwareRentalWeb.Panel.PropertyFormLiveTest do
  use AwareRentalWeb.ConnCase, async: true

  import AwareRental.AccountsFixtures
  import AwareRental.PhotoFixtures
  import AwareRental.PropertiesFixtures
  import Ecto.Query
  import Phoenix.LiveViewTest

  alias AwareRental.Properties
  alias AwareRental.Properties.Photo
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.Repo

  @new_path "/panel/nieruchomosci/nowa"

  test "the form opens on Podstawy with the five steps, the heading, the intro and the back link",
       %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@new_path)

    assert text(view, "h1") == "Dodaj nieruchomość"

    assert text(view, "#property-form-intro") ==
             "Do publikacji wystarczą kroki 1 i 2. Resztę możesz uzupełnić później."

    assert texts(view, "#steps button") == [
             "1. Podstawy",
             "2. Powierzchnia",
             "3. Dane techniczne",
             "4. Warunki najmu",
             "5. Zdjęcia i opis"
           ]

    assert visible_step(view) == "step-1"
    assert has_element?(view, "#step-button-1[aria-current='step']")
    assert has_element?(view, "#property-form-back-link[href='/panel']")
    assert text(view, "#property-form-back-link") == "Wróć do panelu"
    assert has_element?(view, "#panel-nav-add-property[aria-current='page']")
    assert page_title(view) == "Dodaj nieruchomość · AwareRental"
  end

  test "the steps open in any order from the step buttons, Dalej and Wstecz", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@new_path)

    view |> element("#step-button-4") |> render_click()

    assert visible_step(view) == "step-4"
    assert has_element?(view, "#step-button-4[aria-current='step']")
    refute has_element?(view, "#step-button-1[aria-current]")

    view |> element("#next-step") |> render_click()
    assert visible_step(view) == "step-5"
    refute has_element?(view, "#next-step")

    view |> element("#previous-step") |> render_click()
    view |> element("#previous-step") |> render_click()
    assert visible_step(view) == "step-3"

    view |> element("#step-button-1") |> render_click()
    assert visible_step(view) == "step-1"
    refute has_element?(view, "#previous-step")
    assert has_element?(view, "#property-form #step-5 textarea#property_description")
  end

  test "the completion date field appears only for a Property under construction or planned",
       %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@new_path)

    refute has_element?(view, "#property_completion_date")

    view |> form("#property-form", property: %{status: "planned"}) |> render_change()
    assert has_element?(view, "#step-1 input#property_completion_date[type='date']")

    view |> form("#property-form", property: %{status: "available"}) |> render_change()
    refute has_element?(view, "#property_completion_date")

    view |> form("#property-form", property: %{status: "under_construction"}) |> render_change()
    assert has_element?(view, "#property_completion_date")
  end

  test "the location map is a LocationPicker hook with the hint and no location yet", %{
    conn: conn
  } do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@new_path)

    assert has_element?(
             view,
             "#step-1 #location-picker[phx-hook='LocationPicker'][phx-update='ignore'][data-style-url='https://tiles.openfreemap.org/styles/positron']"
           )

    assert text(view, "#location-hint") ==
             "Kliknij na mapie, żeby wskazać położenie nieruchomości."

    assert text(view, "#location-line") == "Położenie niewskazane"
  end

  test "a point picked on the map is shown rounded in the location line and saved with the draft",
       %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view
    |> element("#location-picker")
    |> render_hook("location_picked", %{"lat" => 52.170004, "lng" => 20.81})

    assert text(view, "#location-line") == "Położenie: 52,17000, 20,81000"

    view
    |> form("#property-form", property: %{name: "Park Pruszków"})
    |> render_submit()

    assert [%Property{latitude: 52.17, longitude: 20.81, name: "Park Pruszków"}] =
             owner_properties(owner)
  end

  test "a point outside Poland is refused and the marker is put back", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@new_path)

    view
    |> element("#location-picker")
    |> render_hook("location_picked", %{"lat" => 50.45, "lng" => 30.52})

    assert texts(view, "[data-role='location-error']") == ["Wskaż miejsce w Polsce."]
    assert text(view, "#location-line") == "Położenie niewskazane"
    assert_push_event(view, "location_set", %{lat: nil, lng: nil})

    view
    |> element("#location-picker")
    |> render_hook("location_picked", %{"lat" => 52.4, "lng" => 16.9})

    assert texts(view, "[data-role='location-error']") == []

    view
    |> element("#location-picker")
    |> render_hook("location_picked", %{"lat" => "52.4", "lng" => nil})

    assert texts(view, "[data-role='location-error']") == ["Wskaż miejsce w Polsce."]
    assert text(view, "#location-line") == "Położenie: 52,40000, 16,90000"
    assert_push_event(view, "location_set", %{lat: 52.4, lng: 16.9})
  end

  test "a location outside Poland sent in the hidden inputs is refused and nothing is stored",
       %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view
    |> form("#property-form")
    |> render_submit(%{property: %{name: "Park Kijów", latitude: "50.45", longitude: "30.52"}})

    assert visible_step(view) == "step-1"
    assert texts(view, "[data-role='location-error']") == ["Wskaż miejsce w Polsce."]
    assert owner_properties(owner) == []
  end

  test "publishing without a location shows Wskaż położenie na mapie on step 1 and keeps the draft",
       %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view |> element("#step-button-2") |> render_click()

    view
    |> form("#property-form", property: basics_without_location())
    |> put_submitter("#publish")
    |> render_submit()

    [draft] = owner_properties(owner)

    assert_patch(view, "/panel/nieruchomosci/#{draft.id}/edytuj")
    assert visible_step(view) == "step-1"
    assert texts(view, "[data-role='location-error']") == ["Wskaż położenie na mapie"]
    assert text(view, "#flash-error") == "Uzupełnij brakujące dane, żeby opublikować."
    assert %Property{published_at: nil, town: "Opole"} = draft
  end

  test "Units are added and removed one by one in step 2 and saved with the available area",
       %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view |> element("#step-button-2") |> render_click()
    assert has_element?(view, "#property_smallest_unit_m2")

    view |> form("#property-form") |> render_change(%{property: %{units_sort: ["new"]}})
    view |> form("#property-form") |> render_change(%{property: %{units_sort: ["0", "new"]}})
    view |> form("#property-form") |> render_change(%{property: %{units_sort: ["0", "1", "new"]}})

    assert ids(view, "#unit-rows > div") == ["unit-row-0", "unit-row-1", "unit-row-2"]
    refute has_element?(view, "#property_smallest_unit_m2")

    assert texts(view, "#property_units_0_status option") == [
             "Dostępne",
             "W negocjacjach",
             "Wynajęte",
             "W przygotowaniu"
           ]

    view
    |> form("#property-form",
      property: %{
        name: "Park Moduły",
        units: %{
          "0" => %{label: "A1", area_m2: "2000", status: "available"},
          "1" => %{label: "A2", area_m2: "3000", status: "leased", tenant_name: "Firma"},
          "2" => %{label: "A3", area_m2: "1500", status: "available", lease_end: "2027-03"}
        }
      }
    )
    |> render_change()

    view |> form("#property-form", property: %{units_drop: ["1"]}) |> render_change()

    assert ids(view, "#unit-rows > div") == ["unit-row-0", "unit-row-1"]

    view |> form("#property-form") |> render_submit()

    [property] = owner_properties(owner)

    assert unit_rows(property) == [
             %{label: "A1", area_m2: 2_000, status: :available, lease_end: nil, position: 0},
             %{
               label: "A3",
               area_m2: 1_500,
               status: :available,
               lease_end: ~D[2027-03-01],
               position: 1
             }
           ]

    assert %Property{available_area_m2: 3_500, smallest_unit_m2: 1_500} = property
  end

  test "a Property without Units takes its available area in step 2, hidden once it has Units",
       %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view |> element("#step-button-2") |> render_click()

    assert text(view, "label[for='property_available_area_m2']") == "Dostępna powierzchnia (m²)"
    assert attribute(view, "#property_available_area_m2", "inputmode") == "numeric"

    view |> form("#property-form") |> render_change(%{property: %{units_sort: ["new"]}})

    refute has_element?(view, "#property_available_area_m2")

    view
    |> form("#property-form", property: %{units_drop: ["0"]})
    |> render_change()

    view
    |> form("#property-form",
      property: %{
        name: "Park Bez Modułów",
        total_area_m2: "10000",
        available_area_m2: "4000",
        smallest_unit_m2: "1000"
      }
    )
    |> render_submit()

    assert [%Property{available_area_m2: 4_000, smallest_unit_m2: 1_000}] =
             owner_properties(owner)
  end

  test "an available area above the total area is shown as an error on step 2", %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view
    |> form("#property-form",
      property: %{name: "Park", total_area_m2: "1000", available_area_m2: "2000"}
    )
    |> render_submit()

    assert visible_step(view) == "step-2"

    assert field_error(view, "property_available_area_m2") ==
             "Nie więcej niż powierzchnia całkowita"

    assert owner_properties(owner) == []
  end

  test "dropping the last Unit row while typing an available area saves that available area",
       %{conn: conn} do
    owner = owner_fixture()

    draft =
      draft_property_fixture(%{
        owner: owner,
        name: "Park Moduł",
        total_area_m2: 10_000,
        units: %{"0" => %{label: "A1", area_m2: 2_000, status: :available}}
      })

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(~p"/panel/nieruchomosci/#{draft.id}/edytuj")

    view |> element("#step-button-2") |> render_click()
    refute has_element?(view, "#property_available_area_m2")

    view |> form("#property-form", property: %{units_drop: ["0"]}) |> render_change()

    view
    |> form("#property-form", property: %{available_area_m2: "7000"})
    |> render_submit()

    assert %Property{available_area_m2: 7_000, smallest_unit_m2: 2_000} = Repo.reload!(draft)
    assert unit_rows(draft) == []
  end

  test "a draft saved with only a name stays out of the search and the public page and is listed in the panel",
       %{conn: conn} do
    owner = owner_fixture()
    conn = log_in_user(conn, user_fixture(%{owner: owner}))
    {:ok, view, _html} = live(conn, @new_path)

    view |> form("#property-form", property: %{name: "Park Szkic"}) |> render_submit()

    [draft] = owner_properties(owner)

    assert_patch(view, "/panel/nieruchomosci/#{draft.id}/edytuj")

    assert text(view, "#flash-info") ==
             "Szkic zapisany. Nieruchomość nie jest jeszcze widoczna dla najemców."

    assert %Property{name: "Park Szkic", published_at: nil} = draft
    assert text(view, "h1") == "Dodaj nieruchomość"

    {:ok, search, _html} = live(build_conn(), ~p"/")
    refute has_element?(search, "#properties-#{draft.id}")

    assert_error_sent 404, fn -> get(build_conn(), ~p"/nieruchomosci/#{draft.id}") end

    {:ok, panel, _html} = live(conn, ~p"/panel")
    assert text(panel, "#draft-pill-#{draft.id}") == "Szkic"
  end

  test "an Owner reopens their draft with its values filled in and continues it", %{conn: conn} do
    owner = owner_fixture()

    draft =
      draft_property_fixture(%{
        owner: owner,
        name: "Park Szkic",
        town: "Opole",
        voivodeship: :opolskie,
        total_area_m2: 8_000,
        base_rent_eur_m2: Decimal.new("4.20"),
        cold_storage: true
      })

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(~p"/panel/nieruchomosci/#{draft.id}/edytuj")

    assert text(view, "h1") == "Dodaj nieruchomość"
    assert attribute(view, "#property_name", "value") == "Park Szkic"
    assert attribute(view, "#property_town", "value") == "Opole"
    assert attribute(view, "#property_voivodeship option[selected]", "value") == "opolskie"
    assert attribute(view, "#property_total_area_m2", "value") == "8000"
    assert attribute(view, "#property_base_rent_eur_m2", "value") == "4.20"
    assert has_element?(view, "#property_cold_storage[checked]")
    assert has_element?(view, "#panel-nav-overview[aria-current='page']")

    view
    |> form("#property-form", property: %{address: "ul. Magazynowa 1"})
    |> render_submit()

    assert %Property{address: "ul. Magazynowa 1", town: "Opole", published_at: nil} =
             Repo.reload!(draft)
  end

  test "ids of another Owner's Property in the new form's params create a new draft and leave it alone",
       %{conn: conn} do
    owner = owner_fixture()
    foreign = property_fixture(%{name: "Obcy Park"})

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live("#{@new_path}?#{URI.encode_query(%{id: foreign.id})}")

    view
    |> form("#property-form")
    |> render_submit(%{
      "id" => foreign.id,
      "property" => %{"name" => "Mój Park", "id" => foreign.id, "owner_id" => foreign.owner_id}
    })

    [draft] = owner_properties(owner)

    assert %Property{name: "Mój Park", published_at: nil} = draft
    assert draft.id != foreign.id
    assert %Property{name: "Obcy Park", owner_id: foreign_owner_id} = Repo.reload!(foreign)
    assert foreign_owner_id == foreign.owner_id
  end

  test "another Owner's Property id in the edit form's params changes only the edited Property",
       %{conn: conn} do
    owner = owner_fixture()
    draft = draft_property_fixture(%{owner: owner, name: "Mój Szkic"})
    foreign = property_fixture(%{name: "Obcy Park"})

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(~p"/panel/nieruchomosci/#{draft.id}/edytuj")

    view
    |> form("#property-form")
    |> render_submit(%{"property" => %{"name" => "Zmieniony", "id" => foreign.id}})

    assert %Property{name: "Zmieniony"} = Repo.reload!(draft)
    assert %Property{name: "Obcy Park"} = Repo.reload!(foreign)
  end

  test "another Owner's Property, an unknown or a malformed id is not found", %{conn: conn} do
    conn = log_in_user(conn, user_fixture())
    foreign_draft = draft_property_fixture()
    foreign_published = property_fixture()

    for id <- [foreign_draft.id, foreign_published.id, foreign_published.id + 1000, "abc"] do
      assert_error_sent 404, fn -> get(conn, "/panel/nieruchomosci/#{id}/edytuj") end
    end
  end

  test "publishing from step 2 puts the Property in the search with availability confirmed today",
       %{conn: conn} do
    owner = owner_fixture()
    conn = log_in_user(conn, user_fixture(%{owner: owner}))
    {:ok, view, _html} = live(conn, @new_path)

    refute has_element?(view, "#publish")

    view
    |> element("#location-picker")
    |> render_hook("location_picked", %{"lat" => 50.67, "lng" => 17.92})

    view |> element("#next-step") |> render_click()

    assert text(view, "#publish") == "Opublikuj"

    {:error, {:live_redirect, %{to: "/panel"}}} =
      result =
      view
      |> form("#property-form", property: basics_without_location())
      |> put_submitter("#publish")
      |> render_submit()

    {:ok, panel, _html} = follow_redirect(result, conn)

    assert text(panel, "#flash-info") == "Nieruchomość opublikowana. Jest już w wyszukiwarce."

    [property] = owner_properties(owner)
    today = Date.utc_today()

    assert %Property{name: "Park Opole", availability_confirmed_on: ^today} = property
    assert Property.published?(property)
    assert has_element?(panel, "#property-link-#{property.id}")

    {:ok, search, _html} = live(build_conn(), ~p"/")
    assert has_element?(search, "#properties-#{property.id}")
  end

  test "a published Property is edited under Edytuj nieruchomość with Zapisz and no Opublikuj",
       %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, name: "Park Gotowy"})

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(~p"/panel/nieruchomosci/#{property.id}/edytuj")

    assert text(view, "h1") == "Edytuj nieruchomość"
    assert page_title(view) == "Edytuj nieruchomość · AwareRental"
    assert attribute(view, "#location-picker", "data-lat") == "52.23"
    assert attribute(view, "#location-picker", "data-lng") == "21.01"
    assert text(view, "#location-line") == "Położenie: 52,23000, 21,01000"

    view |> element("#step-button-2") |> render_click()

    refute has_element?(view, "#publish")
    assert text(view, "#save-draft") == "Zapisz"

    view
    |> form("#property-form", property: %{summary: "Blisko S8"})
    |> render_submit()

    assert text(view, "#flash-info") == "Zapisano."
    assert %Property{summary: "Blisko S8"} = Repo.reload!(property)
  end

  test "a published Property cannot lose a basic and the form jumps to its step", %{conn: conn} do
    owner = owner_fixture()
    property = property_fixture(%{owner: owner, town: "Warszawa"})

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(~p"/panel/nieruchomosci/#{property.id}/edytuj")

    view |> element("#step-button-3") |> render_click()
    view |> form("#property-form", property: %{town: ""}) |> render_submit()

    assert visible_step(view) == "step-1"
    assert field_error(view, "property_town") == "Uzupełnij to pole"
    assert %Property{town: "Warszawa"} = Repo.reload!(property)
    assert Property.published?(Repo.reload!(property))
  end

  test "publishing with missing basics shows each error on its step and jumps to the first", %{
    conn: conn
  } do
    owner = owner_fixture()
    draft = draft_property_fixture(%{owner: owner, name: "Park Szkic"})

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(~p"/panel/nieruchomosci/#{draft.id}/edytuj")

    view |> element("#step-button-2") |> render_click()
    view |> form("#property-form") |> put_submitter("#publish") |> render_submit()

    assert visible_step(view) == "step-1"
    assert field_error(view, "property_town") == "Uzupełnij to pole"
    assert field_error(view, "property_voivodeship") == "Uzupełnij to pole"
    assert field_error(view, "property_total_area_m2") == "Uzupełnij to pole"
    assert texts(view, "[data-role='location-error']") == ["Wskaż położenie na mapie"]
    refute Property.published?(Repo.reload!(draft))
  end

  test "a validation error on saving jumps to the step that has it", %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view |> element("#step-button-5") |> render_click()

    view
    |> form("#property-form", property: %{name: "Park", base_rent_eur_m2: "abc"})
    |> render_submit()

    assert visible_step(view) == "step-4"
    assert field_error(view, "property_base_rent_eur_m2") == "Podaj stawkę liczbą, np. 4,50"
    assert owner_properties(owner) == []
  end

  test "Anuluj goes back to the panel and a form never saved leaves nothing", %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view |> form("#property-form", property: %{name: "Park Porzucony"}) |> render_change()

    assert text(view, "#cancel-property") == "Anuluj"

    assert {:error, {:live_redirect, %{to: "/panel"}}} =
             view |> element("#cancel-property") |> render_click()

    assert owner_properties(owner) == []
  end

  @tag :tmp_dir
  test "an uploaded JPEG is stored with the new draft and listed first as the main photo", %{
    conn: conn,
    tmp_dir: tmp_dir
  } do
    owner = owner_fixture()

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    jpeg = jpeg_file_fixture(tmp_dir)

    photos =
      file_input(view, "#property-form", :photos, [
        %{name: "hala.jpg", content: File.read!(jpeg), type: "image/jpeg"}
      ])

    render_upload(photos, "hala.jpg")

    assert texts(view, "#pending-photos [data-role='name']") == ["hala.jpg"]

    view |> form("#property-form", property: %{name: "Park Zdjęcia"}) |> render_submit()

    [draft] = owner_properties(owner)
    [photo] = photos_of(draft)

    assert %Photo{content_type: "image/jpeg", position: 0} = photo
    assert ids(view, "#stored-photos > li") == ["photo-#{photo.id}"]
    assert text(view, "#photo-#{photo.id} [data-role='main-photo']") == "Główne"

    assert attribute(view, "#photo-#{photo.id} img", "src") ==
             "/uploads/#{photo.storage_key}"

    assert attribute(view, "#photo-#{photo.id} img", "width") == "88"
    assert attribute(view, "#photo-#{photo.id} img", "height") == "60"
    assert texts(view, "#pending-photos li") == []
  end

  @tag :tmp_dir
  test "a text file named .jpg is refused with a Polish message and no photo is stored", %{
    conn: conn,
    tmp_dir: tmp_dir
  } do
    owner = owner_fixture()
    draft = draft_property_fixture(%{owner: owner})

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(~p"/panel/nieruchomosci/#{draft.id}/edytuj")

    text_file = text_file_fixture(tmp_dir, "zdjecie.jpg")

    photos =
      file_input(view, "#property-form", :photos, [
        %{name: "zdjecie.jpg", content: File.read!(text_file), type: "image/jpeg"}
      ])

    render_upload(photos, "zdjecie.jpg")
    view |> form("#property-form") |> render_submit()

    assert visible_step(view) == "step-5"
    assert texts(view, "#photo-errors li") == ["zdjecie.jpg: To nie jest zdjęcie JPG ani PNG."]
    assert text(view, "#flash-error") == "Zapisano, ale nie wszystkie zdjęcia zostały dodane."
    assert photos_of(draft) == []
  end

  @tag :tmp_dir
  test "a photo refused while publishing says the draft was saved but not published", %{
    conn: conn,
    tmp_dir: tmp_dir
  } do
    owner = owner_fixture()

    draft =
      draft_property_fixture(
        Map.merge(basics_without_location(), %{owner: owner, latitude: 50.67, longitude: 17.92})
      )

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(~p"/panel/nieruchomosci/#{draft.id}/edytuj")

    text_file = text_file_fixture(tmp_dir, "zdjecie.jpg")

    photos =
      file_input(view, "#property-form", :photos, [
        %{name: "zdjecie.jpg", content: File.read!(text_file), type: "image/jpeg"}
      ])

    render_upload(photos, "zdjecie.jpg")
    view |> element("#step-button-2") |> render_click()
    view |> form("#property-form") |> put_submitter("#publish") |> render_submit()

    assert text(view, "#flash-error") ==
             "Zapisano szkic, ale nie wszystkie zdjęcia zostały dodane. Nieruchomość nie została opublikowana."

    refute Property.published?(Repo.reload!(draft))
  end

  test "the photo drop zone states the size limit from the photo rules", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@new_path)

    assert text(view, "#photo-drop-zone") ==
             "Przeciągnij zdjęcia tutaj .jpg, .png, do 8\u00A0MB. Pierwsze zdjęcie będzie główne. Wybierz zdjęcia"
  end

  test "a photo over 8 MB or of another type is refused before uploading", %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@new_path)

    too_large =
      file_input(view, "#property-form", :photos, [
        %{
          name: "duze.jpg",
          content: :binary.copy(<<0>>, Properties.max_photo_bytes() + 1),
          type: "image/jpeg"
        }
      ])

    assert {:error, [[_ref, :too_large]]} = render_upload(too_large, "duze.jpg")
    assert texts(view, "[data-role='entry-error']") == ["Zdjęcie jest za duże."]

    not_accepted =
      file_input(view, "#property-form", :photos, [
        %{name: "plan.pdf", content: "%PDF", type: "application/pdf"}
      ])

    assert {:error, [[_too_large_ref, :too_large], [_not_accepted_ref, :not_accepted]]} =
             render_upload(not_accepted, "plan.pdf")

    assert texts(view, "[data-role='entry-error']") == [
             "Zdjęcie jest za duże.",
             "To nie jest zdjęcie JPG ani PNG."
           ]
  end

  @tag :tmp_dir
  test "stored photos are moved up and down and deleted, the first being the main one", %{
    conn: conn,
    tmp_dir: tmp_dir
  } do
    owner = owner_fixture()
    scope = scope_fixture(%{owner: owner})
    property = property_fixture(%{owner: owner})
    path = jpeg_file_fixture(tmp_dir)
    {:ok, first} = Properties.add_photo(scope, property.id, %{path: path})
    {:ok, second} = Properties.add_photo(scope, property.id, %{path: path})

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(~p"/panel/nieruchomosci/#{property.id}/edytuj")

    assert ids(view, "#stored-photos > li") == ["photo-#{first.id}", "photo-#{second.id}"]
    assert has_element?(view, "#move-photo-up-#{first.id}[disabled]")
    assert has_element?(view, "#move-photo-down-#{second.id}[disabled]")

    view |> element("#move-photo-up-#{second.id}") |> render_click()

    assert ids(view, "#stored-photos > li") == ["photo-#{second.id}", "photo-#{first.id}"]
    assert text(view, "#photo-#{second.id} [data-role='main-photo']") == "Główne"

    view |> element("#move-photo-down-#{second.id}") |> render_click()
    assert ids(view, "#stored-photos > li") == ["photo-#{first.id}", "photo-#{second.id}"]

    assert attribute(view, "#delete-photo-#{first.id}", "data-confirm") == "Usunąć to zdjęcie?"
    view |> element("#delete-photo-#{first.id}") |> render_click()

    assert ids(view, "#stored-photos > li") == ["photo-#{second.id}"]
    assert text(view, "#flash-info") == "Usunięto zdjęcie."
    assert Enum.map(photos_of(property), & &1.id) == [second.id]
  end

  test "a name with control characters is refused and nothing is stored", %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} =
      conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view
    |> form("#property-form", property: %{name: "Park\u0007Bell"})
    |> render_submit()

    assert field_error(view, "property_name") == "Usuń niedozwolone znaki"
    assert owner_properties(owner) == []
  end

  test "text fields carry their maximum lengths and numeric fields their input modes", %{
    conn: conn
  } do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@new_path)

    assert attribute(view, "#property_name", "maxlength") == "160"
    assert attribute(view, "#property_town", "maxlength") == "80"
    assert attribute(view, "#property_summary", "maxlength") == "200"
    assert attribute(view, "#property_description", "maxlength") == "5000"
    assert attribute(view, "#property_total_area_m2", "inputmode") == "numeric"
    assert attribute(view, "#property_clear_height_m", "inputmode") == "decimal"
    assert attribute(view, "#property_base_rent_eur_m2", "inputmode") == "decimal"
  end

  @tag :tmp_dir
  test "hostile payloads never crash and change nothing they should not", %{
    conn: conn,
    tmp_dir: tmp_dir
  } do
    owner = owner_fixture()
    property = draft_property_fixture(%{owner: owner, name: "Park Własny", total_area_m2: 12_000})
    foreign_owner = owner_fixture()
    foreign_property = property_fixture(%{owner: foreign_owner})
    path = jpeg_file_fixture(tmp_dir)

    {:ok, foreign_photo} =
      Properties.add_photo(scope_fixture(%{owner: foreign_owner}), foreign_property.id, %{
        path: path
      })

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(~p"/panel/nieruchomosci/#{property.id}/edytuj")

    for payload <- [
          %{},
          %{"property" => "junk"},
          %{"property" => ["junk"]},
          %{"property" => %{"name" => %{"nested" => "junk"}, "units" => "junk"}},
          %{"property" => %{"units" => %{"0" => "junk"}, "units_sort" => "junk"}},
          %{"property" => %{"units_drop" => %{"a" => "b"}, "voivodeship" => "atlantis"}},
          %{"property" => %{"total_area_m2" => "99999999999999999999999"}},
          %{"property" => %{"clear_height_m" => "1e30"}},
          %{"property" => %{"floor_load_t_m2" => "123456789"}},
          %{"property" => %{"service_charge_pln_m2" => "99999999"}},
          %{"property" => %{"base_rent_eur_m2" => "1e30"}},
          %{"property" => %{"latitude" => "1e400", "longitude" => "NaN"}},
          %{"property" => %{"completion_date" => "99999-99-99"}},
          %{"property" => %{"units" => %{"0" => %{"area_m2" => "1e30", "lease_end" => "x"}}}}
        ] do
      render_change(view, "validate", payload)
      render_submit(view, "save", Map.put(payload, "intent", "publish"))
    end

    render_click(view, "go_to_step", %{"step" => "9"})
    render_click(view, "go_to_step", %{"step" => ["1"]})
    render_click(view, "go_to_step", %{})
    render_hook(view, "location_picked", %{"lat" => %{}, "lng" => 1.0e308})
    render_click(view, "cancel_upload", %{"ref" => "unknown"})
    render_click(view, "move_photo", %{"photo_id" => foreign_photo.id, "direction" => "sideways"})
    render_click(view, "move_photo", %{"photo_id" => "#{foreign_photo.id}", "direction" => "up"})
    render_click(view, "delete_photo", %{"photo_id" => "#{foreign_photo.id}"})

    assert text(view, "#flash-error") == "Nie znaleziono."

    assert %Property{name: "Park Własny", total_area_m2: 12_000, published_at: nil} =
             Repo.reload!(property)

    assert Repo.reload!(foreign_photo).id == foreign_photo.id
  end

  test "the location step has four pairs of Miejsce and Odległość inputs with their maximum lengths",
       %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@new_path)

    assert text(view, "#step-1 #distances h3") == "Odległości"

    assert ids(view, "#step-1 #distance-rows > fieldset") ==
             ["distance-row-0", "distance-row-1", "distance-row-2", "distance-row-3"]

    assert texts(view, "#distance-rows > fieldset > legend") ==
             ["Odległość 1", "Odległość 2", "Odległość 3", "Odległość 4"]

    assert text(view, "label[for='property_distances_0_place']") == "Miejsce"
    assert text(view, "label[for='property_distances_0_distance']") == "Odległość"
    assert attribute(view, "#property_distances_3_place", "maxlength") == "80"
    assert attribute(view, "#property_distances_3_distance", "maxlength") == "20"
  end

  test "distances typed in the location step are saved with the draft, blank pairs left out, and shown again",
       %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view
    |> form("#property-form",
      property: %{
        name: "Park Pruszków",
        distances: %{
          "0" => %{place: "Autostrada A2, węzeł Pruszków", distance: "1,5 km"},
          "2" => %{place: "Lotnisko Chopina", distance: "19 km"}
        }
      }
    )
    |> render_submit()

    assert [%Property{distances: distances}] = owner_properties(owner)

    assert Enum.map(distances, &{&1.place, &1.distance}) == [
             {"Autostrada A2, węzeł Pruszków", "1,5 km"},
             {"Lotnisko Chopina", "19 km"}
           ]

    assert attribute(view, "#property_distances_0_place", "value") ==
             "Autostrada A2, węzeł Pruszków"

    assert attribute(view, "#property_distances_1_distance", "value") == "19 km"
    assert attribute(view, "#property_distances_2_place", "value") == nil
    assert ids(view, "#distance-rows > fieldset") |> length() == 4
  end

  test "editing a Property shows its distances, and clearing a pair removes that distance",
       %{conn: conn} do
    owner = owner_fixture()

    property =
      property_fixture(%{
        owner: owner,
        distances: [
          %{place: "Centrum Warszawy", distance: "22 km"},
          %{place: "Kolej", distance: "Stacja w pobliżu"}
        ]
      })

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(~p"/panel/nieruchomosci/#{property.id}/edytuj")

    assert attribute(view, "#property_distances_0_place", "value") == "Centrum Warszawy"
    assert attribute(view, "#property_distances_0_distance", "value") == "22 km"
    assert attribute(view, "#property_distances_1_place", "value") == "Kolej"
    assert attribute(view, "#property_distances_1_distance", "value") == "Stacja w pobliżu"

    view
    |> form("#property-form",
      property: %{distances: %{"0" => %{place: "", distance: ""}}}
    )
    |> render_submit()

    assert [%{place: "Kolej", distance: "Stacja w pobliżu"}] = Repo.reload!(property).distances
  end

  test "a half-filled distance pair shows Uzupełnij to pole at the empty input while typing",
       %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@new_path)

    view
    |> form("#property-form",
      property: %{
        distances: %{
          "0" => %{place: "Centrum Warszawy", distance: ""},
          "1" => %{place: "", distance: "19 km"}
        }
      }
    )
    |> render_change()

    assert field_error(view, "property_distances_0_distance") == "Uzupełnij to pole"
    assert field_error(view, "property_distances_1_place") == "Uzupełnij to pole"
    refute has_element?(view, "#property_distances_0_place-error")
  end

  test "a distance too long or with control characters is refused on step 1 and nothing is stored",
       %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view |> element("#step-button-5") |> render_click()

    view
    |> element("#property-form")
    |> render_submit(%{
      "property" => %{
        "name" => "Park",
        "distances" => %{
          "0" => %{"place" => String.duplicate("a", 81), "distance" => "1 km"},
          "1" => %{"place" => "Lotnisko", "distance" => "19\u0007 km"}
        }
      }
    })

    assert visible_step(view) == "step-1"
    assert field_error(view, "property_distances_0_place") == "Najwyżej 80 znaków"
    assert field_error(view, "property_distances_1_distance") == "Usuń niedozwolone znaki"
    assert owner_properties(owner) == []
  end

  test "a fifth distance pair sent with the form is refused and nothing is stored", %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    distances =
      Map.new(0..4, fn index ->
        {Integer.to_string(index), %{"place" => "Miejsce #{index}", "distance" => "#{index} km"}}
      end)

    view
    |> element("#property-form")
    |> render_submit(%{"property" => %{"name" => "Park", "distances" => distances}})

    assert visible_step(view) == "step-1"
    assert text(view, "#distances [data-role='distances-error']") == "Najwyżej 4 odległości"
    assert owner_properties(owner) == []
  end

  test "the form has eight building rows on step 2, office fit-out and intended use on step 4 and the headline on step 5",
       %{conn: conn} do
    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(@new_path)

    assert text(view, "#step-2 #buildings h3") == "Budynki"
    assert ids(view, "#step-2 #building-rows > fieldset") == Enum.map(0..7, &"building-row-#{&1}")

    assert texts(view, "#building-rows > fieldset > legend") ==
             Enum.map(1..8, &"Budynek #{&1}")

    assert text(view, "label[for='property_buildings_0_name']") == "Nazwa budynku"
    assert text(view, "label[for='property_buildings_0_area_m2']") == "Powierzchnia (m²)"
    assert attribute(view, "#property_buildings_7_name", "maxlength") == "40"
    assert attribute(view, "#property_buildings_7_area_m2", "type") == "number"
    assert text(view, "#step-4 label[for='property_office_fit_out']") == "Biura (aranżacja)"
    assert attribute(view, "#property_office_fit_out", "maxlength") == "80"
    assert text(view, "#step-4 label[for='property_intended_use']") == "Przeznaczenie"
    assert attribute(view, "#property_intended_use", "maxlength") == "80"
    assert text(view, "#step-5 label[for='property_headline']") == "Nagłówek opisu"
    assert attribute(view, "#property_headline", "maxlength") == "90"
  end

  test "headline, buildings, office fit-out and intended use are saved with the draft and shown again",
       %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view
    |> form("#property-form",
      property: %{
        name: "Park Pruszków",
        headline: "Blisko Warszawy, przy drodze do reszty kraju",
        office_fit_out: "Aranżacja pod najemcę",
        intended_use: "Magazyn, lekka produkcja",
        buildings: %{
          "0" => %{name: "Budynek A", area_m2: "33700"},
          "3" => %{name: "Budynek B", area_m2: "13051"}
        }
      }
    )
    |> render_submit()

    assert [
             %Property{
               headline: "Blisko Warszawy, przy drodze do reszty kraju",
               office_fit_out: "Aranżacja pod najemcę",
               intended_use: "Magazyn, lekka produkcja",
               buildings: buildings
             }
           ] = owner_properties(owner)

    assert Enum.map(buildings, &{&1.name, &1.area_m2}) == [
             {"Budynek A", 33_700},
             {"Budynek B", 13_051}
           ]

    assert attribute(view, "#property_headline", "value") ==
             "Blisko Warszawy, przy drodze do reszty kraju"

    assert attribute(view, "#property_buildings_1_name", "value") == "Budynek B"
    assert attribute(view, "#property_buildings_1_area_m2", "value") == "13051"
    assert attribute(view, "#property_buildings_2_name", "value") == nil
    assert attribute(view, "#property_office_fit_out", "value") == "Aranżacja pod najemcę"
    assert attribute(view, "#property_intended_use", "value") == "Magazyn, lekka produkcja"
  end

  test "editing a Property shows its buildings and texts, and clearing them removes them",
       %{conn: conn} do
    owner = owner_fixture()

    property =
      property_fixture(%{
        owner: owner,
        headline: "Przy A2",
        office_fit_out: "Aranżacja pod najemcę",
        intended_use: "Magazyn",
        buildings: [%{name: "Budynek A", area_m2: 10_000}, %{name: "Budynek B", area_m2: 2_000}]
      })

    {:ok, view, _html} =
      conn
      |> log_in_user(user_fixture(%{owner: owner}))
      |> live(~p"/panel/nieruchomosci/#{property.id}/edytuj")

    assert attribute(view, "#property_buildings_0_name", "value") == "Budynek A"
    assert attribute(view, "#property_buildings_0_area_m2", "value") == "10000"
    assert attribute(view, "#property_buildings_1_name", "value") == "Budynek B"
    assert attribute(view, "#property_headline", "value") == "Przy A2"

    view
    |> form("#property-form",
      property: %{
        headline: "",
        office_fit_out: "",
        intended_use: "",
        buildings: %{"0" => %{name: "", area_m2: ""}}
      }
    )
    |> render_submit()

    assert %Property{
             headline: nil,
             office_fit_out: nil,
             intended_use: nil,
             buildings: [%{name: "Budynek B", area_m2: 2_000}]
           } = Repo.reload!(property)
  end

  test "a half-filled building or an area of zero, below zero or not a number is refused on step 2",
       %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view |> element("#step-button-5") |> render_click()

    view
    |> form("#property-form",
      property: %{
        name: "Park",
        buildings: %{
          "0" => %{name: "Budynek A", area_m2: ""},
          "1" => %{name: "", area_m2: "1000"},
          "2" => %{name: "Budynek C", area_m2: "0"},
          "3" => %{name: "Budynek D", area_m2: "-5"}
        }
      }
    )
    |> render_submit()

    assert visible_step(view) == "step-2"
    assert field_error(view, "property_buildings_0_area_m2") == "Uzupełnij to pole"
    assert field_error(view, "property_buildings_1_name") == "Uzupełnij to pole"

    assert field_error(view, "property_buildings_2_area_m2") ==
             "Podaj powierzchnię większą od zera"

    assert field_error(view, "property_buildings_3_area_m2") ==
             "Podaj powierzchnię większą od zera"

    assert owner_properties(owner) == []

    view
    |> element("#property-form")
    |> render_submit(%{
      "property" => %{
        "name" => "Park",
        "buildings" => %{"0" => %{"name" => "Budynek A", "area_m2" => "dużo"}}
      }
    })

    assert field_error(view, "property_buildings_0_area_m2") == "Nieprawidłowa wartość"
    assert owner_properties(owner) == []
  end

  test "texts too long or with control characters are refused at their fields and nothing is stored",
       %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    view
    |> element("#property-form")
    |> render_submit(%{
      "property" => %{
        "name" => "Park",
        "headline" => String.duplicate("a", 91),
        "office_fit_out" => "Biura\u0007",
        "intended_use" => String.duplicate("a", 81),
        "buildings" => %{"0" => %{"name" => String.duplicate("a", 41), "area_m2" => "100"}}
      }
    })

    assert visible_step(view) == "step-2"
    assert field_error(view, "property_buildings_0_name") == "Najwyżej 40 znaków"
    assert field_error(view, "property_headline") == "Najwyżej 90 znaków"
    assert field_error(view, "property_office_fit_out") == "Usuń niedozwolone znaki"
    assert field_error(view, "property_intended_use") == "Najwyżej 80 znaków"
    assert owner_properties(owner) == []
  end

  test "a ninth building or a crafted list of fifty building pairs is refused and nothing is stored",
       %{conn: conn} do
    owner = owner_fixture()

    {:ok, view, _html} = conn |> log_in_user(user_fixture(%{owner: owner})) |> live(@new_path)

    for count <- [9, 50] do
      buildings =
        Map.new(1..count, fn index ->
          {Integer.to_string(index), %{"name" => "Budynek #{index}", "area_m2" => "1000"}}
        end)

      view
      |> element("#property-form")
      |> render_submit(%{"property" => %{"name" => "Park", "buildings" => buildings}})

      assert visible_step(view) == "step-2"
      assert text(view, "#buildings [data-role='buildings-error']") == "Najwyżej 8 budynków"
    end

    assert owner_properties(owner) == []
  end

  defp basics_without_location do
    %{
      name: "Park Opole",
      town: "Opole",
      voivodeship: "opolskie",
      status: "available",
      total_area_m2: "10000"
    }
  end

  defp owner_properties(owner) do
    Property
    |> from(as: :property)
    |> where([property: property], property.owner_id == ^owner.id)
    |> Repo.all()
  end

  defp photos_of(%Property{id: property_id}) do
    Photo
    |> from(as: :photo)
    |> where([photo: photo], photo.property_id == ^property_id)
    |> order_by([photo: photo], asc: photo.position)
    |> Repo.all()
  end

  defp unit_rows(%Property{id: property_id}) do
    Unit
    |> from(as: :unit)
    |> where([unit: unit], unit.property_id == ^property_id)
    |> order_by([unit: unit], asc: unit.position)
    |> select([unit: unit], %{
      label: unit.label,
      area_m2: unit.area_m2,
      status: unit.status,
      lease_end: unit.lease_end,
      position: unit.position
    })
    |> Repo.all()
  end

  defp visible_step(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("#property-form > fieldset:not(.hidden)")
    |> LazyHTML.attribute("id")
    |> Enum.join(",")
  end

  defp field_error(view, field_id), do: text(view, "##{field_id}-error")

  defp ids(view, selector) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(selector)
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
    |> squished_text()
  end

  defp texts(view, selector) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(selector)
    |> Enum.map(&squished_text/1)
  end

  defp squished_text(html) do
    html
    |> LazyHTML.text()
    |> String.split()
    |> Enum.join(" ")
  end
end
