defmodule KairosWeb.AccountAuth do
  @moduledoc """
  Keeps track of the logged-in account in the session cookie.
  """
  use KairosWeb, :verified_routes

  import Plug.Conn
  import Phoenix.Controller

  alias Kairos.Accounts
  alias Kairos.Accounts.Scope

  @doc """
  Logs the account in and redirects.
  """
  def log_in_account(conn, account) do
    token = Accounts.create_session_token(account)

    conn
    |> renew_session()
    |> put_session(:account_token, token)
    |> redirect(to: ~p"/")
  end

  @doc """
  Logs the account out, if any, and redirects.
  """
  def log_out_account(conn) do
    if token = get_session(conn, :account_token), do: Accounts.delete_session_token(token)

    conn
    |> renew_session()
    |> redirect(to: ~p"/")
  end

  @doc """
  Plug that assigns `current_scope` from the session token.
  """
  def fetch_current_scope(conn, _opts) do
    token = get_session(conn, :account_token)
    account = token && Accounts.get_account_by_session_token(token)
    assign(conn, :current_scope, Scope.for_account(account))
  end

  @doc """
  Plug for pages that are only for logged-out visitors.
  """
  def redirect_if_authenticated(conn, _opts) do
    if conn.assigns.current_scope do
      conn |> redirect(to: ~p"/") |> halt()
    else
      conn
    end
  end

  # A new session id and CSRF token prevent session fixation. The language is
  # the only thing worth keeping.
  defp renew_session(conn) do
    locale = get_session(conn, :locale)
    delete_csrf_token()

    conn =
      conn
      |> configure_session(renew: true)
      |> clear_session()

    if locale, do: put_session(conn, :locale, locale), else: conn
  end
end
