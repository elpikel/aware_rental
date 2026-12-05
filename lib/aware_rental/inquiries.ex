defmodule AwareRental.Inquiries do
  @moduledoc false

  import Ecto.Query

  require Logger

  alias AwareRental.Accounts
  alias AwareRental.Accounts.Scope
  alias AwareRental.Accounts.User
  alias AwareRental.Inquiries.Inquiry
  alias AwareRental.Inquiries.Message
  alias AwareRental.Inquiries.Notifier
  alias AwareRental.Mailer
  alias AwareRental.Owners.Owner
  alias AwareRental.Properties
  alias AwareRental.Properties.Filter
  alias AwareRental.Properties.Property
  alias AwareRental.Repo
  alias AwareRental.SpaceRequests.SpaceRequest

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
           {:ok, _message} <- add_tenant_message(inquiry, inquiry.message) do
        {:ok, inquiry}
      end
    end)
    |> case do
      {:ok, inquiry} ->
        inquiry = %{inquiry | property: Repo.preload(property, :owner)}
        confirm_to_tenant(inquiry)
        notify_owner_users(inquiry, panel_url)
        {:ok, inquiry}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  def create_for_space_request(%SpaceRequest{} = space_request, %{panel_url: panel_url}) do
    matches =
      Properties.best_matches_for(%{
        voivodeship: space_request.voivodeship,
        area_min_m2: space_request.area_min_m2
      })

    Repo.transact(fn -> insert_space_request_inquiries(space_request, matches) end)
    |> case do
      {:ok, inquiries} ->
        Enum.each(inquiries, &notify_owner_users(&1, panel_url))
        {:ok, inquiries}

      {:error, reason} ->
        Logger.error(
          "Space Request #{space_request.id} was not matched to Properties: #{failure_type(reason)}"
        )

        {:error, reason}
    end
  end

  def filter_from_params(params) when is_map(params) do
    %{
      status: enum_from_param(Inquiry.statuses(), params["status"]),
      property_id: id_from_param(params["property_id"]),
      kind: enum_from_param(Inquiry.kinds(), params["kind"])
    }
  end

  def list_owner_inquiries(%Scope{} = scope, %{
        status: status,
        property_id: property_id,
        kind: kind
      }) do
    scope
    |> owner_inquiries_query()
    |> where_field(:status, status)
    |> where_field(:property_id, property_id)
    |> where_field(:kind, kind)
    |> order_by([inquiry: inquiry], desc: inquiry.inserted_at, desc: inquiry.id)
    |> preload([property: property], property: property)
    |> Repo.all()
  end

  def get_owner_inquiry!(%Scope{} = scope, inquiry_id) do
    scope
    |> owner_inquiry_query(inquiry_id)
    |> preload([property: property], [:messages, property: property])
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
    |> owner_inquiries_query()
    |> join(:inner, [inquiry: inquiry], space_request in assoc(inquiry, :space_request),
      as: :space_request
    )
    |> where([inquiry: inquiry], inquiry.kind == :space_request and inquiry.status != :closed)
    |> order_by([inquiry: inquiry], desc: inquiry.inserted_at, desc: inquiry.id)
    |> limit_to(options[:limit])
    |> select([inquiry: inquiry, property: property, space_request: space_request], %{
      inquiry_id: inquiry.id,
      property_name: property.name,
      space_request: struct(space_request, ^SpaceRequest.parameter_fields())
    })
    |> Repo.all()
    |> Enum.map(&matched_request_summary/1)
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

  defp limit_to(query, nil), do: query
  defp limit_to(query, count) when is_integer(count) and count > 0, do: limit(query, ^count)

  defp matched_request_summary(%{space_request: %SpaceRequest{} = space_request} = match) do
    %{
      inquiry_id: match.inquiry_id,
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

  defp insert_space_request_inquiries(%SpaceRequest{} = space_request, matches) do
    Enum.reduce_while(matches, {:ok, []}, fn %Property{} = property, {:ok, inquiries} ->
      with {:ok, inquiry} <-
             space_request |> Inquiry.space_request_changeset(property) |> Repo.insert(),
           {:ok, _message} <- add_tenant_message(inquiry, space_request.other_requirements) do
        inquiry = %{inquiry | property: property, message: space_request.other_requirements}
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

  defp send_owner_message(%Scope{user: user, owner: owner}, %Inquiry{} = inquiry, %{
         attrs: attrs,
         status: status
       }) do
    Repo.transact(fn ->
      with {:ok, message} <-
             %Message{inquiry_id: inquiry.id, author: :owner, user_id: user.id}
             |> Message.changeset(attrs)
             |> Repo.insert(),
           {:ok, _inquiry} <-
             inquiry |> Ecto.Changeset.change(status: status) |> Repo.update() do
        {:ok, message}
      end
    end)
    |> case do
      {:ok, message} ->
        inquiry = %{inquiry | status: status}

        inquiry
        |> Notifier.deliver_reply(%{body: message.body, user: user, owner: owner})
        |> log_undelivered("Inquiry #{inquiry.id} reply email")

        {:ok, Repo.preload(inquiry, :messages, force: true)}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  defp confirm_to_tenant(%Inquiry{} = inquiry) do
    inquiry
    |> Notifier.deliver_confirmation()
    |> log_undelivered("Inquiry #{inquiry.id} confirmation email")
  end

  defp notify_owner_users(%Inquiry{property: %Property{owner_id: owner_id}} = inquiry, panel_url) do
    owner_id
    |> Accounts.list_owner_user_emails()
    |> Enum.each(fn owner_user_email ->
      inquiry
      |> Notifier.deliver_owner_notification(%{to: owner_user_email, panel_url: panel_url})
      |> log_undelivered("Inquiry #{inquiry.id} Owner notification email")
    end)
  end

  defp log_undelivered({:ok, _delivery}, _description), do: :ok

  defp log_undelivered({:error, reason}, description) do
    Logger.error("#{description} was not delivered: #{Mailer.failure_type(reason)}")
  end

  defp failure_type(%Ecto.Changeset{errors: errors}),
    do: "invalid #{errors |> Keyword.keys() |> Enum.map_join(", ", &Atom.to_string/1)}"

  defp failure_type(reason), do: Mailer.failure_type(reason)
end
