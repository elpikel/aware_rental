defmodule AwareRental.InquiriesTest do
  use AwareRental.DataCase, async: true
  use Oban.Testing, repo: AwareRental.Repo

  import Swoosh.TestAssertions

  alias AwareRental.Accounts.Scope
  alias AwareRental.AccountsFixtures
  alias AwareRental.Inquiries
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Inquiries.Message
  alias AwareRental.InquiriesFixtures
  alias AwareRental.Properties.Filter
  alias AwareRental.PropertiesFixtures
  alias AwareRental.SpaceRequests.SpaceRequest
  alias AwareRental.Workers.DeliverInquiryEmail

  @nbsp " "
  @sender {"AwareRental", "kontakt@awarerental.example"}
  @panel_url "http://localhost:4002/panel/zapytania"
  @hostile ~s{<script>alert(1)</script> <img src=x onerror=alert(2)> "cudzysłów" & <!-- komentarz}
  @escaped_hostile "&lt;script&gt;alert(1)&lt;/script&gt; &lt;img src=x onerror=alert(2)&gt; &quot;cudzysłów&quot; &amp; &lt;!-- komentarz"

  test "the Owner's Inquiry counts cover all Inquiries on the Owner's Properties, those that reached qualification, visits included, and the site visits" do
    owner = PropertiesFixtures.owner_fixture()
    scope = AccountsFixtures.scope_fixture(%{owner: owner})
    first = PropertiesFixtures.property_fixture(%{owner: owner})
    second = PropertiesFixtures.property_fixture(%{owner: owner})
    foreign = PropertiesFixtures.property_fixture()

    for status <- [:new, :qualified, :qualified, :visit] do
      InquiriesFixtures.inquiry_fixture(first, status)
    end

    InquiriesFixtures.inquiry_fixture(second, :visit)
    InquiriesFixtures.inquiry_fixture(second, :closed)
    InquiriesFixtures.inquiry_fixture(foreign, :qualified)
    InquiriesFixtures.inquiry_fixture(foreign, :visit)

    assert Inquiries.owner_counts(scope) == %{inquiries: 6, qualified: 4, visits: 2}
  end

  test "an Inquiry cannot be made for a draft" do
    draft = PropertiesFixtures.draft_property_fixture()

    assert_raise FunctionClauseError, fn ->
      Inquiries.create_inquiry(
        draft,
        InquiriesFixtures.valid_inquiry_attrs(),
        InquiriesFixtures.panel_options()
      )
    end

    assert Repo.aggregate(Inquiry, :count) == 0
  end

  test "an Owner without Inquiries has zero counts" do
    PropertiesFixtures.property_fixture() |> InquiriesFixtures.inquiry_fixture(:visit)

    assert Inquiries.owner_counts(AccountsFixtures.scope_fixture()) ==
             %{inquiries: 0, qualified: 0, visits: 0}
  end

  test "a correctly filled Inquiry is stored for the Property with status new and kind message" do
    property = PropertiesFixtures.property_fixture()

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "name" => "Anna Nowak",
        "company" => "Logistyka Sp. z o.o.",
        "email" => "anna@firma.pl",
        "area_needed_m2" => "2380",
        "move_in" => "within_6_months",
        "advisor_email" => "doradca@cbre.pl"
      })

    assert {:ok, %Inquiry{id: inquiry_id}} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert %Inquiry{
             property_id: property_id,
             kind: :message,
             status: :new,
             name: "Anna Nowak",
             company: "Logistyka Sp. z o.o.",
             email: "anna@firma.pl",
             area_needed_m2: 2380,
             move_in: :within_6_months,
             advisor_email: "doradca@cbre.pl"
           } = Repo.get!(Inquiry, inquiry_id)

    assert property_id == property.id
  end

  test "a visit request is stored with kind visit request" do
    property = PropertiesFixtures.property_fixture()
    attrs = InquiriesFixtures.valid_inquiry_attrs(%{"kind" => "visit_request"})

    assert {:ok, %Inquiry{id: inquiry_id}} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert %Inquiry{kind: :visit_request, status: :new} = Repo.get!(Inquiry, inquiry_id)
  end

  test "an Inquiry without a kind is stored as a message" do
    property = PropertiesFixtures.property_fixture()
    attrs = Map.delete(InquiriesFixtures.valid_inquiry_attrs(), "kind")

    assert {:ok, %Inquiry{kind: :message}} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())
  end

  test "an Inquiry missing name, company, email, area or move-in date is not stored and each field has an error" do
    property = PropertiesFixtures.property_fixture()

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "name" => "",
        "company" => "  ",
        "email" => "",
        "area_needed_m2" => "",
        "move_in" => ""
      })

    assert {:error, changeset} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert errors_on(changeset) == %{
             name: ["Uzupełnij to pole"],
             company: ["Uzupełnij to pole"],
             email: ["Uzupełnij to pole"],
             area_needed_m2: ["Uzupełnij to pole"],
             move_in: ["Uzupełnij to pole"]
           }

    assert Repo.aggregate(Inquiry, :count) == 0
    assert_no_email_sent()
  end

  test "an email that is not an email address is not stored and the email field has an error" do
    property = PropertiesFixtures.property_fixture()
    attrs = InquiriesFixtures.valid_inquiry_attrs(%{"email" => "anna at firma.pl"})

    assert {:error, changeset} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert errors_on(changeset) == %{email: ["Podaj adres e-mail, np. jan@firma.pl"]}
    assert Repo.aggregate(Inquiry, :count) == 0
    assert_no_email_sent()
  end

  test "an adviser email that is not an email address is not stored and the adviser email field has an error" do
    property = PropertiesFixtures.property_fixture()
    attrs = InquiriesFixtures.valid_inquiry_attrs(%{"advisor_email" => "doradca@cbre"})

    assert {:error, changeset} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert errors_on(changeset) == %{advisor_email: ["Podaj adres e-mail, np. jan@firma.pl"]}
    assert Repo.aggregate(Inquiry, :count) == 0
    assert_no_email_sent()
  end

  test "an area of 0 is not stored and the area field has an error" do
    property = PropertiesFixtures.property_fixture()
    attrs = InquiriesFixtures.valid_inquiry_attrs(%{"area_needed_m2" => "0"})

    assert {:error, changeset} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert errors_on(changeset) == %{area_needed_m2: ["Podaj powierzchnię większą od zera"]}
    assert Repo.aggregate(Inquiry, :count) == 0
    assert_no_email_sent()
  end

  test "a negative area is rejected" do
    changeset =
      Inquiries.change_inquiry(
        %Inquiry{},
        InquiriesFixtures.valid_inquiry_attrs(%{"area_needed_m2" => "-5"})
      )

    assert errors_on(changeset) == %{area_needed_m2: ["Podaj powierzchnię większą od zera"]}
  end

  test "an area above ten million square metres is rejected" do
    accepted =
      Inquiries.change_inquiry(
        %Inquiry{},
        InquiriesFixtures.valid_inquiry_attrs(%{"area_needed_m2" => "10000000"})
      )

    rejected =
      Inquiries.change_inquiry(
        %Inquiry{},
        InquiriesFixtures.valid_inquiry_attrs(%{"area_needed_m2" => "10000001"})
      )

    assert accepted.valid?
    assert errors_on(rejected) == %{area_needed_m2: ["Ta powierzchnia jest zbyt duża"]}
  end

  test "an area that is not a whole number is rejected" do
    changeset =
      Inquiries.change_inquiry(
        %Inquiry{},
        InquiriesFixtures.valid_inquiry_attrs(%{"area_needed_m2" => "dużo"})
      )

    assert errors_on(changeset) == %{area_needed_m2: ["Nieprawidłowa wartość"]}
  end

  test "an unknown move-in date or kind is rejected" do
    changeset =
      Inquiries.change_inquiry(
        %Inquiry{},
        InquiriesFixtures.valid_inquiry_attrs(%{"move_in" => "never", "kind" => "call"})
      )

    assert errors_on(changeset) == %{
             move_in: ["Nieprawidłowa wartość"],
             kind: ["Nieprawidłowa wartość"]
           }
  end

  test "name, company and emails longer than 160 characters are rejected" do
    long_text = String.duplicate("a", 161)
    long_email = String.duplicate("a", 152) <> "@firma.pl"

    changeset =
      Inquiries.change_inquiry(
        %Inquiry{},
        InquiriesFixtures.valid_inquiry_attrs(%{
          "name" => long_text,
          "company" => long_text,
          "email" => long_email,
          "advisor_email" => long_email
        })
      )

    assert errors_on(changeset) == %{
             name: ["Najwyżej 160 znaków"],
             company: ["Najwyżej 160 znaków"],
             email: ["Najwyżej 160 znaków"],
             advisor_email: ["Najwyżej 160 znaków"]
           }
  end

  test "a name with a line break and an extra header is not stored and no email is sent" do
    property = PropertiesFixtures.property_fixture()
    attrs = InquiriesFixtures.valid_inquiry_attrs(%{"name" => "Anna\r\nBcc: x@y.z"})

    assert {:error, changeset} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert errors_on(changeset) == %{name: ["Usuń niedozwolone znaki"]}
    assert Repo.aggregate(Inquiry, :count) == 0
    assert_no_email_sent()
  end

  test "a company with a line break and an extra header is not stored and no email is sent" do
    property = PropertiesFixtures.property_fixture()
    attrs = InquiriesFixtures.valid_inquiry_attrs(%{"company" => "Anna\r\nBcc: x@y.z"})

    assert {:error, changeset} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert errors_on(changeset) == %{company: ["Usuń niedozwolone znaki"]}
    assert Repo.aggregate(Inquiry, :count) == 0
    assert_no_email_sent()
  end

  test "a tab in the name or a zero-width character in the company is rejected" do
    changeset =
      Inquiries.change_inquiry(
        %Inquiry{},
        InquiriesFixtures.valid_inquiry_attrs(%{
          "name" => "Anna\tNowak",
          "company" => "Logistyka​Sp. z o.o."
        })
      )

    assert errors_on(changeset) == %{
             name: ["Usuń niedozwolone znaki"],
             company: ["Usuń niedozwolone znaki"]
           }
  end

  test "an email with a zero-width character is rejected" do
    changeset =
      Inquiries.change_inquiry(
        %Inquiry{},
        InquiriesFixtures.valid_inquiry_attrs(%{"email" => "anna​@firma.pl"})
      )

    assert errors_on(changeset) == %{email: ["Podaj adres e-mail, np. jan@firma.pl"]}
  end

  test "the confirmation subject leaves out control characters in a Property name stored before names were checked" do
    property =
      PropertiesFixtures.property_fixture()
      |> Ecto.Changeset.change(name: "Alfa Park\r\nBcc: x@y.z")
      |> Repo.update!()

    assert {:ok, _inquiry} =
             Inquiries.create_inquiry(
               property,
               InquiriesFixtures.valid_inquiry_attrs(),
               InquiriesFixtures.panel_options()
             )

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(subject: "Twoje zapytanie o Alfa ParkBcc: x@y.z")
  end

  test "text fields are stored trimmed and a blank adviser email is stored as none" do
    property = PropertiesFixtures.property_fixture()

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "name" => "  Anna Nowak ",
        "company" => " Logistyka Sp. z o.o.  ",
        "email" => " anna@firma.pl ",
        "advisor_email" => "   "
      })

    assert {:ok, %Inquiry{id: inquiry_id}} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert %Inquiry{
             name: "Anna Nowak",
             company: "Logistyka Sp. z o.o.",
             email: "anna@firma.pl",
             advisor_email: nil
           } = Repo.get!(Inquiry, inquiry_id)
  end

  test "attrs cannot set the status or move the Inquiry to another Property" do
    property = PropertiesFixtures.property_fixture()
    other_property = PropertiesFixtures.property_fixture()

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "status" => "closed",
        "property_id" => Integer.to_string(other_property.id)
      })

    assert {:ok, %Inquiry{id: inquiry_id}} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert %Inquiry{status: :new, property_id: property_id} = Repo.get!(Inquiry, inquiry_id)
    assert property_id == property.id
  end

  test "sending an Inquiry enqueues the Tenant's confirmation and one notification per approved Owner user, holding only ids, and sends nothing at once" do
    owner = PropertiesFixtures.owner_fixture()
    first = AccountsFixtures.user_fixture(%{owner: owner})
    second = AccountsFixtures.user_fixture(%{owner: owner})
    AccountsFixtures.unapproved_user_fixture(%{owner: owner})
    AccountsFixtures.user_fixture()
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "email" => "anna@firma.pl",
        "advisor_email" => "doradca@cbre.pl",
        "message" => "Czy jest rampa?"
      })

    assert {:ok, %Inquiry{id: inquiry_id}} =
             Inquiries.create_inquiry(property, attrs, %{panel_url: @panel_url})

    jobs = all_enqueued(worker: DeliverInquiryEmail)

    assert Enum.sort(Enum.map(jobs, & &1.args)) ==
             Enum.sort([
               %{"inquiry_id" => inquiry_id, "email" => "tenant_confirmation"},
               %{
                 "inquiry_id" => inquiry_id,
                 "email" => "owner_notification",
                 "user_id" => first.id,
                 "panel_url" => @panel_url
               },
               %{
                 "inquiry_id" => inquiry_id,
                 "email" => "owner_notification",
                 "user_id" => second.id,
                 "panel_url" => @panel_url
               }
             ])

    assert Enum.all?(jobs, &(&1.queue == "mailers" and &1.max_attempts == 5))
    refute Enum.any?(jobs, &(inspect(&1.args) =~ "@"))
    assert_no_email_sent()
  end

  test "an Inquiry rolled back with its transaction leaves no email jobs behind" do
    owner = PropertiesFixtures.owner_fixture()
    AccountsFixtures.user_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    assert {:error, :rolled_back} =
             Repo.transaction(fn ->
               {:ok, _inquiry} =
                 Inquiries.create_inquiry(
                   property,
                   InquiriesFixtures.valid_inquiry_attrs(),
                   InquiriesFixtures.panel_options()
                 )

               Repo.rollback(:rolled_back)
             end)

    assert Repo.aggregate(Inquiry, :count) == 0
    assert all_enqueued() == []
  end

  test "an invalid Inquiry enqueues no email job" do
    property = PropertiesFixtures.property_fixture()
    attrs = InquiriesFixtures.valid_inquiry_attrs(%{"email" => "anna@firma"})

    assert {:error, _changeset} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert all_enqueued() == []
  end

  test "the Tenant gets a confirmation email naming the Property and what they asked for" do
    owner = PropertiesFixtures.owner_fixture(%{name: "Panattoni"})

    property =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        name: "Panattoni Park Pruszków VI",
        town: "Pruszków"
      })

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "name" => "Anna Nowak",
        "email" => "anna@firma.pl",
        "area_needed_m2" => "2380",
        "move_in" => "within_6_months"
      })

    assert {:ok, _inquiry} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(
      from: @sender,
      to: [{"", "anna@firma.pl"}],
      cc: [],
      subject: "Twoje zapytanie o Panattoni Park Pruszków VI",
      text_body: """
      Dzień dobry Anna Nowak,

      dziękujemy za zapytanie o Panattoni Park Pruszków VI (Pruszków).

      Potrzebna powierzchnia: 2#{@nbsp}380#{@nbsp}m²
      Termin wprowadzenia: W ciągu 6 miesięcy

      Twoja wiadomość trafiła do działu najmu Panattoni. Odpowiedź przyjdzie na ten adres e-mail.

      Zespół AwareRental
      """
    )
  end

  test "a visit request confirmation names the visit in its subject and body" do
    owner = PropertiesFixtures.owner_fixture(%{name: "Prologis"})

    property =
      PropertiesFixtures.property_fixture(%{owner: owner, name: "Prologis Park Błonie"})

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "kind" => "visit_request",
        "name" => "Jan Kowalski",
        "email" => "jan@firma.pl"
      })

    assert {:ok, _inquiry} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(
      to: [{"", "jan@firma.pl"}],
      subject: "Twoja prośba o wizytę: Prologis Park Błonie",
      text_body:
        ~r/dziękujemy za prośbę o wizytę w nieruchomości Prologis Park Błonie \(Warszawa\)\./
    )
  end

  test "an Inquiry with an adviser email copies the confirmation to the Tenant Advisor" do
    property = PropertiesFixtures.property_fixture()

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "name" => "Anna Nowak",
        "email" => "anna@firma.pl",
        "advisor_email" => "doradca@cbre.pl"
      })

    assert {:ok, _inquiry} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(
      to: [{"", "anna@firma.pl"}],
      cc: [{"", "doradca@cbre.pl"}]
    )
  end

  test "an Inquiry without an adviser email sends the confirmation to the Tenant only" do
    property = PropertiesFixtures.property_fixture()

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "name" => "Anna Nowak",
        "email" => "anna@firma.pl",
        "advisor_email" => ""
      })

    assert {:ok, _inquiry} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(to: [{"", "anna@firma.pl"}], cc: [], bcc: [])
  end

  test "a prefilled Inquiry holds the Property's available area and the move-in date of the search" do
    property = PropertiesFixtures.property_fixture(%{available_area_m2: 2_380})

    assert %Inquiry{area_needed_m2: 2_380, move_in: :now} =
             Inquiries.prefilled_inquiry(property, %Filter{})

    assert %Inquiry{area_needed_m2: 2_380, move_in: :within_6_months} =
             Inquiries.prefilled_inquiry(property, %Filter{availability: :within_6_months})
  end

  test "a prefilled Inquiry for a Property without available area leaves the area empty" do
    property = PropertiesFixtures.property_fixture(%{available_area_m2: nil})

    assert %Inquiry{area_needed_m2: nil} = Inquiries.prefilled_inquiry(property, %Filter{})
  end

  test "the optional message is stored trimmed as the Inquiry's first message, written by the Tenant" do
    property = PropertiesFixtures.property_fixture()

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{"message" => "  Dzień dobry,\r\nczy jest rampa?  "})

    assert {:ok, %Inquiry{id: inquiry_id}} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert [%Message{author: :tenant, user_id: nil, body: "Dzień dobry,\r\nczy jest rampa?"}] =
             messages_of(inquiry_id)
  end

  test "a blank message stores no message" do
    property = PropertiesFixtures.property_fixture()
    attrs = InquiriesFixtures.valid_inquiry_attrs(%{"message" => "   "})

    assert {:ok, %Inquiry{id: inquiry_id}} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    assert messages_of(inquiry_id) == []
  end

  test "a message over 5000 characters or with control characters other than line breaks is rejected" do
    too_long =
      Inquiries.change_inquiry(
        %Inquiry{},
        InquiriesFixtures.valid_inquiry_attrs(%{"message" => String.duplicate("a", 5001)})
      )

    with_tab =
      Inquiries.change_inquiry(
        %Inquiry{},
        InquiriesFixtures.valid_inquiry_attrs(%{"message" => "Dzień\tdobry"})
      )

    longest =
      Inquiries.change_inquiry(
        %Inquiry{},
        InquiriesFixtures.valid_inquiry_attrs(%{"message" => String.duplicate("a", 5000)})
      )

    assert errors_on(too_long) == %{message: ["Najwyżej 5000 znaków"]}
    assert errors_on(with_tab) == %{message: ["Usuń niedozwolone znaki"]}
    assert longest.valid?
  end

  test "the public form cannot create an Inquiry of the Space Request kind" do
    changeset =
      Inquiries.change_inquiry(
        %Inquiry{},
        InquiriesFixtures.valid_inquiry_attrs(%{"kind" => "space_request"})
      )

    assert errors_on(changeset) == %{kind: ["Nieprawidłowa wartość"]}
  end

  test "the Tenant's confirmation repeats the message" do
    owner = PropertiesFixtures.owner_fixture(%{name: "Panattoni"})

    property =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        name: "Park Pruszków",
        town: "Pruszków"
      })

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "name" => "Anna Nowak",
        "email" => "anna@firma.pl",
        "area_needed_m2" => "2380",
        "move_in" => "now",
        "message" => "Czy jest rampa?\nPilne."
      })

    assert {:ok, _inquiry} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(
      to: [{"", "anna@firma.pl"}],
      text_body: """
      Dzień dobry Anna Nowak,

      dziękujemy za zapytanie o Park Pruszków (Pruszków).

      Potrzebna powierzchnia: 2#{@nbsp}380#{@nbsp}m²
      Termin wprowadzenia: Od zaraz

      Treść wiadomości:
      Czy jest rampa?
      Pilne.

      Twoja wiadomość trafiła do działu najmu Panattoni. Odpowiedź przyjdzie na ten adres e-mail.

      Zespół AwareRental
      """
    )
  end

  test "every approved user of the Property's Owner gets a new Inquiry email of their own" do
    owner = PropertiesFixtures.owner_fixture()
    first = AccountsFixtures.user_fixture(%{owner: owner, email: "anna@panattoni.pl"})
    second = AccountsFixtures.user_fixture(%{owner: owner, email: "jan@panattoni.pl"})
    AccountsFixtures.unapproved_user_fixture(%{owner: owner, email: "czeka@panattoni.pl"})
    AccountsFixtures.user_fixture(%{email: "obcy@prologis.pl"})
    property = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Pruszków"})

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "kind" => "visit_request",
        "company" => "Logistyka Sp. z o.o.",
        "area_needed_m2" => "2380",
        "move_in" => "within_6_months",
        "message" => "Czy jest rampa?"
      })

    assert {:ok, _inquiry} = Inquiries.create_inquiry(property, attrs, %{panel_url: @panel_url})

    Oban.drain_queue(queue: :mailers)

    owner_emails = Enum.filter(sent_emails(), &(&1.subject == "Nowe zapytanie: Park Pruszków"))

    assert Enum.map(owner_emails, & &1.to) == [[{"", first.email}], [{"", second.email}]]

    for email <- owner_emails do
      assert email.from == @sender
      assert email.cc == []
      assert email.bcc == []
      assert email.reply_to == nil
      assert email.headers == %{}

      assert email.text_body == """
             Dzień dobry,

             jest nowe zapytanie o Park Pruszków.

             Źródło: Prośba o wizytę
             Potrzebna powierzchnia: 2#{@nbsp}380#{@nbsp}m²
             Termin wprowadzenia: W ciągu 6 miesięcy
             Firma: Logistyka Sp. z o.o.

             Wiadomość:
             Czy jest rampa?

             Odpowiedz w panelu: #{@panel_url}

             Zespół AwareRental
             """
    end
  end

  test "an Owner without approved users gets no new Inquiry email and the Inquiry is still stored" do
    owner = PropertiesFixtures.owner_fixture()
    AccountsFixtures.unapproved_user_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    attrs = InquiriesFixtures.valid_inquiry_attrs(%{"email" => "anna@firma.pl"})

    assert {:ok, %Inquiry{id: inquiry_id}} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert Enum.map(sent_emails(), & &1.to) == [[{"", "anna@firma.pl"}]]
    assert Repo.get!(Inquiry, inquiry_id)
  end

  test "the new Inquiry email subject leaves out control characters in the Property name" do
    owner = PropertiesFixtures.owner_fixture()
    AccountsFixtures.user_fixture(%{owner: owner})

    property =
      %{owner: owner}
      |> PropertiesFixtures.property_fixture()
      |> Ecto.Changeset.change(name: "Alfa Park\r\nBcc: x@y.z")
      |> Repo.update!()

    assert {:ok, _inquiry} =
             Inquiries.create_inquiry(
               property,
               InquiriesFixtures.valid_inquiry_attrs(),
               InquiriesFixtures.panel_options()
             )

    Oban.drain_queue(queue: :mailers)

    assert "Nowe zapytanie: Alfa ParkBcc: x@y.z" in Enum.map(sent_emails(), & &1.subject)
  end

  test "the Tenant's confirmation has an HTML version naming the Property, what they asked for and their message" do
    owner = PropertiesFixtures.owner_fixture(%{name: "Panattoni"})

    property =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        name: "Park Pruszków",
        town: "Pruszków"
      })

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "name" => "Anna Nowak",
        "email" => "anna@firma.pl",
        "area_needed_m2" => "2380",
        "move_in" => "now",
        "message" => "Czy jest rampa?\nPilne."
      })

    assert {:ok, _inquiry} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(fn email ->
      refute email.html_body =~ "<a href="
      assert email.subject == "Twoje zapytanie o Park Pruszków"
      assert email.text_body =~ "Dzień dobry Anna Nowak,"
      assert email.html_body =~ ~r{<h1[^>]*>Dziękujemy za zapytanie</h1>}
      assert email.html_body =~ ~r{<p[^>]*>Dzień dobry Anna Nowak,</p>}
      assert email.html_body =~ fact_row("Nieruchomość", "Park Pruszków")
      assert email.html_body =~ fact_row("Miejscowość", "Pruszków")
      assert email.html_body =~ fact_row("Potrzebna powierzchnia", "2#{@nbsp}380#{@nbsp}m²")
      assert email.html_body =~ fact_row("Termin wprowadzenia", "Od zaraz")
      assert email.html_body =~ ~r{<p[^>]*>Treść wiadomości</p>}
      assert email.html_body =~ ~r{Czy jest rampa\?\s*<br>Pilne\.}

      assert email.html_body =~
               "Twoja wiadomość trafiła do działu najmu Panattoni. Odpowiedź przyjdzie na ten adres e-mail."
    end)
  end

  test "a visit request confirmation has an HTML version headed with the visit" do
    property = PropertiesFixtures.property_fixture(%{name: "Prologis Park Błonie"})

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "kind" => "visit_request",
        "email" => "jan@firma.pl",
        "move_in" => "within_12_months"
      })

    assert {:ok, _inquiry} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(fn email ->
      refute email.html_body =~ "Treść wiadomości"
      assert email.subject == "Twoja prośba o wizytę: Prologis Park Błonie"
      assert email.text_body =~ "dziękujemy za prośbę o wizytę w nieruchomości"
      assert email.html_body =~ ~r{<h1[^>]*>Dziękujemy za prośbę o wizytę</h1>}
      assert email.html_body =~ fact_row("Nieruchomość", "Prologis Park Błonie")
      assert email.html_body =~ fact_row("Termin wprowadzenia", "W ciągu 12 miesięcy")
    end)
  end

  test "the Tenant's name and message are escaped in the confirmation HTML" do
    property = PropertiesFixtures.property_fixture()

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "name" => @hostile,
        "email" => "anna@firma.pl",
        "message" => @hostile
      })

    assert {:ok, _inquiry} =
             Inquiries.create_inquiry(property, attrs, InquiriesFixtures.panel_options())

    Oban.drain_queue(queue: :mailers)

    assert_email_sent(fn email ->
      refute email.html_body =~ "<script"
      refute email.html_body =~ "<img"
      refute email.html_body =~ "<!--"
      assert email.html_body =~ "Dzień dobry #{@escaped_hostile},"
      assert email.html_body =~ ~r{<td[^>]*>\s*#{Regex.escape(@escaped_hostile)}\s*</td>}
    end)
  end

  test "the new Inquiry email has an HTML version with the request, the company, the message and a button to the panel" do
    owner = PropertiesFixtures.owner_fixture()
    owner_user = AccountsFixtures.user_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Pruszków"})

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "kind" => "visit_request",
        "company" => "Logistyka Sp. z o.o.",
        "area_needed_m2" => "2380",
        "move_in" => "within_6_months",
        "message" => "Czy jest rampa?\nPilne."
      })

    assert {:ok, _inquiry} = Inquiries.create_inquiry(property, attrs, %{panel_url: @panel_url})

    Oban.drain_queue(queue: :mailers)

    assert [email] = Enum.filter(sent_emails(), &(&1.to == [{"", owner_user.email}]))
    assert email.subject == "Nowe zapytanie: Park Pruszków"
    assert email.text_body =~ "Firma: Logistyka Sp. z o.o."
    assert email.html_body =~ ~r{<h1[^>]*>Nowe zapytanie</h1>}
    assert email.html_body =~ ~r{<p[^>]*>jest nowe zapytanie o Park Pruszków\.</p>}
    assert email.html_body =~ fact_row("Źródło", "Prośba o wizytę")
    assert email.html_body =~ fact_row("Potrzebna powierzchnia", "2#{@nbsp}380#{@nbsp}m²")
    assert email.html_body =~ fact_row("Termin wprowadzenia", "W ciągu 6 miesięcy")
    assert email.html_body =~ fact_row("Firma", "Logistyka Sp. z o.o.")
    assert email.html_body =~ ~r{Czy jest rampa\?\s*<br>Pilne\.}

    assert Regex.scan(~r{<a href="([^"]*)"}, email.html_body, capture: :all_but_first) == [
             [@panel_url],
             [@panel_url]
           ]

    assert email.html_body =~
             ~r{<a href="#{Regex.escape(@panel_url)}"[^>]*>Odpowiedz w panelu</a>}
  end

  test "the Tenant's name, company and message are escaped in the new Inquiry email HTML" do
    owner = PropertiesFixtures.owner_fixture()
    owner_user = AccountsFixtures.user_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    attrs =
      InquiriesFixtures.valid_inquiry_attrs(%{
        "name" => @hostile,
        "company" => @hostile,
        "message" => @hostile
      })

    assert {:ok, _inquiry} = Inquiries.create_inquiry(property, attrs, %{panel_url: @panel_url})

    Oban.drain_queue(queue: :mailers)

    assert [email] = Enum.filter(sent_emails(), &(&1.to == [{"", owner_user.email}]))
    assert email.html_body =~ fact_row("Firma", @escaped_hostile)
    assert email.html_body =~ ~r{<td[^>]*>\s*#{Regex.escape(@escaped_hostile)}\s*</td>}
    refute email.html_body =~ "<script"
    refute email.html_body =~ "<img"
    refute email.html_body =~ "<!--"
  end

  test "the Owner's Inquiries list holds only Inquiries on the Owner's Properties, newest first, with the Property" do
    %{scope: scope, owner: owner} = owner_with_scope()
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    older = inquiry_at(property, ~U[2026-12-01 10:00:00Z])
    newer = inquiry_at(property, ~U[2026-12-03 10:00:00Z])
    inquiry_at(PropertiesFixtures.property_fixture(), ~U[2026-12-04 10:00:00Z])

    inquiries = Inquiries.list_owner_inquiries(scope, no_filters(), first_page())

    assert Enum.map(inquiries, & &1.id) == [newer.id, older.id]
    assert Enum.map(inquiries, & &1.property.id) == [property.id, property.id]
  end

  test "the Owner's Inquiries come a page at a time in a stable order, and the count covers every match but no other Owner's" do
    %{scope: scope, owner: owner} = owner_with_scope()
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    same_time = ~U[2026-12-02 10:00:00Z]

    created =
      for _index <- 1..5 do
        inquiry_at(property, same_time)
      end

    newest = inquiry_at(property, ~U[2026-12-03 10:00:00Z])
    inquiry_at(PropertiesFixtures.property_fixture(), ~U[2026-12-04 10:00:00Z])

    expected_order = [newest.id | created |> Enum.map(& &1.id) |> Enum.sort(:desc)]

    first = Inquiries.list_owner_inquiries(scope, no_filters(), %{limit: 4, offset: 0})
    rest = Inquiries.list_owner_inquiries(scope, no_filters(), %{limit: 4, offset: 4})

    assert Enum.map(first ++ rest, & &1.id) == expected_order
    assert length(rest) == 2
    assert Inquiries.count_owner_inquiries(scope, no_filters()) == 6
    assert Inquiries.count_owner_inquiries(scope, %{no_filters() | status: :closed}) == 0
  end

  test "the Owner's Inquiries come in batches with their Property, all matches and no other Owner's" do
    %{scope: scope, owner: owner} = owner_with_scope()
    property = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Łódź"})
    older = inquiry_at(property, ~U[2026-12-01 10:00:00Z])
    newer = inquiry_at(property, ~U[2026-12-03 10:00:00Z])
    inquiry_at(PropertiesFixtures.property_fixture(), ~U[2026-12-04 10:00:00Z])

    assert {:ok, batches} =
             Inquiries.reduce_owner_inquiry_batches(scope, no_filters(), [], fn batch, seen ->
               {:cont, seen ++ Enum.map(batch, &{&1.id, &1.property.name})}
             end)

    assert batches == [{newer.id, "Park Łódź"}, {older.id, "Park Łódź"}]
  end

  test "the Owner's Inquiries are filtered by status, Property and source, alone and combined" do
    %{scope: scope, owner: owner} = owner_with_scope()
    first = PropertiesFixtures.property_fixture(%{owner: owner})
    second = PropertiesFixtures.property_fixture(%{owner: owner})
    new_message = InquiriesFixtures.inquiry_fixture(first, :new)
    visit_on_first = InquiriesFixtures.inquiry_fixture(first, :visit)

    {:ok, visit_request} =
      Inquiries.create_inquiry(
        second,
        InquiriesFixtures.valid_inquiry_attrs(%{"kind" => "visit_request"}),
        InquiriesFixtures.panel_options()
      )

    foreign = PropertiesFixtures.property_fixture()
    InquiriesFixtures.inquiry_fixture(foreign, :new)

    ids = fn filters ->
      scope
      |> Inquiries.list_owner_inquiries(filters, first_page())
      |> Enum.map(& &1.id)
      |> Enum.sort()
    end

    assert ids.(%{no_filters() | status: :new}) == Enum.sort([new_message.id, visit_request.id])

    assert ids.(%{no_filters() | property_id: first.id}) ==
             Enum.sort([new_message.id, visit_on_first.id])

    assert ids.(%{no_filters() | kind: :visit_request}) == [visit_request.id]
    assert ids.(%{status: :new, property_id: first.id, kind: :message}) == [new_message.id]
    assert ids.(%{no_filters() | property_id: foreign.id}) == []
  end

  test "filters are read from text parameters and unknown or malformed values are ignored" do
    assert Inquiries.filter_from_params(%{
             "status" => "taken_up",
             "property_id" => "42",
             "kind" => "space_request"
           }) == %{status: :taken_up, property_id: 42, kind: :space_request}

    assert Inquiries.filter_from_params(%{
             "status" => "deleted",
             "property_id" => "42abc",
             "kind" => ["message"]
           }) == no_filters()

    assert Inquiries.filter_from_params(%{"property_id" => "99999999999999999999"}) ==
             no_filters()

    assert Inquiries.filter_from_params(%{"property_id" => "-1"}) == no_filters()
  end

  test "an Owner's Inquiry is opened with its Property and messages oldest first" do
    %{scope: scope, owner: owner} = owner_with_scope()
    property = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park A"})

    {:ok, inquiry} =
      Inquiries.create_inquiry(
        property,
        InquiriesFixtures.valid_inquiry_attrs(%{"message" => "Pierwsza"}),
        InquiriesFixtures.panel_options()
      )

    {:ok, _inquiry} = Inquiries.reply(scope, inquiry.id, %{"body" => "Druga"})

    opened = Inquiries.get_owner_inquiry!(scope, Integer.to_string(inquiry.id))

    assert opened.property.name == "Park A"

    assert Enum.map(opened.messages, &{&1.author, &1.body}) == [
             tenant: "Pierwsza",
             owner: "Druga"
           ]
  end

  test "another Owner's, an unknown or a malformed Inquiry id is not found" do
    %{scope: scope} = owner_with_scope()
    foreign = PropertiesFixtures.property_fixture() |> InquiriesFixtures.inquiry_fixture()

    for id <- [
          foreign.id,
          Integer.to_string(foreign.id),
          foreign.id + 1_000_000,
          "abc",
          "1 OR 1=1",
          nil,
          "99999999999999999999"
        ] do
      assert_raise Ecto.NoResultsError, fn -> Inquiries.get_owner_inquiry!(scope, id) end
    end
  end

  test "a reply is stored as the Owner user's message, emailed to the Tenant with the adviser copied and the user as reply-to, and a new Inquiry becomes taken up" do
    owner = PropertiesFixtures.owner_fixture(%{name: "Panattoni"})

    user =
      AccountsFixtures.user_fixture(%{
        owner: owner,
        name: "Jan Kowalski",
        email: "jan@panattoni.pl"
      })

    scope = Scope.for_user(user)
    property = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Pruszków"})

    {:ok, inquiry} =
      Inquiries.create_inquiry(
        property,
        InquiriesFixtures.valid_inquiry_attrs(%{
          "email" => "anna@firma.pl",
          "advisor_email" => "doradca@cbre.pl"
        }),
        InquiriesFixtures.panel_options()
      )

    Oban.drain_queue(queue: :mailers)
    sent_emails()

    assert {:ok, %Inquiry{status: :taken_up, messages: [reply]}} =
             Inquiries.reply(scope, inquiry.id, %{"body" => "  Dzień dobry,\nzapraszamy.  "})

    Oban.drain_queue(queue: :mailers)

    assert %Message{author: :owner, body: "Dzień dobry,\nzapraszamy."} = reply
    assert reply.user_id == user.id
    assert Repo.get!(Inquiry, inquiry.id).status == :taken_up

    assert [email] = sent_emails()
    assert email.from == @sender
    assert email.to == [{"", "anna@firma.pl"}]
    assert email.cc == [{"", "doradca@cbre.pl"}]
    assert email.bcc == []
    assert email.reply_to == {"", "jan@panattoni.pl"}
    assert email.headers == %{}
    assert email.subject == "Odpowiedź w sprawie: Park Pruszków"

    assert email.text_body == """
           Dzień dobry,
           zapraszamy.

           Jan Kowalski, Panattoni
           """
  end

  test "a reply enqueues one reply email job holding only ids and sends nothing at once" do
    owner = PropertiesFixtures.owner_fixture()
    user = AccountsFixtures.user_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner})
    inquiry = InquiriesFixtures.inquiry_fixture(property)

    assert {:ok, %Inquiry{messages: [reply]}} =
             Inquiries.reply(Scope.for_user(user), inquiry.id, %{"body" => "Zapraszamy."})

    assert [%Oban.Job{args: args, queue: "mailers", max_attempts: 5}] =
             all_enqueued(worker: DeliverInquiryEmail, args: %{email: "reply"})

    assert args == %{"inquiry_id" => inquiry.id, "email" => "reply", "message_id" => reply.id}
    refute inspect(args) =~ "@"
    assert_no_email_sent()
  end

  test "the Owner's reply has an HTML version with the reply escaped and the signature underneath" do
    owner = PropertiesFixtures.owner_fixture(%{name: "Panattoni"})
    user = AccountsFixtures.user_fixture(%{owner: owner, name: "Jan Kowalski"})
    property = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Pruszków"})

    inquiry =
      InquiriesFixtures.inquiry_fixture(property)

    Oban.drain_queue(queue: :mailers)
    sent_emails()

    assert {:ok, _inquiry} =
             Inquiries.reply(Scope.for_user(user), inquiry.id, %{
               "body" => "Dzień dobry,\n#{@hostile}"
             })

    Oban.drain_queue(queue: :mailers)

    assert [email] = sent_emails()
    assert email.subject == "Odpowiedź w sprawie: Park Pruszków"
    assert email.text_body == "Dzień dobry,\n#{@hostile}\n\nJan Kowalski, Panattoni\n"
    assert email.html_body =~ ~r{<h1[^>]*>Odpowiedź w sprawie: Park Pruszków</h1>}
    assert email.html_body =~ ~r{Dzień dobry,\s*<br>#{Regex.escape(@escaped_hostile)}}
    assert email.html_body =~ ~r{<p[^>]*>\s*Jan Kowalski, Panattoni\s*</p>}
    refute email.html_body =~ "<script"
    refute email.html_body =~ "<img"
    refute email.html_body =~ "<!--"
    refute email.html_body =~ "<a href="
  end

  test "a reply leaves a status other than new as it is" do
    %{scope: scope, owner: owner} = owner_with_scope()
    property = PropertiesFixtures.property_fixture(%{owner: owner})

    for status <- [:taken_up, :qualified, :visit, :closed] do
      inquiry = InquiriesFixtures.inquiry_fixture(property, status)

      assert {:ok, %Inquiry{status: ^status}} =
               Inquiries.reply(scope, inquiry.id, %{"body" => "Dzień dobry"})

      assert Repo.get!(Inquiry, inquiry.id).status == status
    end
  end

  test "a blank reply is refused with Napisz wiadomość and nothing is stored or sent" do
    %{scope: scope, owner: owner} = owner_with_scope()

    inquiry =
      %{owner: owner}
      |> PropertiesFixtures.property_fixture()
      |> InquiriesFixtures.inquiry_fixture()

    Oban.drain_queue(queue: :mailers)
    sent_emails()

    for body <- ["", "   \n ", nil] do
      assert {:error, changeset} = Inquiries.reply(scope, inquiry.id, %{"body" => body})
      assert errors_on(changeset) == %{body: ["Napisz wiadomość"]}
    end

    assert messages_of(inquiry.id) == []
    assert Repo.get!(Inquiry, inquiry.id).status == :new
    Oban.drain_queue(queue: :mailers)
    assert sent_emails() == []
  end

  test "a reply over 5000 characters is refused" do
    %{scope: scope, owner: owner} = owner_with_scope()

    inquiry =
      %{owner: owner}
      |> PropertiesFixtures.property_fixture()
      |> InquiriesFixtures.inquiry_fixture()

    assert {:error, changeset} =
             Inquiries.reply(scope, inquiry.id, %{"body" => String.duplicate("a", 5001)})

    assert errors_on(changeset) == %{body: ["Najwyżej 5000 znaków"]}
  end

  test "replying to, proposing a visit for or changing the status of another Owner's Inquiry is not found and changes nothing" do
    %{scope: scope} = owner_with_scope()
    foreign = PropertiesFixtures.property_fixture() |> InquiriesFixtures.inquiry_fixture()
    Oban.drain_queue(queue: :mailers)
    sent_emails()

    assert_raise Ecto.NoResultsError, fn ->
      Inquiries.reply(scope, foreign.id, %{"body" => "Dzień dobry"})
    end

    assert_raise Ecto.NoResultsError, fn -> Inquiries.propose_visit(scope, foreign.id) end
    assert_raise Ecto.NoResultsError, fn -> Inquiries.set_status(scope, foreign.id, "closed") end

    assert messages_of(foreign.id) == []
    assert Repo.get!(Inquiry, foreign.id).status == :new
    Oban.drain_queue(queue: :mailers)
    assert sent_emails() == []
  end

  test "proposing a visit sends the fixed proposal to the Tenant and sets the status to visit" do
    owner = PropertiesFixtures.owner_fixture(%{name: "Panattoni"})
    user = AccountsFixtures.user_fixture(%{owner: owner, name: "Jan Kowalski"})
    property = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Pruszków"})

    inquiry =
      InquiriesFixtures.inquiry_fixture(property, :qualified)

    Oban.drain_queue(queue: :mailers)
    sent_emails()

    assert {:ok, %Inquiry{status: :visit, messages: [proposal]}} =
             Inquiries.propose_visit(Scope.for_user(user), inquiry.id)

    Oban.drain_queue(queue: :mailers)

    assert proposal.body == "Proponujemy wizytę na miejscu. Prosimy o dogodny termin."
    assert proposal.author == :owner
    assert Repo.get!(Inquiry, inquiry.id).status == :visit

    assert [email] = sent_emails()
    assert email.to == [{"", inquiry.email}]
    assert email.reply_to == {"", user.email}
    assert email.subject == "Odpowiedź w sprawie: Park Pruszków"

    assert email.text_body == """
           Proponujemy wizytę na miejscu. Prosimy o dogodny termin.

           Jan Kowalski, Panattoni
           """
  end

  test "the status can be set to any of the five and the Owner's counts follow" do
    %{scope: scope, owner: owner} = owner_with_scope()

    inquiry =
      %{owner: owner}
      |> PropertiesFixtures.property_fixture()
      |> InquiriesFixtures.inquiry_fixture()

    for {status, counts} <- [
          {"qualified", %{inquiries: 1, qualified: 1, visits: 0}},
          {"visit", %{inquiries: 1, qualified: 1, visits: 1}},
          {"closed", %{inquiries: 1, qualified: 0, visits: 0}},
          {"taken_up", %{inquiries: 1, qualified: 0, visits: 0}},
          {"new", %{inquiries: 1, qualified: 0, visits: 0}}
        ] do
      assert {:ok, %Inquiry{status: stored}} = Inquiries.set_status(scope, inquiry.id, status)
      assert Atom.to_string(stored) == status
      assert Inquiries.owner_counts(scope) == counts
    end
  end

  test "an unknown status is refused and the stored one kept" do
    %{scope: scope, owner: owner} = owner_with_scope()

    inquiry =
      %{owner: owner}
      |> PropertiesFixtures.property_fixture()
      |> InquiriesFixtures.inquiry_fixture()

    for status <- ["deleted", "", %{"x" => 1}] do
      assert {:error, changeset} = Inquiries.set_status(scope, inquiry.id, status)
      assert %{status: [_error]} = errors_on(changeset)
    end

    assert Repo.get!(Inquiry, inquiry.id).status == :new
  end

  test "the tenant label is the company, or Firma ukryta with no contact or adviser's email when the company is hidden" do
    shown = %Inquiry{
      company: "Logistyka",
      name: "Anna",
      email: "anna@firma.pl",
      advisor_email: "doradca@cbre.pl",
      show_company: true
    }

    hidden = %{shown | show_company: false}

    assert Inquiry.tenant_label(shown) == "Logistyka"

    assert Inquiry.tenant_contact(shown) == %{
             name: "Anna",
             email: "anna@firma.pl",
             advisor_email: "doradca@cbre.pl",
             phone: nil
           }

    matched = %{shown | space_request: %SpaceRequest{phone: "+48 600 100 200"}}

    assert Inquiry.tenant_contact(matched).phone == "+48 600 100 200"

    assert Inquiry.tenant_label(hidden) == "Firma ukryta"
    assert Inquiry.tenant_contact(hidden) == nil
    assert Inquiry.tenant_contact(%{matched | show_company: false}) == nil
  end

  test "an adviser is in the conversation when the Inquiry has the adviser's email, whether the company is shown or hidden" do
    with_advisor = %Inquiry{advisor_email: "doradca@cbre.pl", show_company: false}

    assert Inquiry.advisor_in_conversation?(with_advisor)
    assert Inquiry.advisor_in_conversation?(%{with_advisor | show_company: true})
    refute Inquiry.advisor_in_conversation?(%{with_advisor | advisor_email: nil})
  end

  test "an Owner's matched requests are the open Space Request Inquiries on the Owner's Properties, newest first, as parameters only" do
    %{scope: scope, owner: owner} = owner_with_scope()

    property =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        name: "Park Łódź",
        available_area_m2: 20_000,
        total_area_m2: 20_000
      })

    other_owner = PropertiesFixtures.owner_fixture()

    PropertiesFixtures.property_fixture(%{
      owner: other_owner,
      name: "Obcy Park",
      available_area_m2: 20_000,
      total_area_m2: 20_000
    })

    older =
      matched_inquiry_at(
        property,
        %{
          "voivodeship" => "",
          "area_min_m2" => "10000",
          "move_in" => "within_6_months",
          "food_grade" => "true",
          "loading_docks" => "true",
          "property_type" => "light_production"
        },
        ~U[2026-12-01 10:00:00Z]
      )

    newer =
      matched_inquiry_at(
        property,
        %{"area_min_m2" => "3000", "move_in" => "now"},
        ~U[2026-12-03 10:00:00Z]
      )

    property
    |> matched_inquiry_at(%{"area_min_m2" => "4000"}, ~U[2026-12-02 10:00:00Z])
    |> Ecto.Changeset.change(status: :closed)
    |> Repo.update!()

    InquiriesFixtures.inquiry_fixture(property)

    assert Inquiries.list_owner_matched_requests(scope, %{}) == [
             %{
               inquiry_id: newer.id,
               property_name: "Park Łódź",
               area_min_m2: 3_000,
               voivodeship: nil,
               move_in: :now,
               requirements: []
             },
             %{
               inquiry_id: older.id,
               property_name: "Park Łódź",
               area_min_m2: 10_000,
               voivodeship: nil,
               move_in: :within_6_months,
               requirements: [:food_grade, :loading_docks, :light_production]
             }
           ]

    other_scope = AccountsFixtures.scope_fixture(%{owner: other_owner})

    other_matches = Inquiries.list_owner_matched_requests(other_scope, %{})

    assert Enum.map(other_matches, & &1.property_name) == ["Obcy Park", "Obcy Park", "Obcy Park"]
    assert Enum.all?(other_matches, &(&1.inquiry_id not in [newer.id, older.id]))

    assert [%{inquiry_id: newest_id}] = Inquiries.list_owner_matched_requests(scope, %{limit: 1})
    assert newest_id == newer.id
  end

  test "an Owner's matched requests for a Voivodeship are those for that Voivodeship and for all of Poland" do
    %{scope: scope, owner: owner} = owner_with_scope()

    masovian =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        voivodeship: :mazowieckie,
        available_area_m2: 10_000
      })

    silesian =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        voivodeship: :slaskie,
        available_area_m2: 10_000
      })

    for_masovia =
      matched_inquiry_at(masovian, %{"voivodeship" => "mazowieckie"}, ~U[2026-12-03 10:00:00Z])

    nationwide = nationwide_inquiry_at(owner, ~U[2026-12-02 10:00:00Z])

    for_silesia =
      matched_inquiry_at(silesian, %{"voivodeship" => "slaskie"}, ~U[2026-12-01 10:00:00Z])

    assert scope
           |> Inquiries.list_owner_matched_requests(%{voivodeship: :mazowieckie})
           |> Enum.map(& &1.inquiry_id) == [for_masovia.id, nationwide.id]

    assert scope
           |> Inquiries.list_owner_matched_requests(%{})
           |> Enum.map(& &1.inquiry_id) == [for_masovia.id, nationwide.id, for_silesia.id]
  end

  test "an Owner's matched requests come a page at a time and their count covers every match but no other Owner's" do
    %{scope: scope, owner: owner} = owner_with_scope()
    property = PropertiesFixtures.property_fixture(%{owner: owner, available_area_m2: 10_000})
    PropertiesFixtures.property_fixture(%{available_area_m2: 10_000})
    newest = matched_inquiry_at(property, %{}, ~U[2026-12-03 10:00:00Z])
    middle = matched_inquiry_at(property, %{}, ~U[2026-12-02 10:00:00Z])
    oldest = matched_inquiry_at(property, %{}, ~U[2026-12-01 10:00:00Z])

    page = fn offset ->
      scope
      |> Inquiries.list_owner_matched_requests(%{limit: 2, offset: offset})
      |> Enum.map(& &1.inquiry_id)
    end

    assert page.(0) == [newest.id, middle.id]
    assert page.(2) == [oldest.id]
    assert Inquiries.count_owner_matched_requests(scope, %{}) == 3
  end

  test "a listed and an opened Inquiry carry the Space Request it was matched from" do
    %{scope: scope, owner: owner} = owner_with_scope()

    property =
      PropertiesFixtures.property_fixture(%{
        owner: owner,
        total_area_m2: 20_000,
        available_area_m2: 20_000
      })

    inquiry =
      matched_inquiry_at(
        property,
        %{"voivodeship" => "mazowieckie", "office_area_m2" => "173"},
        ~U[2026-12-03 10:00:00Z]
      )

    form_inquiry = InquiriesFixtures.inquiry_fixture(property)

    listed =
      Map.new(Inquiries.list_owner_inquiries(scope, no_filters(), first_page()), &{&1.id, &1})

    assert %{voivodeship: :mazowieckie, office_area_m2: 173} = listed[inquiry.id].space_request
    assert listed[form_inquiry.id].space_request == nil

    opened = Inquiries.get_owner_inquiry!(scope, inquiry.id)

    assert %{voivodeship: :mazowieckie, office_area_m2: 173} = opened.space_request
  end

  defp matched_inquiry_at(property, space_request_attrs, inserted_at) do
    {:ok, space_request} =
      AwareRental.SpaceRequests.create_space_request(
        AwareRental.SpaceRequestsFixtures.valid_space_request_attrs(space_request_attrs),
        InquiriesFixtures.panel_options()
      )

    Oban.drain_queue(queue: :matching)

    Inquiry
    |> Repo.get_by!(space_request_id: space_request.id, property_id: property.id)
    |> Ecto.Changeset.change(inserted_at: inserted_at)
    |> Repo.update!()
  end

  defp nationwide_inquiry_at(owner, inserted_at) do
    {:ok, space_request} =
      AwareRental.SpaceRequests.create_space_request(
        AwareRental.SpaceRequestsFixtures.valid_space_request_attrs(%{"voivodeship" => ""}),
        InquiriesFixtures.panel_options()
      )

    Oban.drain_queue(queue: :matching)

    Inquiry
    |> from(as: :inquiry)
    |> join(:inner, [inquiry: inquiry], property in assoc(inquiry, :property), as: :property)
    |> where([inquiry: inquiry], inquiry.space_request_id == ^space_request.id)
    |> where([property: property], property.owner_id == ^owner.id)
    |> Repo.one!()
    |> Ecto.Changeset.change(inserted_at: inserted_at)
    |> Repo.update!()
  end

  defp owner_with_scope do
    owner = PropertiesFixtures.owner_fixture()
    %{owner: owner, scope: AccountsFixtures.scope_fixture(%{owner: owner})}
  end

  defp no_filters, do: %{status: nil, property_id: nil, kind: nil}

  defp first_page, do: %{limit: 50, offset: 0}

  defp inquiry_at(property, inserted_at) do
    property
    |> InquiriesFixtures.inquiry_fixture()
    |> Ecto.Changeset.change(inserted_at: inserted_at)
    |> Repo.update!()
  end

  defp messages_of(inquiry_id) do
    Message
    |> from(as: :message)
    |> where([message: message], message.inquiry_id == ^inquiry_id)
    |> order_by([message: message], asc: message.id)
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
