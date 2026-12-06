defmodule AwareRental.Inquiries do
  @moduledoc false

  import Ecto.Query

  alias AwareRental.Accounts
  alias AwareRental.Accounts.Scope
  alias AwareRental.Accounts.User
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Inquiries.Message
  alias AwareRental.Inquiries.Notifier
  alias AwareRental.Jobs
  alias AwareRental.Owners.Owner
  alias AwareRental.Properties
  alias AwareRental.Properties.Filter
  alias AwareRental.Properties.Property
  alias AwareRental.Repo
  alias AwareRental.SpaceRequests.SpaceRequest
  alias AwareRental.Workers.DeliverInquiryEmail

  @bigint_range -9_223_372_036_854_775_808..9_223_372_036_854_775_807
  @visit_proposal "Proponujemy wizytę na miejscu. Prosimy o dogodny termin."

  def prefilled_inquiry(%Property{} = property, %Filter{} = search) do
    %Inquiry{
      area_needed_m2: property.available_area_m2,
      move_in: Filter.move_in(search)
    }
  end

  def change_inquiry(%Inquiry{} = inquiry, attrs) do
    Inquiry.changeset(inquiry, attrs)
  end

  def create_inquiry(%Property{published_at: %DateTime{}} = property, attrs, %{
        panel_url: panel_url
      }) do
    changeset = Inquiry.changeset(%Inquiry{property_id: property.id}, attrs)

    Repo.transact(fn ->
      with {:ok, inquiry} <- Repo.insert(changeset),
           {:ok, _message} <- add_tenant_message(inquiry, inquiry.message),
           {:ok, _jobs} <-
             Jobs.insert_each([
               DeliverInquiryEmail.job(%{email: :tenant_confirmation, inquiry_id: inquiry.id})
               | owner_notification_jobs(inquiry, %{
                   owner_id: property.owner_id,
                   panel_url: panel_url
                 })
             ]) do
        {:ok, %{inquiry | property: Repo.preload(property, :owner)}}
      end
    end)
  end

  def create_for_space_request(%SpaceRequest{} = space_request, %{panel_url: panel_url}) do
    matches =
      Properties.best_matches_for(%{
        voivodeship: space_request.voivodeship,
        area_min_m2: space_request.area_min_m2
      })

    Repo.transact(fn ->
      matched_owner_ids = matched_owner_ids(space_request)

      matches
      |> Enum.reject(&(&1.owner_id in matched_owner_ids))
      |> insert_space_request_inquiries(%{space_request: space_request, panel_url: panel_url})
    end)
  end

  def deliver_email(%{email: :tenant_confirmation, inquiry_id: inquiry_id}) do
    with {:ok, inquiry} <- fetch_inquiry_for_email(inquiry_id),
         true <- inquiry.kind in Inquiry.form_kinds() do
      Notifier.deliver_confirmation(inquiry)
    else
      false -> {:error, :not_found}
      {:error, :not_found} -> {:error, :not_found}
    end
  end

  def deliver_email(%{
        email: :owner_notification,
        inquiry_id: inquiry_id,
        user_id: user_id,
        panel_url: panel_url
      }) do
    with {:ok, inquiry} <- fetch_inquiry_for_email(inquiry_id),
         {:ok, owner_user_email} <- fetch_owner_user_email(inquiry, user_id) do
      Notifier.deliver_owner_notification(inquiry, %{to: owner_user_email, panel_url: panel_url})
    end
  end

  def deliver_email(%{email: :reply, inquiry_id: inquiry_id, message_id: message_id}) do
    with {:ok, inquiry} <- fetch_inquiry_for_email(inquiry_id),
         {:ok, message} <- fetch_owner_message(inquiry, message_id) do
      Notifier.deliver_reply(inquiry, %{
        body: message.body,
        user: message.user,
        owner: inquiry.property.owner
      })
    end
  end

  def filter_from_params(params) when is_map(params) do
    %{
      status: enum_from_param(Inquiry.statuses(), params["status"]),
      property_id: id_from_param(params["property_id"]),
      kind: enum_from_param(Inquiry.kinds(), params["kind"])
    }
  end

  def list_owner_inquiries(%Scope{} = scope, filters, %{limit: limit, after: after_row})
      when is_integer(limit) and limit > 0 do
    scope
    |> ordered_owner_inquiries_query(filters)
    |> where_older_than(after_row)
    |> limit(^limit)
    |> preload([property: property], property: property)
    |> preload(:space_request)
    |> Repo.all()
  end

  def count_owner_inquiries(%Scope{} = scope, filters) do
    scope
    |> filtered_owner_inquiries_query(filters)
    |> select([inquiry: inquiry], count(inquiry.id))
    |> Repo.one!()
  end

  def get_owner_inquiry!(%Scope{} = scope, inquiry_id) do
    scope
    |> owner_inquiry_query(inquiry_id)
    |> preload([property: property], [:messages, property: property])
    |> preload(:space_request)
    |> Repo.one!()
  end

  def reply(%Scope{user: %User{}} = scope, inquiry_id, attrs) do
    inquiry = get_owner_inquiry!(scope, inquiry_id)
    send_owner_message(scope, inquiry, %{attrs: attrs, status: reply_status(inquiry.status)})
  end

  def propose_visit(%Scope{user: %User{}} = scope, inquiry_id) do
    inquiry = get_owner_inquiry!(scope, inquiry_id)
    send_owner_message(scope, inquiry, %{attrs: %{body: @visit_proposal}, status: :visit})
  end

  def set_status(%Scope{} = scope, inquiry_id, status) do
    scope
    |> get_owner_inquiry!(inquiry_id)
    |> Inquiry.status_changeset(%{status: status})
    |> Repo.update()
  end

  def list_owner_matched_requests(%Scope{} = scope, options) when is_map(options) do
    scope
    |> owner_matched_requests_query(options)
    |> order_by([inquiry: inquiry], desc: inquiry.inserted_at, desc: inquiry.id)
    |> where_older_than(options[:after])
    |> limit_to(options[:limit])
    |> select([inquiry: inquiry, property: property, space_request: space_request], %{
      inquiry_id: inquiry.id,
      inserted_at: inquiry.inserted_at,
      property_name: property.name,
      space_request: struct(space_request, ^SpaceRequest.parameter_fields())
    })
    |> Repo.all()
    |> Enum.map(&matched_request_summary/1)
  end

  def count_owner_matched_requests(%Scope{} = scope, options) when is_map(options) do
    scope
    |> owner_matched_requests_query(options)
    |> select([inquiry: inquiry], count(inquiry.id))
    |> Repo.one!()
  end

  def owner_counts(%Scope{} = scope) do
    scope
    |> owner_inquiries_query()
    |> select([inquiry: inquiry], %{
      inquiries: count(inquiry.id),
      qualified: filter(count(inquiry.id), inquiry.status in ^[:qualified, :visit]),
      visits: filter(count(inquiry.id), inquiry.status == ^:visit)
    })
    |> Repo.one!()
  end

  defp owner_inquiries_query(%Scope{owner: %Owner{id: owner_id}}) do
    Inquiry
    |> from(as: :inquiry)
    |> join(:inner, [inquiry: inquiry], property in assoc(inquiry, :property), as: :property)
    |> where([property: property], property.owner_id == ^owner_id)
  end

  defp filtered_owner_inquiries_query(%Scope{} = scope, %{
         status: status,
         property_id: property_id,
         kind: kind
       }) do
    scope
    |> owner_inquiries_query()
    |> where_field(:status, status)
    |> where_field(:property_id, property_id)
    |> where_field(:kind, kind)
  end

  defp ordered_owner_inquiries_query(%Scope{} = scope, filters) do
    scope
    |> filtered_owner_inquiries_query(filters)
    |> order_by([inquiry: inquiry], desc: inquiry.inserted_at, desc: inquiry.id)
  end

  defp owner_matched_requests_query(%Scope{} = scope, options) do
    scope
    |> owner_inquiries_query()
    |> join(:inner, [inquiry: inquiry], space_request in assoc(inquiry, :space_request),
      as: :space_request
    )
    |> where([inquiry: inquiry], inquiry.kind == :space_request and inquiry.status != :closed)
    |> where_request_voivodeship(options[:voivodeship])
  end

  defp owner_inquiry_query(%Scope{} = scope, inquiry_id) do
    id = stored_id!(inquiry_id)

    scope
    |> owner_inquiries_query()
    |> where([inquiry: inquiry], inquiry.id == ^id)
  end

  defp stored_id!(id) do
    case Ecto.Type.cast(:id, id) do
      {:ok, stored_id} when stored_id in @bigint_range -> stored_id
      _not_a_stored_id -> raise Ecto.NoResultsError, queryable: Inquiry
    end
  end

  defp where_request_voivodeship(query, nil), do: query

  defp where_request_voivodeship(query, voivodeship) when is_atom(voivodeship) do
    where(
      query,
      [space_request: space_request],
      space_request.voivodeship == ^voivodeship or is_nil(space_request.voivodeship)
    )
  end

  defp limit_to(query, nil), do: query
  defp limit_to(query, count) when is_integer(count) and count > 0, do: limit(query, ^count)

  defp where_older_than(query, nil), do: query

  defp where_older_than(query, last_row) do
    %{inserted_at: inserted_at, id: id} = ordering_key(last_row)

    where(
      query,
      [inquiry: inquiry],
      fragment(
        "(?, ?) < (?, ?)",
        inquiry.inserted_at,
        inquiry.id,
        type(^inserted_at, :utc_datetime),
        type(^id, :id)
      )
    )
  end

  defp ordering_key(%Inquiry{inserted_at: inserted_at, id: id}),
    do: %{inserted_at: inserted_at, id: id}

  defp ordering_key(%{inquiry_id: id, inserted_at: inserted_at}),
    do: %{inserted_at: inserted_at, id: id}

  defp matched_request_summary(%{space_request: %SpaceRequest{} = space_request} = match) do
    %{
      inquiry_id: match.inquiry_id,
      inserted_at: match.inserted_at,
      property_name: match.property_name,
      area_min_m2: space_request.area_min_m2,
      voivodeship: space_request.voivodeship,
      move_in: space_request.move_in,
      requirements: SpaceRequest.requirement_keys(space_request)
    }
  end

  defp where_field(query, _field, nil), do: query

  defp where_field(query, field, value) do
    where(query, [inquiry: inquiry], field(inquiry, ^field) == ^value)
  end

  defp enum_from_param(values, param) when is_binary(param) do
    Enum.find(values, &(Atom.to_string(&1) == param))
  end

  defp enum_from_param(_values, _param), do: nil

  defp id_from_param(param) when is_binary(param) do
    case Integer.parse(param) do
      {id, ""} when id > 0 and id in @bigint_range -> id
      _not_an_id -> nil
    end
  end

  defp id_from_param(_param), do: nil

  defp add_tenant_message(_inquiry, nil), do: {:ok, nil}

  defp add_tenant_message(%Inquiry{id: inquiry_id}, body) do
    %Message{inquiry_id: inquiry_id, author: :tenant}
    |> Message.changeset(%{body: body})
    |> Repo.insert()
  end

  defp matched_owner_ids(%SpaceRequest{id: space_request_id}) do
    Inquiry
    |> from(as: :inquiry)
    |> join(:inner, [inquiry: inquiry], property in assoc(inquiry, :property), as: :property)
    |> where([inquiry: inquiry], inquiry.space_request_id == ^space_request_id)
    |> select([property: property], property.owner_id)
    |> Repo.all()
  end

  defp insert_space_request_inquiries(matches, %{
         space_request: %SpaceRequest{} = space_request,
         panel_url: panel_url
       }) do
    Enum.reduce_while(matches, {:ok, []}, fn %Property{} = property, {:ok, inquiries} ->
      with {:ok, inquiry} <-
             space_request |> Inquiry.space_request_changeset(property) |> Repo.insert(),
           {:ok, _message} <- add_tenant_message(inquiry, space_request.other_requirements),
           {:ok, _jobs} <-
             inquiry
             |> owner_notification_jobs(%{owner_id: property.owner_id, panel_url: panel_url})
             |> Jobs.insert_each() do
        {:cont, {:ok, [inquiry | inquiries]}}
      else
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
    |> case do
      {:ok, inquiries} -> {:ok, Enum.reverse(inquiries)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp reply_status(:new), do: :taken_up
  defp reply_status(status), do: status

  defp send_owner_message(%Scope{user: user}, %Inquiry{} = inquiry, %{
         attrs: attrs,
         status: status
       }) do
    Repo.transact(fn ->
      with {:ok, message} <-
             %Message{inquiry_id: inquiry.id, author: :owner, user_id: user.id}
             |> Message.changeset(attrs)
             |> Repo.insert(),
           {:ok, updated_inquiry} <-
             inquiry |> Ecto.Changeset.change(status: status) |> Repo.update(),
           {:ok, _job} <-
             Oban.insert(
               DeliverInquiryEmail.job(%{
                 email: :reply,
                 inquiry_id: inquiry.id,
                 message_id: message.id
               })
             ) do
        {:ok, Repo.preload(updated_inquiry, :messages, force: true)}
      end
    end)
  end

  defp owner_notification_jobs(%Inquiry{id: inquiry_id}, %{
         owner_id: owner_id,
         panel_url: panel_url
       }) do
    owner_id
    |> Accounts.list_owner_user_ids()
    |> Enum.map(fn user_id ->
      DeliverInquiryEmail.job(%{
        email: :owner_notification,
        inquiry_id: inquiry_id,
        user_id: user_id,
        panel_url: panel_url
      })
    end)
  end

  defp fetch_inquiry_for_email(inquiry_id) do
    Inquiry
    |> from(as: :inquiry)
    |> where([inquiry: inquiry], inquiry.id == ^inquiry_id)
    |> preload([:space_request, property: :owner])
    |> Repo.one()
    |> case do
      %Inquiry{} = inquiry -> {:ok, %{inquiry | message: opening_tenant_message(inquiry)}}
      nil -> {:error, :not_found}
    end
  end

  defp opening_tenant_message(%Inquiry{id: inquiry_id}) do
    Message
    |> from(as: :message)
    |> where([message: message], message.inquiry_id == ^inquiry_id and message.author == :tenant)
    |> order_by([message: message], asc: message.inserted_at, asc: message.id)
    |> limit(1)
    |> select([message: message], message.body)
    |> Repo.one()
  end

  defp fetch_owner_user_email(%Inquiry{property: %Property{owner_id: owner_id}}, user_id) do
    case Accounts.get_owner_user_email(owner_id, user_id) do
      nil -> {:error, :not_found}
      owner_user_email -> {:ok, owner_user_email}
    end
  end

  defp fetch_owner_message(%Inquiry{id: inquiry_id}, message_id) do
    Message
    |> from(as: :message)
    |> where(
      [message: message],
      message.id == ^message_id and message.inquiry_id == ^inquiry_id and
        message.author == :owner
    )
    |> preload(:user)
    |> Repo.one()
    |> case do
      %Message{user: %User{}} = message -> {:ok, message}
      _missing -> {:error, :not_found}
    end
  end
end
