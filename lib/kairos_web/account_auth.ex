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
  Logs the account in and redirects to the page it wanted, or its workspaces.
  """
  def log_in_account(conn, account) do
    token = Accounts.create_session_token(account)
    return_to = get_session(conn, :return_to) || signed_in_path()

    conn
    |> renew_session()
    |> put_session(:account_token, token)
    |> put_session(:live_socket_id, live_socket_id(account))
    |> redirect(to: return_to)
  end

  @doc """
  Logs the account out, if any, and redirects.

  Its open LiveViews are disconnected. Those of other browsers reconnect by
  themselves, because their session token still works.
  """
  def log_out_account(conn) do
    if token = get_session(conn, :account_token), do: Accounts.delete_session_token(token)

    if scope = conn.assigns.current_scope do
      KairosWeb.Endpoint.broadcast(live_socket_id(scope.account), "disconnect", %{})
    end

    conn
    |> renew_session()
    |> redirect(to: ~p"/")
  end

  @doc """
  Plug that assigns `current_scope` from the session token.
  """
  def fetch_current_scope(conn, _opts) do
    assign(conn, :current_scope, conn |> get_session(:account_token) |> scope_for_token())
  end

  @doc """
  Plug for pages that need an account. After logging in, the visitor returns to
  the page they wanted.
  """
  def require_authenticated(%{assigns: %{current_scope: nil}} = conn, _opts) do
    conn =
      if conn.method == "GET", do: put_session(conn, :return_to, current_path(conn)), else: conn

    conn |> redirect(to: ~p"/login") |> halt()
  end

  def require_authenticated(conn, _opts), do: conn

  @doc """
  Same check for LiveViews, which also assigns `current_scope`.
  """
  def on_mount(:require_authenticated, _params, session, socket) do
    socket =
      Phoenix.Component.assign_new(socket, :current_scope, fn ->
        scope_for_token(session["account_token"])
      end)

    if socket.assigns.current_scope do
      {:cont, socket}
    else
      {:halt, Phoenix.LiveView.redirect(socket, to: ~p"/login")}
    end
  end

  @doc """
  Plug for pages that are only for logged-out visitors.
  """
  def redirect_if_authenticated(conn, _opts) do
    if conn.assigns.current_scope do
      conn |> redirect(to: signed_in_path()) |> halt()
    else
      conn
    end
  end

  @doc """
  The page where logged-in accounts start.
  """
  def signed_in_path, do: ~p"/workspaces"

  defp scope_for_token(nil), do: nil

  defp scope_for_token(token) do
    token |> Accounts.get_account_by_session_token() |> Scope.for_account()
  end

  defp live_socket_id(account), do: "account_sessions:#{account.uuid}"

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
