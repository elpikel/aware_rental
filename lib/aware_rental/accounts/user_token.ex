defmodule AwareRental.Accounts.UserToken do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Query

  alias AwareRental.Accounts.User

  @hash_algorithm :sha256
  @random_bytes 32
  @session_validity_in_days 14
  @session_context "session"
  @set_password_context "set_password"

  schema "users_tokens" do
    field :token, :binary
    field :context, :string
    field :sent_to, :string

    belongs_to :user, User

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def build_session_token(%User{} = user) do
    token = :crypto.strong_rand_bytes(@random_bytes)

    %{
      token: token,
      user_token: %__MODULE__{token: token, context: @session_context, user_id: user.id}
    }
  end

  def session?(%__MODULE__{context: context}), do: context == @session_context

  def session_token_query(token), do: by_token_and_context_query(token, @session_context)

  def verify_session_token_query(token) do
    token
    |> session_token_query()
    |> join(:inner, [user_token: user_token], user in assoc(user_token, :user), as: :user)
    |> join(:inner, [user: user], owner in assoc(user, :owner), as: :owner)
    |> where(
      [user_token: user_token],
      user_token.inserted_at > ago(@session_validity_in_days, "day")
    )
    |> where([user: user], not is_nil(user.approved_at))
    |> select([user_token: user_token, user: user, owner: owner], %{
      user: %{user | owner: owner},
      inserted_at: user_token.inserted_at
    })
  end

  def build_set_password_token(%User{} = user) do
    token = :crypto.strong_rand_bytes(@random_bytes)

    %{
      encoded_token: Base.url_encode64(token, padding: false),
      user_token: %__MODULE__{
        token: :crypto.hash(@hash_algorithm, token),
        context: @set_password_context,
        sent_to: user.email,
        user_id: user.id
      }
    }
  end

  def verify_set_password_token_query(encoded_token, validity_hours)
      when is_binary(encoded_token) and is_integer(validity_hours) do
    case Base.url_decode64(encoded_token, padding: false) do
      {:ok, token} ->
        query =
          @hash_algorithm
          |> :crypto.hash(token)
          |> by_token_and_context_query(@set_password_context)
          |> join(:inner, [user_token: user_token], user in assoc(user_token, :user), as: :user)
          |> where(
            [user_token: user_token],
            user_token.inserted_at > ago(^validity_hours, "hour")
          )
          |> where([user_token: user_token, user: user], user_token.sent_to == user.email)
          |> where([user: user], not is_nil(user.approved_at))
          |> select([user: user], user)

        {:ok, query}

      :error ->
        :error
    end
  end

  def verify_set_password_token_query(_encoded_token, _validity_hours), do: :error

  def by_user_query(%User{id: user_id}) do
    __MODULE__
    |> from(as: :user_token)
    |> where([user_token: user_token], user_token.user_id == ^user_id)
  end

  defp by_token_and_context_query(token, context) do
    __MODULE__
    |> from(as: :user_token)
    |> where([user_token: user_token], user_token.token == ^token)
    |> where([user_token: user_token], user_token.context == ^context)
  end
end
