defmodule AwareRental.SpaceRequestsTest do
  use AwareRental.DataCase, async: true
  use Oban.Testing, repo: AwareRental.Repo

  import Swoosh.TestAssertions

  alias AwareRental.AccountsFixtures
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Inquiries.Message
  alias AwareRental.InquiriesFixtures
  alias AwareRental.Properties.Filter
  alias AwareRental.PropertiesFixtures
  alias AwareRental.SpaceRequests
  alias AwareRental.SpaceRequests.SpaceRequest
  alias AwareRental.SpaceRequestsFixtures
  alias AwareRental.Workers.DeliverSpaceRequestCopy
  alias AwareRental.Workers.MatchSpaceRequest

  @nbsp " "
  @sender {"AwareRental", "kontakt@awarerental.example"}
  @hostile ~s{<script>alert(1)</script> <img src=x onerror=alert(2)> "cudzysłów" & <!-- komentarz}
  @escaped_hostile "&lt;script&gt;alert(1)&lt;/script&gt; &lt;img src=x onerror=alert(2)&gt; &quot;cudzysłów&quot; &amp; &lt;!-- komentarz"

  test "a correctly filled Space Request is stored with every answer" do
    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "voivodeship" => "mazowieckie",
        "area_min_m2" => "5000",
        "area_max_m2" => "8000",
        "office_area_m2" => "200",
        "move_in" => "within_6_months",
        "lease_length" => "years_3_5",
        "property_type" => "big_box",
        "min_clear_height_m" => "10",
        "cold_storage" => "true",
        "heating" => "true",
        "food_grade" => "true",
        "high_power" => "true",
        "loading_docks" => "true",
        "other_requirements" => "Plac manewrowy\r\ndla 40 TIR-ów",
        "name" => "Anna Nowak",
        "company" => "Logistyka Sp. z o.o.",
        "email" => "anna@firma.pl",
        "phone" => "+48 (22) 600-100-200",
        "advisor_email" => "doradca@cbre.pl",
        "show_company" => "true"
      })

    assert {:ok, %SpaceRequest{id: space_request_id}} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert %SpaceRequest{
             voivodeship: :mazowieckie,
             area_min_m2: 5000,
             area_max_m2: 8000,
             office_area_m2: 200,
             move_in: :within_6_months,
             lease_length: :years_3_5,
             property_type: :big_box,
             min_clear_height_m: 10,
             cold_storage: true,
             heating: true,
             food_grade: true,
             high_power: true,
             loading_docks: true,
             other_requirements: "Plac manewrowy\r\ndla 40 TIR-ów",
             name: "Anna Nowak",
             company: "Logistyka Sp. z o.o.",
             email: "anna@firma.pl",
             phone: "+48 (22) 600-100-200",
             advisor_email: "doradca@cbre.pl",
             show_company: true
           } = Repo.get!(SpaceRequest, space_request_id)
  end

  test "a Space Request with only the required answers keeps the optional ones empty and the lease length undecided" do
    attrs =
      Map.take(SpaceRequestsFixtures.valid_space_request_attrs(), [
        "area_min_m2",
        "move_in",
        "name",
        "company",
        "email",
        "phone"
      ])

    assert {:ok, %SpaceRequest{id: space_request_id}} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert %SpaceRequest{
             voivodeship: nil,
             area_max_m2: nil,
             office_area_m2: nil,
             lease_length: :undecided,
             property_type: nil,
             min_clear_height_m: nil,
             cold_storage: false,
             heating: false,
             food_grade: false,
             high_power: false,
             loading_docks: false,
             other_requirements: nil,
             advisor_email: nil,
             show_company: true
           } = Repo.get!(SpaceRequest, space_request_id)
  end

  test "a Space Request without a Voivodeship is stored for the whole of Poland" do
    attrs = SpaceRequestsFixtures.valid_space_request_attrs(%{"voivodeship" => ""})

    assert {:ok, %SpaceRequest{id: space_request_id}} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert %SpaceRequest{voivodeship: nil} = Repo.get!(SpaceRequest, space_request_id)
  end

  test "choosing to show only the parameters records that Owners must not see the company name" do
    attrs = SpaceRequestsFixtures.valid_space_request_attrs(%{"show_company" => "false"})

    assert {:ok, %SpaceRequest{id: space_request_id}} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert %SpaceRequest{show_company: false} = Repo.get!(SpaceRequest, space_request_id)
  end

  test "without a choice the Space Request records that Owners may see the company name" do
    attrs = Map.delete(SpaceRequestsFixtures.valid_space_request_attrs(), "show_company")

    assert {:ok, %SpaceRequest{id: space_request_id}} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert %SpaceRequest{show_company: true} = Repo.get!(SpaceRequest, space_request_id)
  end

  test "text fields are stored trimmed and a blank adviser email is stored as none" do
    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "name" => "  Anna Nowak ",
        "company" => " Logistyka Sp. z o.o. ",
        "email" => " anna@firma.pl ",
        "phone" => " 600 100 200 ",
        "advisor_email" => "   "
      })

    assert {:ok, %SpaceRequest{id: space_request_id}} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert %SpaceRequest{
             name: "Anna Nowak",
             company: "Logistyka Sp. z o.o.",
             email: "anna@firma.pl",
             phone: "600 100 200",
             advisor_email: nil
           } = Repo.get!(SpaceRequest, space_request_id)
  end

  test "a stored Space Request enqueues the Tenant's copy and its matching, holding only its id, and matches and sends nothing at once" do
    owner = PropertiesFixtures.owner_fixture()
    AccountsFixtures.user_fixture(%{owner: owner})

    PropertiesFixtures.property_fixture(%{
      owner: owner,
      available_area_m2: 20_000,
      total_area_m2: 20_000
    })

    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "email" => "anna@firma.pl",
        "advisor_email" => "doradca@cbre.pl"
      })

    assert {:ok, %SpaceRequest{id: space_request_id}} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert [%Oban.Job{args: copy_args, queue: "mailers", max_attempts: 5}] =
             all_enqueued(worker: DeliverSpaceRequestCopy)

    assert [%Oban.Job{args: match_args, queue: "matching", max_attempts: 5}] =
             all_enqueued(worker: MatchSpaceRequest)

    assert copy_args == %{"space_request_id" => space_request_id}

    assert match_args == %{
             "space_request_id" => space_request_id,
             "panel_url" => InquiriesFixtures.panel_options().panel_url
           }

    refute inspect([copy_args, match_args]) =~ "@"
    assert Repo.aggregate(Inquiry, :count) == 0
    assert_no_email_sent()
  end

  test "a Space Request rolled back with its transaction leaves no jobs behind" do
    assert {:error, :rolled_back} =
             Repo.transaction(fn ->
               {:ok, _space_request} =
                 SpaceRequests.create_space_request(
                   SpaceRequestsFixtures.valid_space_request_attrs(),
                   InquiriesFixtures.panel_options()
                 )

               Repo.rollback(:rolled_back)
             end)

    assert Repo.aggregate(SpaceRequest, :count) == 0
    assert all_enqueued() == []
  end

  test "the Tenant gets a copy of the Space Request by email" do
    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "voivodeship" => "mazowieckie",
        "area_min_m2" => "5000",
        "area_max_m2" => "8000",
        "office_area_m2" => "200",
        "move_in" => "within_6_months",
        "lease_length" => "years_3_5",
        "property_type" => "big_box",
        "min_clear_height_m" => "10",
        "cold_storage" => "true",
        "food_grade" => "true",
        "loading_docks" => "true",
        "other_requirements" => "Plac manewrowy\ndla 40 TIR-ów",
        "name" => "Anna Nowak",
        "email" => "anna@firma.pl",
        "show_company" => "true"
      })

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(
      from: @sender,
      to: [{"", "anna@firma.pl"}],
      cc: [],
      bcc: [],
      subject: "Twoje zapotrzebowanie na AwareRental",
      text_body: """
      Dzień dobry Anna Nowak,

      dziękujemy za zgłoszenie zapotrzebowania. Właściciele z pasującą powierzchnią odpowiedzą na ten adres e-mail.

      Gdzie: województwo mazowieckie
      Powierzchnia magazynu: od 5#{@nbsp}000#{@nbsp}m² do 8#{@nbsp}000#{@nbsp}m²
      Biuro: 200#{@nbsp}m²
      Termin wprowadzenia: W ciągu 6 miesięcy
      Długość najmu: 3–5 lat
      Typ obiektu: Big box
      Wysokość składowania: od 10#{@nbsp}m
      Wymagania: Chłodnia, Standard spożywczy, Doki załadunkowe
      Inne wymagania:
      Plac manewrowy
      dla 40 TIR-ów

      Właściciele zobaczą nazwę Twojej firmy.

      Zespół AwareRental
      """
    )
  end

  test "a copy of a minimal Space Request for the whole of Poland names only what was asked and that the company name is hidden" do
    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "voivodeship" => "",
        "area_min_m2" => "2000",
        "move_in" => "now",
        "name" => "Jan Kowalski",
        "show_company" => "false"
      })

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(
      text_body: """
      Dzień dobry Jan Kowalski,

      dziękujemy za zgłoszenie zapotrzebowania. Właściciele z pasującą powierzchnią odpowiedzą na ten adres e-mail.

      Gdzie: Cała Polska
      Powierzchnia magazynu: od 2#{@nbsp}000#{@nbsp}m²
      Termin wprowadzenia: Od zaraz
      Długość najmu: Do ustalenia

      Właściciele zobaczą tylko parametry zapotrzebowania, bez nazwy firmy.

      Zespół AwareRental
      """
    )
  end

  test "the Tenant's copy has an HTML version with every given parameter and the other requirements" do
    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "voivodeship" => "mazowieckie",
        "area_min_m2" => "5000",
        "area_max_m2" => "8000",
        "office_area_m2" => "200",
        "move_in" => "within_6_months",
        "lease_length" => "years_3_5",
        "property_type" => "big_box",
        "min_clear_height_m" => "10",
        "cold_storage" => "true",
        "loading_docks" => "true",
        "other_requirements" => "Plac manewrowy\ndla 40 TIR-ów",
        "name" => "Anna Nowak",
        "email" => "anna@firma.pl",
        "show_company" => "true"
      })

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(fn email ->
      refute email.html_body =~ "<a href="
      assert email.subject == "Twoje zapotrzebowanie na AwareRental"
      assert email.text_body =~ "Gdzie: województwo mazowieckie"
      assert email.html_body =~ ~r{<h1[^>]*>Twoje zapotrzebowanie</h1>}
      assert email.html_body =~ ~r{<p[^>]*>Dzień dobry Anna Nowak,</p>}
      assert email.html_body =~ fact_row("Gdzie", "województwo mazowieckie")

      assert email.html_body =~
               fact_row(
                 "Powierzchnia magazynu",
                 "od 5#{@nbsp}000#{@nbsp}m² do 8#{@nbsp}000#{@nbsp}m²"
               )

      assert email.html_body =~ fact_row("Biuro", "200#{@nbsp}m²")
      assert email.html_body =~ fact_row("Termin wprowadzenia", "W ciągu 6 miesięcy")
      assert email.html_body =~ fact_row("Długość najmu", "3–5 lat")
      assert email.html_body =~ fact_row("Typ obiektu", "Big box")
      assert email.html_body =~ fact_row("Wysokość składowania", "od 10#{@nbsp}m")
      assert email.html_body =~ fact_row("Wymagania", "Chłodnia, Doki załadunkowe")

      assert email.html_body =~
               fact_row("Widoczność firmy", "Właściciele zobaczą nazwę Twojej firmy.")

      assert email.html_body =~ ~r{<p[^>]*>Inne wymagania</p>}
      assert email.html_body =~ ~r{Plac manewrowy\s*<br>dla 40 TIR-ów}
    end)
  end

  test "the HTML copy of a minimal Space Request leaves out the parameters that were not given" do
    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "voivodeship" => "",
        "area_min_m2" => "2000",
        "move_in" => "now",
        "show_company" => "false"
      })

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(fn email ->
      refute email.html_body =~ ">Biuro</td>"
      refute email.html_body =~ ">Typ obiektu</td>"
      refute email.html_body =~ ">Wysokość składowania</td>"
      refute email.html_body =~ ">Wymagania</td>"
      refute email.html_body =~ "Inne wymagania"
      assert email.html_body =~ fact_row("Gdzie", "Cała Polska")
      assert email.html_body =~ fact_row("Powierzchnia magazynu", "od 2#{@nbsp}000#{@nbsp}m²")
      assert email.html_body =~ fact_row("Długość najmu", "Do ustalenia")

      assert email.html_body =~
               fact_row(
                 "Widoczność firmy",
                 "Właściciele zobaczą tylko parametry zapotrzebowania, bez nazwy firmy."
               )
    end)
  end

  test "the Tenant's name and other requirements are escaped in the HTML copy" do
    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "name" => @hostile,
        "other_requirements" => @hostile
      })

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(fn email ->
      refute email.html_body =~ "<script"
      refute email.html_body =~ "<img"
      refute email.html_body =~ "<!--"
      assert email.html_body =~ "Dzień dobry #{@escaped_hostile},"
      assert email.html_body =~ ~r{<td[^>]*>\s*#{Regex.escape(@escaped_hostile)}\s*</td>}
    end)
  end

  test "a Space Request with an adviser email copies the email to the Tenant Advisor" do
    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "email" => "anna@firma.pl",
        "advisor_email" => "doradca@cbre.pl"
      })

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(to: [{"", "anna@firma.pl"}], cc: [{"", "doradca@cbre.pl"}], bcc: [])
  end

  test "a Space Request starts from the Search filters" do
    filter = %Filter{
      voivodeship: :slaskie,
      area: :from_5000,
      availability: :within_6_months,
      property_type: :light_production,
      clear_height: :from_10,
      cold_storage: true,
      heating: true,
      with_rent: true,
      sort: :rent
    }

    assert SpaceRequests.from_filter(filter) == %SpaceRequest{
             voivodeship: :slaskie,
             area_min_m2: 5000,
             move_in: :within_6_months,
             property_type: :light_production,
             min_clear_height_m: 10,
             cold_storage: true,
             heating: true
           }
  end

  test "a Space Request from no filters covers the whole of Poland from now with no minimum area" do
    assert SpaceRequests.from_filter(%Filter{}) == %SpaceRequest{
             voivodeship: nil,
             area_min_m2: nil,
             move_in: :now,
             property_type: nil,
             min_clear_height_m: nil,
             cold_storage: false,
             heating: false
           }
  end

  test "a Space Request missing name, company, work email, phone or minimum area is not stored and each field has an error" do
    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "name" => "",
        "company" => "  ",
        "email" => "",
        "phone" => "",
        "area_min_m2" => ""
      })

    assert {:error, changeset} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert errors_on(changeset) == %{
             name: ["Uzupełnij to pole"],
             company: ["Uzupełnij to pole"],
             email: ["Uzupełnij to pole"],
             phone: ["Uzupełnij to pole"],
             area_min_m2: ["Uzupełnij to pole"]
           }

    assert Repo.aggregate(SpaceRequest, :count) == 0
    assert_no_email_sent()
  end

  test "a missing move-in date is rejected" do
    changeset =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{"move_in" => ""})
      )

    assert errors_on(changeset) == %{move_in: ["Uzupełnij to pole"]}
  end

  test "a work email that is not an email address is not stored and the email field has an error" do
    attrs = SpaceRequestsFixtures.valid_space_request_attrs(%{"email" => "anna at firma.pl"})

    assert {:error, changeset} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert errors_on(changeset) == %{email: ["Podaj adres e-mail, np. jan@firma.pl"]}
    assert Repo.aggregate(SpaceRequest, :count) == 0
    assert_no_email_sent()
  end

  test "an adviser email that is not an email address is not stored and the adviser email field has an error" do
    attrs = SpaceRequestsFixtures.valid_space_request_attrs(%{"advisor_email" => "doradca@cbre"})

    assert {:error, changeset} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert errors_on(changeset) == %{advisor_email: ["Podaj adres e-mail, np. jan@firma.pl"]}
    assert Repo.aggregate(SpaceRequest, :count) == 0
    assert_no_email_sent()
  end

  test "a maximum area smaller than the minimum is not stored and the maximum has an error" do
    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "area_min_m2" => "5000",
        "area_max_m2" => "4999"
      })

    assert {:error, changeset} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert errors_on(changeset) == %{
             area_max_m2: ["Podaj wartość nie mniejszą niż powierzchnia od"]
           }

    assert Repo.aggregate(SpaceRequest, :count) == 0
    assert_no_email_sent()
  end

  test "a maximum area equal to the minimum is accepted" do
    changeset =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{
          "area_min_m2" => "5000",
          "area_max_m2" => "5000"
        })
      )

    assert changeset.valid?
  end

  test "a minimum area of 0 or above ten million square metres is rejected" do
    zero =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{"area_min_m2" => "0"})
      )

    too_big =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{"area_min_m2" => "10000001"})
      )

    assert errors_on(zero) == %{area_min_m2: ["Podaj powierzchnię większą od zera"]}
    assert errors_on(too_big) == %{area_min_m2: ["Ta powierzchnia jest zbyt duża"]}
  end

  test "a negative office area is rejected and an office area of 0 is accepted" do
    negative =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{"office_area_m2" => "-1"})
      )

    zero =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{"office_area_m2" => "0"})
      )

    assert errors_on(negative) == %{office_area_m2: ["Podaj powierzchnię nie mniejszą od zera"]}
    assert zero.valid?
  end

  test "a clear height other than 8, 10 or 12 metres is rejected" do
    changeset =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{"min_clear_height_m" => "9"})
      )

    assert errors_on(changeset) == %{min_clear_height_m: ["Nieprawidłowa wartość"]}
  end

  test "an unknown Voivodeship, move-in date, lease length or Property type is rejected" do
    changeset =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{
          "voivodeship" => "bawaria",
          "move_in" => "never",
          "lease_length" => "forever",
          "property_type" => "castle"
        })
      )

    assert errors_on(changeset) == %{
             voivodeship: ["Nieprawidłowa wartość"],
             move_in: ["Nieprawidłowa wartość"],
             lease_length: ["Nieprawidłowa wartość"],
             property_type: ["Nieprawidłowa wartość"]
           }
  end

  test "a phone with letters, too few or too many characters is rejected" do
    for phone <- ["600 abc 200", "600 10", String.duplicate("1", 21)] do
      changeset =
        SpaceRequests.change_space_request(
          %SpaceRequest{},
          SpaceRequestsFixtures.valid_space_request_attrs(%{"phone" => phone})
        )

      assert errors_on(changeset) == %{phone: ["Podaj numer telefonu, np. +48 600 100 200"]}
    end
  end

  test "a name with a line break and an extra header is not stored and no email is sent" do
    attrs = SpaceRequestsFixtures.valid_space_request_attrs(%{"name" => "Anna\r\nBcc: x@y.z"})

    assert {:error, changeset} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert errors_on(changeset) == %{name: ["Usuń niedozwolone znaki"]}
    assert Repo.aggregate(SpaceRequest, :count) == 0
    assert_no_email_sent()
  end

  test "a tab in the name or a zero-width character in the company is rejected" do
    changeset =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{
          "name" => "Anna\tNowak",
          "company" => "Logistyka​Sp. z o.o."
        })
      )

    assert errors_on(changeset) == %{
             name: ["Usuń niedozwolone znaki"],
             company: ["Usuń niedozwolone znaki"]
           }
  end

  test "other requirements accept line breaks but not other control characters" do
    with_line_breaks =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{
          "other_requirements" => "Doki\r\nRampa"
        })
      )

    with_tab =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{"other_requirements" => "Doki\tRampa"})
      )

    assert with_line_breaks.valid?
    assert errors_on(with_tab) == %{other_requirements: ["Usuń niedozwolone znaki"]}
  end

  test "name and company longer than 160 characters and other requirements longer than 2000 are rejected" do
    changeset =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{
          "name" => String.duplicate("a", 161),
          "company" => String.duplicate("a", 161),
          "other_requirements" => String.duplicate("a", 2001)
        })
      )

    assert errors_on(changeset) == %{
             name: ["Najwyżej 160 znaków"],
             company: ["Najwyżej 160 znaków"],
             other_requirements: ["Najwyżej 2000 znaków"]
           }
  end

  test "a blank lease length, requirement tick or company choice falls back to its default" do
    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "lease_length" => "",
        "cold_storage" => "",
        "show_company" => ""
      })

    assert {:ok, %SpaceRequest{id: space_request_id}} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert %SpaceRequest{lease_length: :undecided, cold_storage: false, show_company: true} =
             Repo.get!(SpaceRequest, space_request_id)
  end

  test "a null lease length, requirement tick or company choice is rejected instead of stored" do
    changeset =
      SpaceRequests.change_space_request(
        %SpaceRequest{},
        SpaceRequestsFixtures.valid_space_request_attrs(%{
          "lease_length" => nil,
          "cold_storage" => nil,
          "show_company" => nil
        })
      )

    assert errors_on(changeset) == %{
             lease_length: ["Uzupełnij to pole"],
             cold_storage: ["Uzupełnij to pole"],
             show_company: ["Uzupełnij to pole"]
           }
  end

  test "a stored Space Request becomes a new Inquiry on a published Property of the same Voivodeship with enough area" do
    owner = PropertiesFixtures.owner_fixture()

    property =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        voivodeship: :lodzkie,
        available_area_m2: 6_000
      })

    PropertiesFixtures.property_fixture(%{voivodeship: :slaskie, available_area_m2: 9_000})

    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "voivodeship" => "lodzkie",
        "area_min_m2" => "5000",
        "move_in" => "within_12_months",
        "name" => "Anna Nowak",
        "company" => "Logistyka Sp. z o.o.",
        "email" => "anna@firma.pl",
        "advisor_email" => "doradca@cbre.pl",
        "other_requirements" => "Plac manewrowy\r\ndla 40 TIR-ów"
      })

    assert {:ok, %SpaceRequest{id: space_request_id}} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :matching)
    Oban.drain_queue(queue: :mailers)

    assert [inquiry] = Repo.all(Inquiry) |> Repo.preload(:messages)

    assert %Inquiry{
             kind: :space_request,
             status: :new,
             name: "Anna Nowak",
             company: "Logistyka Sp. z o.o.",
             email: "anna@firma.pl",
             advisor_email: "doradca@cbre.pl",
             area_needed_m2: 5_000,
             move_in: :within_12_months,
             show_company: true
           } = inquiry

    assert inquiry.property_id == property.id
    assert inquiry.space_request_id == space_request_id

    assert [%Message{author: :tenant, body: "Plac manewrowy\r\ndla 40 TIR-ów", user_id: nil}] =
             inquiry.messages
  end

  test "a nationwide Space Request matches Properties in every Voivodeship" do
    lodz = PropertiesFixtures.property_fixture(%{voivodeship: :lodzkie})
    katowice = PropertiesFixtures.property_fixture(%{voivodeship: :slaskie})

    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "voivodeship" => "",
        "area_min_m2" => "1000"
      })

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :matching)

    assert inquiry_property_ids() == Enum.sort([lodz.id, katowice.id])
  end

  test "a Property without enough available area, or total area when the available area is unknown, is not matched" do
    PropertiesFixtures.property_fixture(%{available_area_m2: 4_999, total_area_m2: 50_000})

    total_only =
      PropertiesFixtures.property_fixture(%{available_area_m2: nil, total_area_m2: 5_000})

    PropertiesFixtures.property_fixture(%{available_area_m2: nil, total_area_m2: 4_000})

    attrs = SpaceRequestsFixtures.valid_space_request_attrs(%{"area_min_m2" => "5000"})

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :matching)

    assert inquiry_property_ids() == [total_only.id]
  end

  test "an Owner with several fitting Properties gets one Inquiry, on the smallest sufficient one, ties going by name" do
    owner = PropertiesFixtures.owner_fixture()
    PropertiesFixtures.property_fixture(%{owner: owner, name: "A Park", available_area_m2: 9_000})
    PropertiesFixtures.property_fixture(%{owner: owner, name: "C Park", available_area_m2: 6_000})

    best =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        name: "B Park",
        available_area_m2: 6_000
      })

    PropertiesFixtures.property_fixture(%{owner: owner, name: "D Park", available_area_m2: 4_000})

    attrs = SpaceRequestsFixtures.valid_space_request_attrs(%{"area_min_m2" => "5000"})

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :matching)

    assert inquiry_property_ids() == [best.id]
  end

  test "each matching Owner gets an Inquiry and an Owner without matching space gets none" do
    first = PropertiesFixtures.property_fixture(%{available_area_m2: 6_000})
    second = PropertiesFixtures.property_fixture(%{available_area_m2: 8_000})
    PropertiesFixtures.property_fixture(%{available_area_m2: 2_000})

    attrs = SpaceRequestsFixtures.valid_space_request_attrs(%{"area_min_m2" => "5000"})

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :matching)

    assert inquiry_property_ids() == Enum.sort([first.id, second.id])
  end

  test "a draft Property is never matched" do
    PropertiesFixtures.draft_property_fixture(%{
      voivodeship: :mazowieckie,
      total_area_m2: 50_000,
      available_area_m2: 50_000
    })

    attrs = SpaceRequestsFixtures.valid_space_request_attrs(%{"area_min_m2" => "1000"})

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert Repo.aggregate(Inquiry, :count) == 0
  end

  test "a Space Request without a match is stored and creates no Inquiry" do
    PropertiesFixtures.property_fixture(%{voivodeship: :slaskie})

    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{"voivodeship" => "lubuskie"})

    assert {:ok, %SpaceRequest{id: space_request_id}} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    assert Repo.get!(SpaceRequest, space_request_id)
    assert Repo.aggregate(Inquiry, :count) == 0
  end

  test "a hidden company is copied to the Inquiry and the Owner's email shows Firma ukryta without the Tenant's name or email" do
    owner = PropertiesFixtures.owner_fixture()
    owner_user = AccountsFixtures.user_fixture(%{owner: owner})

    PropertiesFixtures.property_fixture(%{
      owner: owner,
      name: "Park Łódź",
      available_area_m2: 6_000
    })

    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "area_min_m2" => "5000",
        "move_in" => "now",
        "name" => "Anna Tajna",
        "company" => "Tajna Firma Sp. z o.o.",
        "email" => "anna@tajna.pl",
        "show_company" => "false",
        "other_requirements" => ""
      })

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :matching)
    Oban.drain_queue(queue: :mailers)

    assert [%Inquiry{show_company: false}] = Repo.all(Inquiry)

    assert [owner_email] =
             Enum.filter(sent_emails(), &(&1.to == [{"", owner_user.email}]))

    assert owner_email.subject == "Nowe zapytanie: Park Łódź"
    assert owner_email.reply_to == nil
    assert owner_email.headers == %{}

    assert owner_email.text_body == """
           Dzień dobry,

           jest nowe zapytanie o Park Łódź.

           Źródło: Zapotrzebowanie
           Potrzebna powierzchnia: 5#{@nbsp}000#{@nbsp}m²
           Termin wprowadzenia: Od zaraz
           Długość najmu: Do ustalenia
           Firma: Firma ukryta

           Odpowiedz w panelu: http://localhost:4002/panel/zapytania

           Zespół AwareRental
           """

    refute owner_email.text_body =~ "Tajna"
    refute owner_email.text_body =~ "anna@tajna.pl"
    assert owner_email.html_body =~ fact_row("Firma", "Firma ukryta")
    refute owner_email.html_body =~ "Tajna"
    refute owner_email.html_body =~ "anna@tajna.pl"
  end

  test "the Tenant's copy is sent before the matched Owners' emails" do
    owner = PropertiesFixtures.owner_fixture()
    owner_user = AccountsFixtures.user_fixture(%{owner: owner})
    PropertiesFixtures.property_fixture(%{owner: owner, available_area_m2: 6_000})

    attrs =
      SpaceRequestsFixtures.valid_space_request_attrs(%{
        "area_min_m2" => "5000",
        "email" => "anna@firma.pl"
      })

    assert {:ok, _space_request} =
             SpaceRequests.create_space_request(attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :matching)
    Oban.drain_queue(queue: :mailers)

    assert Enum.map(sent_emails(), & &1.to) == [
             [{"", "anna@firma.pl"}],
             [{"", owner_user.email}]
           ]
  end

  test "the demand summary gives each group's shares of the period's requests as whole percentages" do
    now = ~U[2026-12-05 12:00:00Z]
    yesterday = DateTime.add(now, -1, :day)

    for attrs <- [
          %{
            "voivodeship" => "mazowieckie",
            "area_min_m2" => "1500",
            "move_in" => "now",
            "cold_storage" => "true",
            "food_grade" => "true"
          },
          %{
            "voivodeship" => "mazowieckie",
            "area_min_m2" => "2000",
            "move_in" => "within_6_months",
            "cold_storage" => "true"
          },
          %{
            "voivodeship" => "mazowieckie",
            "area_min_m2" => "4999",
            "move_in" => "within_6_months",
            "loading_docks" => "true",
            "property_type" => "light_production"
          },
          %{
            "voivodeship" => "slaskie",
            "area_min_m2" => "5000",
            "move_in" => "within_12_months",
            "heating" => "true"
          },
          %{
            "voivodeship" => "",
            "area_min_m2" => "10000",
            "move_in" => "later",
            "cold_storage" => "true"
          },
          %{"voivodeship" => "dolnoslaskie", "area_min_m2" => "9999", "move_in" => "now"},
          %{"voivodeship" => "lodzkie", "area_min_m2" => "3000", "move_in" => "now"},
          %{
            "voivodeship" => "pomorskie",
            "area_min_m2" => "12000",
            "move_in" => "later",
            "high_power" => "true"
          }
        ] do
      space_request_at(attrs, yesterday)
    end

    assert SpaceRequests.demand_summary(%{voivodeship: nil, period: :days_30}, now) == %{
             total: 8,
             enough?: true,
             groups: [
               %{
                 key: :voivodeship,
                 rows: [
                   %{label_key: :mazowieckie, count: 3, percent: 38},
                   %{label_key: :dolnoslaskie, count: 1, percent: 13},
                   %{label_key: :lodzkie, count: 1, percent: 13},
                   %{label_key: :pomorskie, count: 1, percent: 13},
                   %{label_key: :nationwide, count: 1, percent: 13},
                   %{label_key: :other, count: 1, percent: 13}
                 ]
               },
               %{
                 key: :area,
                 rows: [
                   %{label_key: :under_2000, count: 1, percent: 13},
                   %{label_key: :from_2000_to_4999, count: 3, percent: 38},
                   %{label_key: :from_5000_to_9999, count: 2, percent: 25},
                   %{label_key: :from_10000, count: 2, percent: 25}
                 ]
               },
               %{
                 key: :move_in,
                 rows: [
                   %{label_key: :now, count: 3, percent: 38},
                   %{label_key: :within_6_months, count: 2, percent: 25},
                   %{label_key: :within_12_months, count: 1, percent: 13},
                   %{label_key: :later, count: 2, percent: 25}
                 ]
               },
               %{
                 key: :requirement,
                 rows: [
                   %{label_key: :cold_storage, count: 3, percent: 38},
                   %{label_key: :heating, count: 1, percent: 13},
                   %{label_key: :food_grade, count: 1, percent: 13},
                   %{label_key: :high_power, count: 1, percent: 13},
                   %{label_key: :loading_docks, count: 1, percent: 13}
                 ]
               }
             ]
           }
  end

  test "demand shares round to the nearest whole percent and leave out requirements nobody asked for" do
    now = ~U[2026-12-05 12:00:00Z]

    for area <- ["500", "1000", "1200", "1500", "20000", "25000"] do
      space_request_at(
        %{"area_min_m2" => area, "heating" => "true"},
        DateTime.add(now, -1, :hour)
      )
    end

    space_request_at(%{"area_min_m2" => "700"}, DateTime.add(now, -40, :day))

    summary = SpaceRequests.demand_summary(%{voivodeship: nil, period: :days_30}, now)

    assert summary.total == 6

    assert [_voivodeship, %{key: :area, rows: area_rows}, _move_in, requirement] = summary.groups
    assert Enum.map(area_rows, & &1.percent) == [67, 0, 0, 33]

    assert requirement == %{
             key: :requirement,
             rows: [%{label_key: :heating, count: 6, percent: 100}]
           }
  end

  test "each period counts the requests created from its start up to now, its first moment included" do
    now = ~U[2026-12-05 12:00:00Z]
    space_request_at(%{}, DateTime.add(now, -30, :day))
    space_request_at(%{}, DateTime.add(now, -30 * 86_400 - 1, :second))
    space_request_at(%{}, DateTime.add(now, -90 * 86_400 - 1, :second))
    space_request_at(%{}, ~U[2025-12-05 12:00:00Z])
    space_request_at(%{}, ~U[2025-12-05 11:59:59Z])
    space_request_at(%{}, DateTime.add(now, 1, :second))

    totals =
      Map.new([:days_30, :days_90, :months_12], fn period ->
        {period, SpaceRequests.demand_summary(%{voivodeship: nil, period: period}, now).total}
      end)

    assert totals == %{days_30: 1, days_90: 2, months_12: 4}
  end

  test "a Voivodeship filter counts that Voivodeship's requests and the nationwide ones, shown as their own row" do
    now = ~U[2026-12-05 12:00:00Z]
    yesterday = DateTime.add(now, -1, :day)

    for voivodeship <- ["mazowieckie", "mazowieckie", "mazowieckie", "", "", "slaskie"] do
      space_request_at(%{"voivodeship" => voivodeship}, yesterday)
    end

    summary = SpaceRequests.demand_summary(%{voivodeship: :mazowieckie, period: :days_30}, now)

    assert summary.total == 5

    assert hd(summary.groups) == %{
             key: :voivodeship,
             rows: [
               %{label_key: :mazowieckie, count: 3, percent: 60},
               %{label_key: :nationwide, count: 2, percent: 40}
             ]
           }
  end

  test "without requests in the period or the Voivodeship the demand summary has no groups" do
    now = ~U[2026-12-05 12:00:00Z]

    assert SpaceRequests.demand_summary(%{voivodeship: nil, period: :days_30}, now) ==
             %{total: 0, enough?: false, groups: []}

    space_request_at(%{"voivodeship" => "slaskie"}, DateTime.add(now, -1, :day))
    space_request_at(%{"voivodeship" => "mazowieckie"}, DateTime.add(now, -31, :day))

    assert SpaceRequests.demand_summary(%{voivodeship: :mazowieckie, period: :days_30}, now) ==
             %{total: 0, enough?: false, groups: []}
  end

  test "with 4 requests in the period the demand summary hides the shares, with 5 it shows them" do
    now = ~U[2026-12-05 12:00:00Z]

    for _request <- 1..4 do
      space_request_at(%{"area_min_m2" => "1500"}, DateTime.add(now, -1, :day))
    end

    assert SpaceRequests.demand_summary(%{voivodeship: nil, period: :days_30}, now) ==
             %{total: 4, enough?: false, groups: []}

    space_request_at(%{"area_min_m2" => "1500"}, DateTime.add(now, -1, :day))

    summary = SpaceRequests.demand_summary(%{voivodeship: nil, period: :days_30}, now)

    assert %{total: 5, enough?: true} = summary
    assert Enum.map(summary.groups, & &1.key) == [:voivodeship, :area, :move_in, :requirement]
  end

  test "the period and the Voivodeship are read from the address, unknown values giving the defaults" do
    assert SpaceRequests.period_from_param("days_90") == :days_90
    assert SpaceRequests.period_from_param("months_12") == :months_12

    for param <- [nil, "", "days_7", ["days_90"], "DAYS_90"] do
      assert SpaceRequests.period_from_param(param) == :days_30
    end

    assert SpaceRequests.voivodeship_from_param("mazowieckie") == :mazowieckie

    for param <- [nil, "", "nope", %{"a" => 1}, "Mazowieckie"] do
      assert SpaceRequests.voivodeship_from_param(param) == nil
    end
  end

  defp space_request_at(attrs, inserted_at) do
    %SpaceRequest{}
    |> SpaceRequest.changeset(SpaceRequestsFixtures.valid_space_request_attrs(attrs))
    |> Ecto.Changeset.put_change(:inserted_at, inserted_at)
    |> Repo.insert!()
  end

  defp inquiry_property_ids do
    Inquiry
    |> from(as: :inquiry)
    |> select([inquiry: inquiry], inquiry.property_id)
    |> order_by([inquiry: inquiry], asc: inquiry.property_id)
    |> Repo.all()
  end

  defp fact_row(label, value),
    do: ~r{>#{Regex.escape(label)}</td>\s*<td[^>]*>#{Regex.escape(value)}</td>}

  defp sent_emails do
    receive do
      {:email, email} -> [email | sent_emails()]
    after
      0 -> []
    end
  end
end
