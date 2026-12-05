defmodule AwareRental.Workers.DeliverInquiryEmailTest do
  use AwareRental.DataCase, async: false
  use Oban.Testing, repo: AwareRental.Repo

  import Swoosh.TestAssertions

  alias AwareRental.Accounts.Scope
  alias AwareRental.AccountsFixtures
  alias AwareRental.Inquiries
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.InquiriesFixtures
  alias AwareRental.PropertiesFixtures
  alias AwareRental.SpaceRequests
  alias AwareRental.SpaceRequestsFixtures
  alias AwareRental.Workers.DeliverInquiryEmail

  @panel_url "http://localhost:4002/panel/zapytania"

  test "the Tenant confirmation job delivers the confirmation to the Tenant with the adviser copied" do
    property = PropertiesFixtures.property_fixture(%{name: "Park Pruszków"})

    {:ok, inquiry} =
      Inquiries.create_inquiry(
        property,
        InquiriesFixtures.valid_inquiry_attrs(%{
          "email" => "anna@firma.pl",
          "advisor_email" => "doradca@cbre.pl",
          "message" => "Czy jest rampa?"
        }),
        InquiriesFixtures.panel_options()
      )

    assert perform_job(DeliverInquiryEmail, %{
             "inquiry_id" => inquiry.id,
             "email" => "tenant_confirmation"
           }) == :ok

    assert_email_sent(
      to: [{"", "anna@firma.pl"}],
      cc: [{"", "doradca@cbre.pl"}],
      subject: "Twoje zapytanie o Park Pruszków",
      text_body: ~r/Treść wiadomości:\nCzy jest rampa\?/
    )
  end

  test "the Owner notification job delivers to that approved Owner user with the link to the panel" do
    owner = PropertiesFixtures.owner_fixture()
    owner_user = AccountsFixtures.user_fixture(%{owner: owner})
    property = PropertiesFixtures.property_fixture(%{owner: owner, name: "Park Pruszków"})
    inquiry = InquiriesFixtures.inquiry_fixture(property)

    assert perform_job(DeliverInquiryEmail, %{
             "inquiry_id" => inquiry.id,
             "email" => "owner_notification",
             "user_id" => owner_user.id,
             "panel_url" => @panel_url
           }) == :ok

    assert_email_sent(
      to: [{"", owner_user.email}],
      cc: [],
      subject: "Nowe zapytanie: Park Pruszków",
      text_body: ~r/Odpowiedz w panelu: #{Regex.escape(@panel_url)}/
    )
  end

  test "the Owner notification for a hidden company's Space Request shows Firma ukryta and no Tenant name, company or email" do
    owner = PropertiesFixtures.owner_fixture()
    owner_user = AccountsFixtures.user_fixture(%{owner: owner})

    PropertiesFixtures.property_fixture(%{
      owner: owner,
      available_area_m2: 20_000,
      total_area_m2: 20_000
    })

    {:ok, _space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(%{
          "name" => "Anna Ukryta",
          "company" => "Tajna Firma Sp. z o.o.",
          "email" => "anna@tajna.pl",
          "phone" => "+48 601 222 333",
          "advisor_email" => "doradca@cbre.pl",
          "area_min_m2" => "5000",
          "area_max_m2" => "8000",
          "lease_length" => "years_1_3",
          "show_company" => "false"
        }),
        InquiriesFixtures.panel_options()
      )

    Oban.drain_queue(queue: :matching)
    [inquiry] = Repo.all(Inquiry)

    assert perform_job(DeliverInquiryEmail, %{
             "inquiry_id" => inquiry.id,
             "email" => "owner_notification",
             "user_id" => owner_user.id,
             "panel_url" => @panel_url
           }) == :ok

    assert_email_sent(fn email ->
      assert email.to == [{"", owner_user.email}]
      assert email.text_body =~ "Firma: Firma ukryta"
      assert email.html_body =~ "Firma ukryta"
      assert email.text_body =~ "Potrzebna powierzchnia: 5\u00A0000–8\u00A0000\u00A0m²\n"
      assert email.text_body =~ "Długość najmu: 1–3 lata\n"

      for hidden <- [
            "Anna Ukryta",
            "Tajna Firma",
            "anna@tajna.pl",
            "doradca@cbre.pl",
            "601 222 333",
            "601222333"
          ] do
        refute email.text_body =~ hidden
        refute email.html_body =~ hidden
      end
    end)
  end

  test "the Owner notification for a Space Request lists its range, move-in, lease length, Property type and clear height, and never the Tenant's phone" do
    owner = PropertiesFixtures.owner_fixture()
    owner_user = AccountsFixtures.user_fixture(%{owner: owner})

    PropertiesFixtures.property_fixture(%{
      owner: owner,
      available_area_m2: 20_000,
      total_area_m2: 20_000
    })

    {:ok, _space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(%{
          "company" => "Logistyka Sp. z o.o.",
          "phone" => "+48 600 100 200",
          "area_min_m2" => "5000",
          "area_max_m2" => "8000",
          "move_in" => "within_6_months",
          "lease_length" => "years_3_5",
          "property_type" => "big_box",
          "min_clear_height_m" => "10"
        }),
        InquiriesFixtures.panel_options()
      )

    Oban.drain_queue(queue: :matching)
    [inquiry] = Repo.all(Inquiry)

    assert perform_job(DeliverInquiryEmail, %{
             "inquiry_id" => inquiry.id,
             "email" => "owner_notification",
             "user_id" => owner_user.id,
             "panel_url" => @panel_url
           }) == :ok

    assert_email_sent(fn email ->
      assert email.text_body =~
               """
               Źródło: Zapotrzebowanie
               Potrzebna powierzchnia: 5\u00A0000–8\u00A0000\u00A0m²
               Termin wprowadzenia: W ciągu 6 miesięcy
               Długość najmu: 3–5 lat
               Typ obiektu: Big box
               Wysokość składowania: od 10\u00A0m
               Firma: Logistyka Sp. z o.o.
               """

      refute email.text_body =~ "600 100 200"
      refute email.html_body =~ "600 100 200"

      for fact <- ["Długość najmu", "Typ obiektu", "Wysokość składowania"] do
        assert email.html_body =~ fact
      end
    end)
  end

  test "the Owner notification job for a user who is no longer an approved user of the Owner is cancelled and sends nothing" do
    owner = PropertiesFixtures.owner_fixture()
    unapproved_user = AccountsFixtures.unapproved_user_fixture(%{owner: owner})
    foreign_user = AccountsFixtures.user_fixture()

    inquiry =
      %{owner: owner}
      |> PropertiesFixtures.property_fixture()
      |> InquiriesFixtures.inquiry_fixture()

    for user <- [unapproved_user, foreign_user] do
      assert perform_job(DeliverInquiryEmail, %{
               "inquiry_id" => inquiry.id,
               "email" => "owner_notification",
               "user_id" => user.id,
               "panel_url" => @panel_url
             }) == {:cancel, :not_found}
    end

    assert_no_email_sent()
  end

  test "the reply job delivers the Owner's reply to the Tenant with the adviser copied and the writing user as reply-to" do
    owner = PropertiesFixtures.owner_fixture(%{name: "Panattoni"})

    user =
      AccountsFixtures.user_fixture(%{
        owner: owner,
        name: "Jan Kowalski",
        email: "jan@panattoni.pl"
      })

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

    {:ok, %Inquiry{messages: [reply]}} =
      Inquiries.reply(Scope.for_user(user), inquiry.id, %{"body" => "Zapraszamy."})

    assert perform_job(DeliverInquiryEmail, %{
             "inquiry_id" => inquiry.id,
             "email" => "reply",
             "message_id" => reply.id
           }) == :ok

    assert_email_sent(
      to: [{"", "anna@firma.pl"}],
      cc: [{"", "doradca@cbre.pl"}],
      reply_to: {"", "jan@panattoni.pl"},
      subject: "Odpowiedź w sprawie: Park Pruszków",
      text_body: "Zapraszamy.\n\nJan Kowalski, Panattoni\n"
    )
  end

  test "a job for an Inquiry deleted meanwhile is cancelled and sends nothing" do
    inquiry = PropertiesFixtures.property_fixture() |> InquiriesFixtures.inquiry_fixture()
    Repo.delete!(inquiry)

    assert perform_job(DeliverInquiryEmail, %{
             "inquiry_id" => inquiry.id,
             "email" => "tenant_confirmation"
           }) == {:cancel, :not_found}

    assert_no_email_sent()
  end

  test "a reply job for a message that is not an Owner reply of that Inquiry is cancelled" do
    property = PropertiesFixtures.property_fixture()

    {:ok, inquiry} =
      Inquiries.create_inquiry(
        property,
        InquiriesFixtures.valid_inquiry_attrs(%{"message" => "Czy jest rampa?"}),
        InquiriesFixtures.panel_options()
      )

    [tenant_message] = Repo.preload(inquiry, :messages).messages

    assert perform_job(DeliverInquiryEmail, %{
             "inquiry_id" => inquiry.id,
             "email" => "reply",
             "message_id" => tenant_message.id
           }) == {:cancel, :not_found}

    assert_no_email_sent()
  end

  test "a Tenant confirmation job for a Space Request Inquiry is cancelled and sends nothing" do
    owner = PropertiesFixtures.owner_fixture()

    PropertiesFixtures.property_fixture(%{
      owner: owner,
      available_area_m2: 20_000,
      total_area_m2: 20_000
    })

    {:ok, _space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(),
        InquiriesFixtures.panel_options()
      )

    Oban.drain_queue(queue: :matching)
    [inquiry] = Repo.all(Inquiry)

    assert perform_job(DeliverInquiryEmail, %{
             "inquiry_id" => inquiry.id,
             "email" => "tenant_confirmation"
           }) == {:cancel, :not_found}

    assert_no_email_sent()
  end

  test "a job with an unknown email kind or missing keys is cancelled and sends nothing" do
    inquiry = PropertiesFixtures.property_fixture() |> InquiriesFixtures.inquiry_fixture()

    for args <- [
          %{"inquiry_id" => inquiry.id, "email" => "newsletter"},
          %{"inquiry_id" => inquiry.id, "email" => "owner_notification"},
          %{"inquiry_id" => inquiry.id, "email" => "reply"},
          %{"inquiry_id" => "#{inquiry.id}", "email" => "tenant_confirmation"},
          %{"email" => "tenant_confirmation"}
        ] do
      assert perform_job(DeliverInquiryEmail, args) == {:cancel, :invalid_args}
    end

    assert_no_email_sent()
  end

  @tag :capture_log
  test "a failed delivery returns an error so the job is retried" do
    inquiry = PropertiesFixtures.property_fixture() |> InquiriesFixtures.inquiry_fixture()
    mailer_config = Application.fetch_env!(:aware_rental, AwareRental.Mailer)
    on_exit(fn -> Application.put_env(:aware_rental, AwareRental.Mailer, mailer_config) end)

    Application.put_env(:aware_rental, AwareRental.Mailer,
      adapter: AwareRental.FailingMailAdapter
    )

    assert perform_job(DeliverInquiryEmail, %{
             "inquiry_id" => inquiry.id,
             "email" => "tenant_confirmation"
           }) == {:error, ":econnrefused"}

    assert_no_email_sent()
  end
end
