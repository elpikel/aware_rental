# Seeds example Owners, Properties, their Units and photos, one Owner sign-in, example Inquiries and
# Space Requests and availability dates for local development. Run it with:
#
#     mix run priv/repo/seeds.exs
#
# Running it again adds nothing: existing Owners, Properties, Units, users, Inquiries and
# Space Requests are skipped, and dates are set only where none is stored. A database seeded
# before the conversations existed gets them on the next run.

import Ecto.Query

alias AwareRental.Accounts
alias AwareRental.Accounts.Scope
alias AwareRental.Accounts.User
alias AwareRental.ExampleProperties
alias AwareRental.Inquiries
alias AwareRental.Inquiries.Inquiry
alias AwareRental.Inquiries.Message
alias AwareRental.Owners.Owner
alias AwareRental.Properties.Property
alias AwareRental.Repo
alias AwareRental.SpaceRequests
alias AwareRental.SpaceRequests.SpaceRequest

ExampleProperties.load()
ExampleProperties.fill_details()

# A demo sign-in to the Owner panel, for local development only. Never create it in production.
demo_email = "panel@awarerental.example"
demo_password = "panel-demo-haslo-1"

if is_nil(Accounts.get_user_by_email(demo_email)) do
  %User{
    owner_id: Repo.get_by!(Owner, name: "Panattoni").id,
    email: demo_email,
    name: "Konto demonstracyjne",
    phone: "+48 600 100 200"
  }
  |> User.password_changeset(%{password: demo_password, password_confirmation: demo_password})
  |> Ecto.Changeset.put_change(:approved_at, DateTime.utc_now(:second))
  |> Repo.insert!()
end

# Example conversations and availability dates, for local development only. Created through
# the contexts, so their rules apply. Emails go out as Oban jobs to the local mailbox; matching
# is run here, in the same transaction as each Space Request, so the matching job queued with
# it finds nothing left to add.
{example_conversations, _bindings} =
  __DIR__
  |> Path.join("seeds/conversations.exs")
  |> Code.eval_file()

panel_options = %{panel_url: AwareRentalWeb.Endpoint.url() <> "/panel/zapytania"}
seeded_at = DateTime.utc_now(:second)
today = Date.utc_today()
days_before_now = fn days -> DateTime.add(seeded_at, -days, :day) end

demo_scope =
  demo_email
  |> Accounts.get_user_by_email()
  |> Repo.preload(:owner)
  |> Scope.for_user()

demo_property_ids =
  Property
  |> from(as: :property)
  |> where([property: property], property.owner_id == ^demo_scope.owner.id)
  |> select([property: property], property.id)
  |> Repo.all()

backdate_inquiries = fn inquiry_ids, inserted_at ->
  Inquiry
  |> from(as: :inquiry)
  |> where([inquiry: inquiry], inquiry.id in ^inquiry_ids)
  |> Repo.update_all(set: [inserted_at: inserted_at, updated_at: inserted_at])

  Message
  |> from(as: :message)
  |> where([message: message], message.inquiry_id in ^inquiry_ids)
  |> Repo.update_all(set: [inserted_at: inserted_at])
end

backdate_newest_message = fn inquiry_id, inserted_at ->
  newest_message_id =
    Message
    |> from(as: :message)
    |> where([message: message], message.inquiry_id == ^inquiry_id)
    |> order_by([message: message], desc: message.id)
    |> limit(1)
    |> select([message: message], message.id)

  Message
  |> from(as: :message)
  |> where([message: message], message.id in subquery(newest_message_id))
  |> Repo.update_all(set: [inserted_at: inserted_at])
end

answer_as_owner = fn
  inquiry, %{reply: %{days_ago: days_ago, body: body}} ->
    {:ok, _inquiry} = Inquiries.reply(demo_scope, inquiry.id, %{body: body})
    backdate_newest_message.(inquiry.id, days_before_now.(days_ago))

  inquiry, %{visit_proposed: %{days_ago: days_ago}} ->
    {:ok, _inquiry} = Inquiries.propose_visit(demo_scope, inquiry.id)
    backdate_newest_message.(inquiry.id, days_before_now.(days_ago))

  _inquiry, _example ->
    :no_answer
end

set_example_status = fn
  _inquiry, nil -> :unchanged
  inquiry, status -> {:ok, _inquiry} = Inquiries.set_status(demo_scope, inquiry.id, status)
end

demo_property_named = fn name ->
  Property
  |> from(as: :property)
  |> where([property: property], property.owner_id == ^demo_scope.owner.id)
  |> where([property: property], property.name == ^name)
  |> Repo.one!()
end

example_inquiry_exists? = fn property, email ->
  Inquiry
  |> from(as: :inquiry)
  |> where([inquiry: inquiry], inquiry.property_id == ^property.id and inquiry.email == ^email)
  |> Repo.exists?()
end

example_space_request_exists? = fn email ->
  SpaceRequest
  |> from(as: :space_request)
  |> where([space_request: space_request], space_request.email == ^email)
  |> Repo.exists?()
end

Enum.each(example_conversations.inquiries, fn example ->
  property = demo_property_named.(example.property)

  unless example_inquiry_exists?.(property, example.attrs.email) do
    {:ok, _inquiry} =
      Repo.transact(fn ->
        {:ok, inquiry} = Inquiries.create_inquiry(property, example.attrs, panel_options)
        backdate_inquiries.([inquiry.id], days_before_now.(example.days_ago))
        answer_as_owner.(inquiry, example)
        set_example_status.(inquiry, Map.get(example, :status))
        {:ok, inquiry}
      end)
  end
end)

Enum.each(example_conversations.space_requests, fn example ->
  unless example_space_request_exists?.(example.attrs.email) do
    {:ok, _space_request} =
      Repo.transact(fn ->
        inserted_at = days_before_now.(example.days_ago)
        {:ok, space_request} = SpaceRequests.create_space_request(example.attrs, panel_options)
        {:ok, inquiries} = Inquiries.create_for_space_request(space_request, panel_options)

        SpaceRequest
        |> from(as: :space_request)
        |> where([space_request: space_request], space_request.id == ^space_request.id)
        |> Repo.update_all(set: [inserted_at: inserted_at, updated_at: inserted_at])

        backdate_inquiries.(Enum.map(inquiries, & &1.id), inserted_at)

        inquiries
        |> Enum.find(&(&1.property_id in demo_property_ids))
        |> set_example_status.(Map.get(example, :demo_owner_status))

        {:ok, space_request}
      end)
  end
end)

ExampleProperties.set_dates(today)

# The examples' photos are copied into the uploads directory; the tests switch this off.
if Application.get_env(:aware_rental, :seed_example_photos, true) do
  ExampleProperties.attach_photos()
end
