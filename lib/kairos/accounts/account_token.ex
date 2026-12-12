defmodule Kairos.Accounts.AccountToken do
  @moduledoc """
  A token that identifies an account for a limited time.

  Only the hash is stored, so reading the database is not enough to use a token.
  """
  use Ecto.Schema
  import Ecto.Query

  alias Kairos.Accounts.{Account, AccountToken}

  @token_bytes 32
  @session_validity_in_days 14

  schema "account_tokens" do
    field :context, Ecto.Enum, values: [:registration, :session, :password_reset]
    field :token_hash, :binary, redact: true
    field :expires_at, :utc_datetime

    belongs_to :account, Account

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @doc """
  Builds a session token, returned with the record to save.
  """
  def build_session_token(%Account{} = account) do
    token = :crypto.strong_rand_bytes(@token_bytes)

    expires_at =
      DateTime.utc_now(:second) |> DateTime.add(@session_validity_in_days, :day)

    {token,
     %AccountToken{
       account_id: account.id,
       context: :session,
       token_hash: hash(token),
       expires_at: expires_at
     }}
  end

  @doc """
  Query for the token record in the given context, expired or not.
  """
  def by_token_and_context_query(token, context) do
    from AccountToken, where: [token_hash: ^hash(token), context: ^context]
  end

  @doc """
  Query for the active account that an unexpired session token belongs to.
  """
  def account_by_session_token_query(token) do
    from token in by_token_and_context_query(token, :session),
      join: account in assoc(token, :account),
      where: token.expires_at > ^DateTime.utc_now(:second) and account.status == :active,
      select: account
  end

  defp hash(token), do: :crypto.hash(:sha256, token)
end
