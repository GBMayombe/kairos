defmodule Kairos.Accounts do
  @moduledoc """
  Accounts and their sessions.
  """
  alias Kairos.Accounts.{Account, AccountToken}
  alias Kairos.Repo

  @doc """
  Checks a username and password.

  A suspended account is only reported as such when the password is correct, so
  that the answer does not reveal which usernames exist.
  """
  def authenticate(username, password) when is_binary(username) and is_binary(password) do
    account = Repo.get_by(Account, username: username)

    cond do
      not valid_password?(account, password) -> {:error, :invalid_credentials}
      account.status == :suspended -> {:error, :suspended}
      account.status == :active -> {:ok, account}
      true -> {:error, :invalid_credentials}
    end
  end

  defp valid_password?(%Account{password_hash: hash}, password) when is_binary(hash) do
    Argon2.verify_pass(password, hash)
  end

  # Takes as long as a real check, so that timing does not reveal which usernames exist.
  defp valid_password?(_account, _password), do: Argon2.no_user_verify()

  @doc """
  Starts a session and returns its token.
  """
  def create_session_token(%Account{} = account) do
    {token, account_token} = AccountToken.build_session_token(account)
    Repo.insert!(account_token)
    token
  end

  @doc """
  Returns the active account a session token belongs to, or `nil`.
  """
  def get_account_by_session_token(token) do
    token |> AccountToken.account_by_session_token_query() |> Repo.one()
  end

  @doc """
  Ends a session.
  """
  def delete_session_token(token) do
    token |> AccountToken.by_token_and_context_query(:session) |> Repo.delete_all()
    :ok
  end
end
