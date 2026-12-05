defmodule AwareRental.Workers.MatchSpaceRequestTest do
  use AwareRental.DataCase, async: true
  use Oban.Testing, repo: AwareRental.Repo

  import Swoosh.TestAssertions

  alias AwareRental.AccountsFixtures
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.InquiriesFixtures
  alias AwareRental.PropertiesFixtures
  alias AwareRental.SpaceRequests
  alias AwareRental.SpaceRequestsFixtures
  alias AwareRental.Workers.DeliverInquiryEmail
  alias AwareRental.Workers.MatchSpaceRequest

  @panel_url "http://localhost:4002/panel/zapytania"

  test "matching creates an Inquiry for each matching Owner and enqueues one notification per approved Owner user, sending nothing at once" do
    owner = PropertiesFixtures.owner_fixture()
    first = AccountsFixtures.user_fixture(%{owner: owner})
    second = AccountsFixtures.user_fixture(%{owner: owner})
    AccountsFixtures.unapproved_user_fixture(%{owner: owner})
    property = large_property_fixture(owner)
    other_property = large_property_fixture(PropertiesFixtures.owner_fixture())

    {:ok, space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(%{"email" => "anna@firma.pl"}),
        %{panel_url: @panel_url}
      )

    assert perform_job(MatchSpaceRequest, %{
             "space_request_id" => space_request.id,
             "panel_url" => @panel_url
           }) == :ok

    inquiry = Repo.get_by!(Inquiry, space_request_id: space_request.id, property_id: property.id)

    assert Repo.get_by!(Inquiry,
             space_request_id: space_request.id,
             property_id: other_property.id
           )

    jobs = all_enqueued(worker: DeliverInquiryEmail)

    assert Enum.sort(Enum.map(jobs, & &1.args)) ==
             Enum.sort([
               %{
                 "inquiry_id" => inquiry.id,
                 "email" => "owner_notification",
                 "user_id" => first.id,
                 "panel_url" => @panel_url
               },
               %{
                 "inquiry_id" => inquiry.id,
                 "email" => "owner_notification",
                 "user_id" => second.id,
                 "panel_url" => @panel_url
               }
             ])

    refute Enum.any?(jobs, &(inspect(&1.args) =~ "@"))
    assert_no_email_sent()
  end

  test "matching the same Space Request twice creates each Inquiry and its emails once" do
    owner = PropertiesFixtures.owner_fixture()
    AccountsFixtures.user_fixture(%{owner: owner})
    large_property_fixture(owner)

    {:ok, space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(),
        InquiriesFixtures.panel_options()
      )

    args = %{"space_request_id" => space_request.id, "panel_url" => @panel_url}

    assert perform_job(MatchSpaceRequest, args) == :ok
    assert perform_job(MatchSpaceRequest, args) == :ok

    assert Repo.aggregate(Inquiry, :count) == 1
    assert [_notification] = all_enqueued(worker: DeliverInquiryEmail)
  end

  test "matching after a new Property was published adds only the missing Inquiry" do
    first_owner = PropertiesFixtures.owner_fixture()
    first_property = large_property_fixture(first_owner)

    {:ok, space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(),
        InquiriesFixtures.panel_options()
      )

    args = %{"space_request_id" => space_request.id, "panel_url" => @panel_url}
    assert perform_job(MatchSpaceRequest, args) == :ok
    second_property = large_property_fixture(PropertiesFixtures.owner_fixture())
    assert perform_job(MatchSpaceRequest, args) == :ok

    assert Inquiry
           |> Repo.all()
           |> Enum.map(& &1.property_id)
           |> Enum.sort() == Enum.sort([first_property.id, second_property.id])
  end

  test "matching again after an already matched Owner publishes another fitting Property gives that Owner no second Inquiry" do
    owner = PropertiesFixtures.owner_fixture()
    AccountsFixtures.user_fixture(%{owner: owner})
    large_property_fixture(owner)

    {:ok, space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(),
        InquiriesFixtures.panel_options()
      )

    args = %{"space_request_id" => space_request.id, "panel_url" => @panel_url}
    assert perform_job(MatchSpaceRequest, args) == :ok

    PropertiesFixtures.property_fixture(%{
      owner: owner,
      available_area_m2: 6_000,
      total_area_m2: 6_000
    })

    other_owner_property = large_property_fixture(PropertiesFixtures.owner_fixture())
    assert perform_job(MatchSpaceRequest, args) == :ok

    owner_inquiries =
      Inquiry
      |> Repo.all()
      |> Repo.preload(:property)
      |> Enum.filter(&(&1.property.owner_id == owner.id))

    assert [_one] = owner_inquiries

    assert Repo.get_by!(Inquiry,
             space_request_id: space_request.id,
             property_id: other_owner_property.id
           )

    assert [_one_notification] = all_enqueued(worker: DeliverInquiryEmail)
  end

  test "a matching job without its keys is cancelled" do
    assert perform_job(MatchSpaceRequest, %{"space_request_id" => 1}) == {:cancel, :invalid_args}

    assert perform_job(MatchSpaceRequest, %{"panel_url" => @panel_url}) ==
             {:cancel, :invalid_args}
  end

  test "matching a Space Request deleted meanwhile is cancelled and creates nothing" do
    large_property_fixture(PropertiesFixtures.owner_fixture())

    {:ok, space_request} =
      SpaceRequests.create_space_request(
        SpaceRequestsFixtures.valid_space_request_attrs(),
        InquiriesFixtures.panel_options()
      )

    Repo.delete!(space_request)

    assert perform_job(MatchSpaceRequest, %{
             "space_request_id" => space_request.id,
             "panel_url" => @panel_url
           }) == {:cancel, :not_found}

    assert Repo.aggregate(Inquiry, :count) == 0
  end

  defp large_property_fixture(owner) do
    PropertiesFixtures.property_fixture(%{
      owner: owner,
      available_area_m2: 20_000,
      total_area_m2: 20_000
    })
  end
end
