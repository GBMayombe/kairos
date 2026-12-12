defmodule KairosWeb.SessionController do
  use KairosWeb, :controller

  alias Kairos.Accounts
  alias KairosWeb.AccountAuth

  def create(conn, %{"account" => %{"username" => username, "password" => password}})
      when is_binary(username) and is_binary(password) do
    case Accounts.authenticate(username, password) do
      {:ok, account} ->
        AccountAuth.log_in_account(conn, account)

      {:error, reason} ->
        conn
        |> put_flash(:error, error_message(reason))
        |> put_flash(:username, String.slice(username, 0, 160))
        |> redirect(to: ~p"/login")
    end
  end

  def delete(conn, _params), do: AccountAuth.log_out_account(conn)

  defp error_message(:invalid_credentials), do: gettext("Wrong username or password.")

  defp error_message(:suspended),
    do: gettext("Your account is suspended. Contact your administrator.")
end
