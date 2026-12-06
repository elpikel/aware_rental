defmodule AwareRental.ReleaseTest do
  use AwareRental.DataCase, async: true

  import AwareRental.AccountsFixtures
  import ExUnit.CaptureIO
  import Swoosh.TestAssertions

  alias AwareRental.Accounts.User
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Owners.Owner
  alias AwareRental.Properties.Photo
  alias AwareRental.Properties.Property
  alias AwareRental.Properties.Unit
  alias AwareRental.Release
  alias AwareRental.SpaceRequests.SpaceRequest

  test "seeding example Properties in a release creates the 64 published Properties of 13 Owners and says so" do
    output = capture_io(fn -> Release.seed_example_properties() end)

    assert output ==
             "Dodano 64 przykładowych nieruchomości i #{example_photo_count()} zdjęć, uzupełniono dane 63; pozostałe już istniały (example Properties added: 64, photos: #{example_photo_count()}, details filled in: 63; the rest already existed).\n"

    assert Repo.aggregate(Property, :count) == 64
    assert Repo.aggregate(Owner, :count) == 13
    assert Repo.aggregate(Unit, :count) > 0
    assert Repo.all(from(property in Property, where: is_nil(property.published_at))) == []
  end

  test "seeding example Properties in a release creates no sign-in, Inquiry, Space Request, job or email" do
    capture_io(fn -> Release.seed_example_properties() end)

    assert Repo.aggregate(User, :count) == 0
    assert Repo.aggregate(Inquiry, :count) == 0
    assert Repo.aggregate(SpaceRequest, :count) == 0
    assert Repo.aggregate(Oban.Job, :count) == 0
    refute_email_sent()
  end

  test "seeding example Properties in a release gives them availability and completion dates" do
    capture_io(fn -> Release.seed_example_properties() end)

    assert Repo.all(
             from(property in Property,
               where: property.status == :available and is_nil(property.availability_confirmed_on)
             )
           ) == []

    assert Repo.all(
             from(property in Property,
               where:
                 property.status in [:under_construction, :planned] and
                   is_nil(property.completion_date)
             )
           ) == []
  end

  test "seeding example Properties in a release gives every one of them at least one stored photo" do
    capture_io(fn -> Release.seed_example_properties() end)

    properties = Property |> Repo.all() |> Repo.preload(:photos)

    assert Enum.all?(properties, &(&1.photos != []))
    assert Repo.aggregate(Photo, :count) == example_photo_count()

    for property <- properties, photo <- property.photos do
      assert :aware_rental
             |> Application.fetch_env!(:uploads_dir)
             |> Path.join(photo.storage_key)
             |> File.exists?()
    end
  end

  test "seeding example Properties in a release leaves a Property that already has photos as it is" do
    capture_io(fn -> Release.seed_example_properties() end)
    property = Repo.get_by!(Property, name: "Panattoni Park Pruszków VI")
    Repo.delete_all(from(photo in Photo, where: photo.property_id != ^property.id))
    kept = Repo.all(from(photo in Photo, where: photo.property_id == ^property.id))

    capture_io(fn -> Release.seed_example_properties() end)

    assert Repo.all(from(photo in Photo, where: photo.property_id == ^property.id)) == kept
    assert Repo.aggregate(Photo, :count) == example_photo_count()
  end

  test "seeding example Properties in a release gives every example its details" do
    capture_io(fn -> Release.seed_example_properties() end)

    incomplete =
      Property
      |> Repo.all()
      |> Enum.filter(fn property ->
        Enum.any?(
          [:address, :headline, :description, :clear_height_m, :column_grid, :floor_load_t_m2] ++
            [
              :fire_protection,
              :loading,
              :lighting,
              :office_fit_out,
              :intended_use,
              :property_type
            ],
          &is_nil(Map.fetch!(property, &1))
        ) or property.distances == []
      end)

    assert Enum.map(incomplete, & &1.name) == []
  end

  test "seeding example Properties in a release again fills only the details that are empty" do
    capture_io(fn -> Release.seed_example_properties() end)
    edited = Repo.get_by!(Property, name: "Exeter Park Wrocław")

    edited
    |> Ecto.Changeset.change(address: "ul. Własna 1, Wrocław", headline: nil, distances: [])
    |> Repo.update!()

    output = capture_io(fn -> Release.seed_example_properties() end)

    assert output =~ "details filled in: 1;"
    filled = Repo.get!(Property, edited.id)
    assert filled.address == "ul. Własna 1, Wrocław"
    assert filled.headline == edited.headline
    assert length(filled.distances) == length(edited.distances)
  end

  test "seeding example Properties in a release again brings back photos whose files were lost" do
    capture_io(fn -> Release.seed_example_properties() end)
    uploads_dir = Application.fetch_env!(:aware_rental, :uploads_dir)
    lost = Property |> Repo.get_by!(name: "Panattoni Park Stargard") |> Repo.preload(:photos)
    kept = Property |> Repo.get_by!(name: "Panattoni Park Tychy") |> Repo.preload(:photos)
    for photo <- lost.photos, do: File.rm!(Path.join(uploads_dir, photo.storage_key))

    output = capture_io(fn -> Release.seed_example_properties() end)

    assert output ==
             "Dodano 0 przykładowych nieruchomości i 2 zdjęć, uzupełniono dane 0; pozostałe już istniały (example Properties added: 0, photos: 2, details filled in: 0; the rest already existed).\n"

    restored = Repo.preload(lost, :photos, force: true).photos
    assert length(restored) == 2
    assert Enum.all?(restored, &File.exists?(Path.join(uploads_dir, &1.storage_key)))
    assert Repo.preload(kept, :photos, force: true).photos == kept.photos
  end

  test "seeding example Properties in a release a second time adds nothing and says so" do
    capture_io(fn -> Release.seed_example_properties() end)
    unit_ids = Unit |> Repo.all() |> Enum.map(& &1.id) |> Enum.sort()

    output = capture_io(fn -> Release.seed_example_properties() end)

    assert output ==
             "Dodano 0 przykładowych nieruchomości i 0 zdjęć, uzupełniono dane 0; pozostałe już istniały (example Properties added: 0, photos: 0, details filled in: 0; the rest already existed).\n"

    assert Repo.aggregate(Property, :count) == 64
    assert Repo.aggregate(Photo, :count) == example_photo_count()
    assert Unit |> Repo.all() |> Enum.map(& &1.id) |> Enum.sort() == unit_ids
  end

  test "seeding example Properties in a release leaves an Owner's own Properties alone" do
    owner = Repo.insert!(%Owner{name: "Panattoni"})

    {:ok, own_property} =
      AwareRental.Properties.create_published_property(owner, %{
        name: "Własny magazyn",
        town: "Radom",
        voivodeship: :mazowieckie,
        total_area_m2: 1000,
        status: :available,
        latitude: 51.4,
        longitude: 21.15
      })

    capture_io(fn -> Release.seed_example_properties() end)

    assert Repo.reload!(own_property) == own_property
    assert Repo.aggregate(Owner, :count) == 13
    assert Repo.aggregate(Property, :count) == 65
  end

  test "approving an Owner by email in a release sets the approval date, emails a set-password link and says so" do
    user = unapproved_user_fixture(%{email: "anna@firma.pl", password: nil})

    output = capture_io(fn -> Release.approve_owner("anna@firma.pl") end)

    assert output ==
             "Zatwierdzono anna@firma.pl; wysłano link do ustawienia hasła (approved, link sent).\n"

    assert %User{approved_at: %DateTime{}} = Repo.reload!(user)
    assert_received {:email, sent}
    assert sent.to == [{"", "anna@firma.pl"}]
    assert sent.subject == "Ustaw hasło do AwareRental"
    assert sent.text_body =~ "\n#{AwareRentalWeb.Endpoint.url()}/haslo/"
  end

  test "approving an already approved Owner without a password in a release sends a fresh link and says so" do
    user_fixture(%{email: "anna@firma.pl", password: nil})

    output = capture_io(fn -> Release.approve_owner("anna@firma.pl") end)

    assert output ==
             "anna@firma.pl był już zatwierdzony; wysłano nowy link do ustawienia hasła (already approved, new link sent).\n"

    assert_received {:email, %{subject: "Ustaw hasło do AwareRental"}}
  end

  test "approving an Owner who has a password in a release changes nothing and says so" do
    user_fixture(%{email: "anna@firma.pl"})

    output = capture_io(fn -> Release.approve_owner("anna@firma.pl") end)

    assert output ==
             "anna@firma.pl jest już zatwierdzony i ma hasło; nic nie zmieniono (already active, nothing changed).\n"

    refute_email_sent()
  end

  test "approving an unknown email in a release fails with a clear message and sends nothing" do
    assert_raise RuntimeError,
                 "Nie ma użytkownika z adresem nikt@firma.pl (no user with this email).",
                 fn -> Release.approve_owner("nikt@firma.pl") end

    refute_email_sent()
  end

  test "approving a malformed address in a release fails before any lookup and sends nothing" do
    for malformed <- [
          ~s{a"b@firma.pl},
          "a\#{1}@firma.pl",
          "anna@firma",
          "",
          String.duplicate("a", 155) <> "@firma.pl"
        ] do
      assert_raise RuntimeError, "Nieprawidłowy adres e-mail (invalid email).", fn ->
        Release.approve_owner(malformed)
      end
    end

    refute_email_sent()
  end

  defp example_photo_count do
    {photos_by_name, _bindings} = Code.eval_file("priv/repo/seeds/photos.exs")

    photos_by_name |> Map.values() |> Enum.map(&length/1) |> Enum.sum()
  end
end
