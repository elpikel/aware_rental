defmodule AwareRental.Workers.DeliverTeamEmailTest do
  use AwareRental.DataCase, async: false
  use Oban.Testing, repo: AwareRental.Repo

  import AwareRental.AccountsFixtures
  import Swoosh.TestAssertions

  alias AwareRental.Accounts
  alias AwareRental.Accounts.User
  alias AwareRental.Workers.DeliverTeamEmail

  @team [{"", "zespol@awarerental.example"}]

  test "the registration job delivers the applicant's details and the approval command to the team" do
    email = unique_user_email()

    {:ok, :accepted} =
      Accounts.register_owner_user(%{
        "company" => "Magazyny Nowak Sp. z o.o.",
        "name" => "Anna Nowak",
        "email" => email,
        "phone" => "+48 600 100 200"
      })

    user = Repo.get_by!(User, email: email)

    assert perform_job(DeliverTeamEmail, %{"email" => "owner_registration", "user_id" => user.id}) ==
             :ok

    assert_email_sent(
      to: @team,
      subject: "Nowe zgłoszenie właściciela",
      text_body: """
      Nowe zgłoszenie konta właściciela na AwareRental.

      Firma: Magazyny Nowak Sp. z o.o.
      Imię i nazwisko: Anna Nowak
      E-mail: #{email}
      Telefon: +48 600 100 200

      Po weryfikacji firmy zatwierdź konto poleceniem:
      mix aware_rental.approve_owner '#{email}'
      """
    )
  end

  test "the call request job delivers the caller's details to the team" do
    {:ok, call_request} =
      Accounts.create_call_request(%{
        "company" => "Magazyny Nowak Sp. z o.o.",
        "name" => "Anna Nowak",
        "email" => "anna@firma.pl",
        "phone" => "+48 600 100 200"
      })

    assert perform_job(DeliverTeamEmail, %{
             "email" => "call_request",
             "call_request_id" => call_request.id
           }) == :ok

    assert_email_sent(
      to: @team,
      subject: "Prośba o rozmowę",
      text_body: ~r/E-mail: anna@firma\.pl\nTelefon: \+48 600 100 200/
    )
  end

  test "a team email job for a user or call request deleted meanwhile is cancelled and sends nothing" do
    user = unapproved_user_fixture()
    Repo.delete!(user)

    {:ok, call_request} =
      Accounts.create_call_request(%{
        "company" => "Magazyny Nowak Sp. z o.o.",
        "name" => "Anna Nowak",
        "email" => "anna@firma.pl",
        "phone" => "+48 600 100 200"
      })

    Repo.delete!(call_request)

    assert perform_job(DeliverTeamEmail, %{"email" => "owner_registration", "user_id" => user.id}) ==
             {:cancel, :not_found}

    assert perform_job(DeliverTeamEmail, %{
             "email" => "call_request",
             "call_request_id" => call_request.id
           }) == {:cancel, :not_found}

    assert_no_email_sent()
  end

  test "a team email job with an unknown email kind or missing keys is cancelled and sends nothing" do
    user = unapproved_user_fixture()

    for args <- [
          %{"email" => "newsletter", "user_id" => user.id},
          %{"email" => "owner_registration"},
          %{"email" => "call_request", "user_id" => user.id},
          %{"user_id" => user.id}
        ] do
      assert perform_job(DeliverTeamEmail, args) == {:cancel, :invalid_args}
    end

    assert_no_email_sent()
  end

  @tag :capture_log
  test "a failed team email delivery returns an error so the job is retried" do
    user = unapproved_user_fixture()
    mailer_config = Application.fetch_env!(:aware_rental, AwareRental.Mailer)
    on_exit(fn -> Application.put_env(:aware_rental, AwareRental.Mailer, mailer_config) end)

    Application.put_env(:aware_rental, AwareRental.Mailer,
      adapter: AwareRental.FailingMailAdapter
    )

    assert perform_job(DeliverTeamEmail, %{"email" => "owner_registration", "user_id" => user.id}) ==
             {:error, ":econnrefused"}

    assert_no_email_sent()
  end
end
