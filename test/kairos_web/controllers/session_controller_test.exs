defmodule KairosWeb.SessionControllerTest do
  use KairosWeb.ConnCase, async: true

  import Kairos.AccountsFixtures

  alias Kairos.Accounts

  defp submit(conn, username, password) do
    post(conn, ~p"/login", account: %{username: username, password: password})
  end

  describe "POST /login" do
    test "starts a session and opens the workspaces", %{conn: conn} do
      account = account_fixture()
      conn = submit(conn, account.username, valid_password())

      assert redirected_to(conn) == ~p"/workspaces"
      token = get_session(conn, :account_token)
      assert Accounts.get_account_by_session_token(token).id == account.id
    end

    test "keeps the chosen language", %{conn: conn} do
      conn = put(conn, ~p"/locale", locale: "fr")
      conn = submit(conn, account_fixture().username, valid_password())
      assert get_session(conn, :locale) == "fr"
    end

    test "returns to the page the visitor wanted", %{conn: conn} do
      conn = get(conn, ~p"/workspaces/new")
      assert redirected_to(conn) == ~p"/login"

      conn = submit(conn, "nobody", "wrong")
      conn = submit(conn, account_fixture().username, valid_password())
      assert redirected_to(conn) == ~p"/workspaces/new"
      refute get_session(conn, :return_to)
    end

    test "returns to the login page with the username after an error", %{conn: conn} do
      conn = submit(conn, "nobody", "wrong")

      assert redirected_to(conn) == ~p"/login"
      refute get_session(conn, :account_token)
      assert Phoenix.Flash.get(conn.assigns.flash, :error) == "Wrong username or password."

      page = conn |> get(~p"/login") |> html_response(200) |> LazyHTML.from_document()
      assert LazyHTML.attribute(page["#account_username"], "value") == ["nobody"]
    end

    test "tells suspended accounts why they cannot log in", %{conn: conn} do
      conn = submit(conn, account_fixture(status: :suspended).username, valid_password())

      assert redirected_to(conn) == ~p"/login"
      refute get_session(conn, :account_token)
      assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "suspended"
    end

    test "is refused when the form is incomplete", %{conn: conn} do
      assert_error_sent 400, fn -> post(conn, ~p"/login", account: %{username: "alice"}) end
    end
  end

  describe "DELETE /logout" do
    test "ends the session", %{conn: conn} do
      conn = log_in(conn, account_fixture())
      token = get_session(conn, :account_token)
      conn = delete(conn, ~p"/logout")

      assert redirected_to(conn) == ~p"/"
      refute get_session(conn, :account_token)
      refute Accounts.get_account_by_session_token(token)
    end

    test "disconnects the open pages of the account", %{conn: conn} do
      conn = submit(conn, account_fixture().username, valid_password())
      topic = get_session(conn, :live_socket_id)
      KairosWeb.Endpoint.subscribe(topic)

      delete(conn, ~p"/logout")
      assert_receive %Phoenix.Socket.Broadcast{topic: ^topic, event: "disconnect"}
    end

    test "does nothing when logged out", %{conn: conn} do
      assert conn |> delete(~p"/logout") |> redirected_to() == ~p"/"
    end
  end
end
