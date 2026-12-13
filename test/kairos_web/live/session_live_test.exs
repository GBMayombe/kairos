defmodule KairosWeb.SessionLiveTest do
  use KairosWeb.ConnCase, async: true

  import Kairos.AccountsFixtures
  import Phoenix.LiveViewTest

  test "the form logs in through the session controller", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/login")

    conn =
      view
      |> form("#login-form",
        account: %{username: account_fixture().username, password: valid_password()}
      )
      |> submit_form(conn)

    assert redirected_to(conn) == ~p"/workspaces"
    assert get_session(conn, :account_token)
  end

  test "the password can be shown", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/login")
    assert has_element?(view, "#account_password[type=password]")
    assert has_element?(view, "#account_password-reveal[aria-label]")
  end

  test "logged-in accounts are sent to their workspaces", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/workspaces"}}} =
             conn |> log_in(account_fixture()) |> live(~p"/login")
  end
end
