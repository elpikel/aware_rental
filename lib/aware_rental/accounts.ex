defmodule AwareRental.Accounts do
  @moduledoc false

  import Ecto.Query

  alias AwareRental.Accounts.CallRequest
  alias AwareRental.Accounts.OwnerRegistration
  alias AwareRental.Accounts.TeamNotifier
  alias AwareRental.Accounts.User
  alias AwareRental.Accounts.UserNotifier
  alias AwareRental.Accounts.UserToken
  alias AwareRental.Mailer
  alias AwareRental.Owners.Owner
  alias AwareRental.Repo
  alias AwareRental.Workers.DeliverTeamEmail

  require Logger

  def change_owner_registration(attrs) do
    OwnerRegistration.changeset(attrs)
  end

  def register_owner_user(attrs) do
    with {:ok, registration} <- validate_registration(attrs) do
      case insert_owner_user(registration) do
        {:ok, %User{}} -> {:ok, :accepted}
        {:error, %Ecto.Changeset{errors: [email: _taken]}} -> {:ok, :accepted}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  def create_call_request(attrs) do
    with {:ok, registration} <- validate_registration(attrs) do
      Repo.transact(fn ->
        with {:ok, call_request} <-
               registration |> CallRequest.from_registration() |> Repo.insert(),
             {:ok, _job} <-
               Oban.insert(
                 DeliverTeamEmail.job(%{email: :call_request, call_request_id: call_request.id})
               ) do
          {:ok, call_request}
        end
      end)
    end
  end

  def deliver_team_email(%{email: :owner_registration, user_id: user_id}) do
    User
    |> from(as: :user)
    |> where([user: user], user.id == ^user_id)
    |> preload(:owner)
    |> Repo.one()
    |> case do
      %User{} = user -> TeamNotifier.deliver_owner_registration(user)
      nil -> {:error, :not_found}
    end
  end

  def deliver_team_email(%{email: :call_request, call_request_id: call_request_id}) do
    case Repo.get(CallRequest, call_request_id) do
      %CallRequest{} = call_request -> TeamNotifier.deliver_call_request(call_request)
      nil -> {:error, :not_found}
    end
  end

  def get_user_by_email(email) when is_binary(email) do
    Repo.get_by(User, email: email)
  end

  def list_owner_user_ids(owner_id) when is_integer(owner_id) do
    owner_id
    |> approved_owner_users_query()
    |> order_by([user: user], asc: user.id)
    |> select([user: user], user.id)
    |> Repo.all()
  end

  def get_owner_user_email(owner_id, user_id) when is_integer(owner_id) do
    owner_id
    |> approved_owner_users_query()
    |> where([user: user], user.id == ^user_id)
    |> select([user: user], user.email)
    |> Repo.one()
  end

  def approve_user(%User{approved_at: nil} = user, set_password_url_fun) do
    user
    |> User.approval_changeset()
    |> Repo.update!()
    |> deliver_approval_link(set_password_url_fun, :approved)
  end

  def approve_user(%User{hashed_password: nil} = user, set_password_url_fun) do
    deliver_approval_link(user, set_password_url_fun, :link_resent)
  end

  def approve_user(%User{}, _set_password_url_fun), do: {:ok, :already_active}

  def get_user_by_email_and_password(email, password)
      when is_binary(email) and is_binary(password) do
    user = get_approved_user_by_email(email)

    if User.valid_password?(user, password), do: user
  end

  def generate_user_session_token(%User{} = user) do
    %{token: token, user_token: user_token} = UserToken.build_session_token(user)
    Repo.insert!(user_token)
    token
  end

  def get_user_by_session_token(token) when is_binary(token) do
    token
    |> UserToken.verify_session_token_query()
    |> Repo.one()
  end

  def delete_user_session_token(token) when is_binary(token) do
    token
    |> UserToken.session_token_query()
    |> Repo.delete_all()

    :ok
  end

  def deliver_set_password_instructions(%User{} = user, set_password_url_fun)
      when is_function(set_password_url_fun, 1) do
    %{encoded_token: encoded_token, user_token: user_token} =
      UserToken.build_set_password_token(user)

    Repo.insert!(user_token)

    UserNotifier.deliver_set_password_instructions(user, %{
      url: set_password_url_fun.(encoded_token),
      validity_hours: password_link_validity_hours()
    })
  end

  def password_link_validity_hours,
    do: Application.fetch_env!(:aware_rental, :password_link_validity_hours)

  def request_password_reset(email, set_password_url_fun)
      when is_binary(email) and is_function(set_password_url_fun, 1) do
    case get_approved_user_by_email(email) do
      %User{} = user -> send_password_reset(user, set_password_url_fun)
      nil -> :ok
    end
  end

  def request_password_reset(_email, _set_password_url_fun), do: :ok

  def get_user_by_set_password_token(encoded_token) do
    case UserToken.verify_set_password_token_query(encoded_token, password_link_validity_hours()) do
      {:ok, query} -> Repo.one(query)
      :error -> nil
    end
  end

  def set_user_password(%User{} = user, attrs) do
    changeset = User.password_changeset(user, attrs)

    Repo.transact(fn ->
      with {:ok, user} <- Repo.update(changeset) do
        {_count, deleted_tokens} =
          user
          |> UserToken.by_user_query()
          |> select([user_token: user_token], user_token)
          |> Repo.delete_all()

        {:ok, %{user: user, deleted_session_tokens: session_tokens(deleted_tokens)}}
      end
    end)
  end

  def change_user_password(%User{} = user, attrs \\ %{}) do
    User.password_changeset(user, attrs, hash_password: false)
  end

  defp validate_registration(attrs) do
    attrs
    |> OwnerRegistration.changeset()
    |> Ecto.Changeset.apply_action(:insert)
  end

  defp insert_owner_user(%OwnerRegistration{} = registration) do
    Repo.transact(fn ->
      with {:ok, owner} <-
             %Owner{} |> Owner.changeset(%{name: registration.company}) |> Repo.insert(),
           {:ok, user} <- registration |> User.registration_changeset(owner) |> Repo.insert(),
           {:ok, _job} <-
             Oban.insert(DeliverTeamEmail.job(%{email: :owner_registration, user_id: user.id})) do
        {:ok, user}
      end
    end)
  end

  defp approved_owner_users_query(owner_id) do
    User
    |> from(as: :user)
    |> where([user: user], user.owner_id == ^owner_id)
    |> where([user: user], not is_nil(user.approved_at))
  end

  defp deliver_approval_link(%User{} = user, set_password_url_fun, outcome) do
    case deliver_set_password_instructions(user, set_password_url_fun) do
      {:ok, _email} ->
        {:ok, outcome}

      {:error, reason} ->
        log_undelivered({:error, reason}, "User #{user.id} approval set-password email")
        {:error, :link_not_delivered}
    end
  end

  defp log_undelivered({:ok, _delivery}, _description), do: :ok

  defp log_undelivered({:error, reason}, description) do
    Logger.error("#{description} was not delivered: #{Mailer.failure_type(reason)}")
  end

  defp get_approved_user_by_email(email) do
    User
    |> from(as: :user)
    |> where([user: user], user.email == ^email)
    |> where([user: user], not is_nil(user.approved_at))
    |> Repo.one()
  end

  defp send_password_reset(user, set_password_url_fun) do
    user
    |> deliver_set_password_instructions(set_password_url_fun)
    |> log_undelivered("User #{user.id} set-password email")

    :ok
  end

  defp session_tokens(user_tokens) do
    user_tokens
    |> Enum.filter(&UserToken.session?/1)
    |> Enum.map(& &1.token)
  end
end
