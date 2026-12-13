defmodule KairosWeb.WorkspaceLiveTest do
  use KairosWeb.ConnCase, async: true

  import Kairos.AccountsFixtures
  import Kairos.WorkspacesFixtures
  import Phoenix.LiveViewTest

  alias Kairos.{Accounts, Repo}
  alias Kairos.Workspaces.Workspace

  defp log_in_as(%{conn: conn}, type) do
    account = account_fixture(type: type, first_name: "Alex", last_name: "Morgan")
    %{conn: log_in(conn, account), account: account}
  end

  describe "logged out" do
    test "visitors are sent to the login page", %{conn: conn} do
      for path <- [~p"/workspaces", ~p"/workspaces/new"] do
        assert {:error, {:redirect, %{to: "/login"}}} = live(conn, path)
      end
    end

    test "a page whose session has ended cannot connect", %{conn: conn} do
      conn = conn |> log_in(account_fixture(type: :admin)) |> get(~p"/workspaces")
      conn |> get_session(:account_token) |> Accounts.delete_session_token()

      assert {:error, {:redirect, %{to: "/login"}}} = live(conn)
    end
  end

  describe "as a sudo account" do
    setup context, do: log_in_as(context, :sudo)

    test "lists every workspace with its owner", %{conn: conn, account: account} do
      priya = account_fixture(type: :admin, first_name: "Priya", last_name: "Nair")
      own = workspace_fixture(account, description: "Sites and stock")
      foreign = workspace_fixture(priya)

      {:ok, view, _html} = live(conn, ~p"/workspaces")

      assert has_element?(view, "#workspaces-#{own.id}", "Owned by you")
      assert has_element?(view, "#workspaces-#{own.id}", "Sites and stock")
      assert has_element?(view, "#workspaces-#{own.id}", "0 projects")
      assert has_element?(view, "#workspaces-#{foreign.id}", "Owned by Priya Nair")
    end

    test "has Manage accounts in the navigation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/workspaces")
      assert has_element?(view, "#nav-accounts")
      assert has_element?(view, "#nav-workspaces[aria-current=page]")
    end

    test "has a notification bell in the header", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/workspaces")
      assert has_element?(view, "header #notifications-button[aria-label=Notifications]")
      refute has_element?(view, "#notifications-unread")

      view |> element("#notifications-button") |> render_click()
      assert has_element?(view, "#notifications-empty")

      view |> element("#notifications-button") |> render_click()
      refute has_element?(view, "#notifications-panel")
    end
  end

  describe "as an admin account" do
    setup context, do: log_in_as(context, :admin)

    test "only lists the workspaces it owns", %{conn: conn, account: account} do
      own = workspace_fixture(account)
      foreign = workspace_fixture(account_fixture(type: :admin))

      {:ok, view, _html} = live(conn, ~p"/workspaces")
      assert has_element?(view, "#workspaces-#{own.id}")
      refute has_element?(view, "#workspaces-#{foreign.id}")
    end

    test "does not have Manage accounts in the navigation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/workspaces")
      refute has_element?(view, "#nav-accounts")
      assert has_element?(view, "#nav-projects")
    end

    test "creates a workspace from the form above the list", %{conn: conn, account: account} do
      {:ok, view, _html} = live(conn, ~p"/workspaces")
      refute has_element?(view, "#workspace-form")

      view |> element("#new-workspace") |> render_click()
      assert_patch(view, ~p"/workspaces/new")
      assert has_element?(view, "#workspace-color-blue[checked]")

      view
      |> form("#workspace-form", workspace: %{name: "Website", color: "violet"})
      |> render_submit()

      assert_patch(view, ~p"/workspaces")
      workspace = Repo.get_by!(Workspace, name: "Website")
      assert workspace.owner_id == account.id
      assert workspace.color == :violet
      assert has_element?(view, "#workspaces-#{workspace.id}", "Owned by you")
      refute has_element?(view, "#workspace-form")
    end

    test "shows an error and keeps the color when the name is missing", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/workspaces/new")

      view
      |> form("#workspace-form", workspace: %{name: " ", color: "red"})
      |> render_submit()

      assert has_element?(view, "#workspace-form", "can't be blank")
      assert has_element?(view, "#workspace-color-red[checked]")
      refute Repo.exists?(Workspace)
    end

    test "cancels", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/workspaces/new")
      view |> element("#workspace-cancel") |> render_click()
      assert_patch(view, ~p"/workspaces")
      refute has_element?(view, "#workspace-form")
    end

    test "is available in French", %{conn: conn} do
      {:ok, view, _html} = conn |> put_session(:locale, "fr") |> live(~p"/workspaces")
      assert has_element?(view, "h1", "Espaces de travail")
      assert has_element?(view, "#new-workspace", "Nouvel espace de travail")
    end
  end

  describe "as a user account" do
    setup context, do: log_in_as(context, :user)

    test "sees an empty list without a way to create", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/workspaces")
      assert has_element?(view, "#workspaces-empty")
      refute has_element?(view, "#new-workspace")
      refute has_element?(view, "#nav-accounts")
    end

    test "is sent away from the form with an error", %{conn: conn} do
      {:ok, view, _html} = conn |> live(~p"/workspaces/new") |> follow_redirect(conn)
      refute has_element?(view, "#workspace-form")
      assert has_element?(view, "#flash-error")
    end

    test "cannot submit the form by hand", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/workspaces")
      render_hook(view, "save", %{"workspace" => %{"name" => "Website"}})
      assert_redirect(view, ~p"/workspaces")
      refute Repo.exists?(Workspace)
    end
  end
end
