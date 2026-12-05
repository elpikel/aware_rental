defmodule AwareRental.Workers.DeliverSpaceRequestCopyTest do
  use AwareRental.DataCase, async: false
  use Oban.Testing, repo: AwareRental.Repo

  import Swoosh.TestAssertions

  alias AwareRental.InquiriesFixtures
  alias AwareRental.SpaceRequests
  alias AwareRental.SpaceRequestsFixtures
  alias AwareRental.Workers.DeliverSpaceRequestCopy

  test "the copy job delivers the Space Request to the Tenant with the adviser copied" do
    {:ok, space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(%{
          "email" => "anna@firma.pl",
          "advisor_email" => "doradca@cbre.pl"
        }),
        InquiriesFixtures.panel_options()
      )

    assert perform_job(DeliverSpaceRequestCopy, %{"space_request_id" => space_request.id}) == :ok

    assert_email_sent(
      to: [{"", "anna@firma.pl"}],
      cc: [{"", "doradca@cbre.pl"}],
      subject: "Twoje zapotrzebowanie na AwareRental"
    )
  end

  test "the copy job for a Space Request deleted meanwhile is cancelled and sends nothing" do
    {:ok, space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(),
        InquiriesFixtures.panel_options()
      )

    Repo.delete!(space_request)

    assert perform_job(DeliverSpaceRequestCopy, %{"space_request_id" => space_request.id}) ==
             {:cancel, :not_found}

    assert_no_email_sent()
  end

  test "a copy job without a Space Request id is cancelled and sends nothing" do
    assert perform_job(DeliverSpaceRequestCopy, %{"space_request_id" => "1"}) ==
             {:cancel, :invalid_args}

    assert perform_job(DeliverSpaceRequestCopy, %{}) == {:cancel, :invalid_args}
    assert_no_email_sent()
  end

  @tag :capture_log
  test "a failed copy delivery returns an error so the job is retried" do
    {:ok, space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(),
        InquiriesFixtures.panel_options()
      )

    mailer_config = Application.fetch_env!(:aware_rental, AwareRental.Mailer)
    on_exit(fn -> Application.put_env(:aware_rental, AwareRental.Mailer, mailer_config) end)

    Application.put_env(:aware_rental, AwareRental.Mailer,
      adapter: AwareRental.FailingMailAdapter
    )

    assert perform_job(DeliverSpaceRequestCopy, %{"space_request_id" => space_request.id}) ==
             {:error, ":econnrefused"}

    assert_no_email_sent()
  end
end
