defmodule KairosWeb.WorkspaceShowLiveTest do
  use KairosWeb.ConnCase, async: true

  import Kairos.AccountsFixtures
  import Kairos.ProjectsFixtures
  import Kairos.WorkspacesFixtures
  import Phoenix.LiveViewTest

  alias Kairos.Projects.Project
  alias Kairos.Repo

  defp log_in_as(%{conn: conn}, type) do
    account = account_fixture(type: type, first_name: "Alex", last_name: "Morgan")
    %{conn: log_in(conn, account), account: account}
  end

  defp path(workspace), do: ~p"/workspaces/#{workspace.uuid}"

  describe "logged out" do
    test "visitors are sent to the login page", %{conn: conn} do
      workspace = workspace_fixture(account_fixture(type: :admin))

      for path <- [path(workspace), ~p"/workspaces/#{workspace.uuid}/projects/new"] do
        assert {:error, {:redirect, %{to: "/login"}}} = live(conn, path)
      end
    end
  end

  describe "as a project member" do
    setup context do
      context = log_in_as(context, :user)
      owner = account_fixture(type: :admin, first_name: "Priya", last_name: "Nair")
      workspace = workspace_fixture(owner, name: "Studio")

      shared = project_fixture(workspace, owner, name: "Warehouse move", status: :in_progress)
      add_member(shared, context.account)
      hidden = project_fixture(workspace, owner, name: "Fleet renewal")

      Map.merge(context, %{workspace: workspace, shared: shared, hidden: hidden})
    end

    test "opens the workspace from its card", %{conn: conn, workspace: workspace} do
      {:ok, view, _html} = live(conn, ~p"/workspaces")

      assert {:ok, view, _html} =
               view
               |> element("#workspaces-#{workspace.id}")
               |> render_click()
               |> follow_redirect(conn, path(workspace))

      assert has_element?(view, "#breadcrumb-workspace[href='/workspaces']", "Studio")
      assert has_element?(view, "#nav-projects[aria-current=page]")
    end

    test "only lists the projects it belongs to", context do
      {:ok, view, _html} = live(context.conn, path(context.workspace))

      assert has_element?(view, "#projects-#{context.shared.id}", "Warehouse move")
      assert has_element?(view, "#projects-#{context.shared.id}", "Managed by Priya Nair")
      assert has_element?(view, "#projects-#{context.shared.id}", "In progress")
      assert has_element?(view, "#projects-#{context.shared.id}", "29 Jan 2027")
      assert has_element?(view, "#projects-#{context.shared.id}", "0 of 0 tasks completed")
      refute has_element?(view, "#projects-#{context.hidden.id}")
    end

    test "cannot create projects", %{conn: conn, workspace: workspace} do
      {:ok, view, _html} = live(conn, path(workspace))
      refute has_element?(view, "#new-project")

      {:ok, view, _html} =
        conn |> live(~p"/workspaces/#{workspace.uuid}/projects/new") |> follow_redirect(conn)

      refute has_element?(view, "#project-form")
      assert has_element?(view, "#flash-error")
    end

    test "cannot submit the form by hand", %{conn: conn, workspace: workspace} do
      {:ok, view, _html} = live(conn, path(workspace))
      render_hook(view, "save", %{"project" => %{"name" => "Website"}})
      assert_redirect(view, path(workspace))
      refute Repo.get_by(Project, name: "Website")
    end

    test "gets Not found for a workspace it cannot see", %{conn: conn} do
      hidden = workspace_fixture(account_fixture(type: :admin))

      for uuid <- [hidden.uuid, Ecto.UUID.generate(), "not-a-uuid"] do
        assert_raise Ecto.NoResultsError, fn -> live(conn, ~p"/workspaces/#{uuid}") end
      end
    end
  end

  describe "as the workspace owner" do
    setup context do
      context = log_in_as(context, :admin)
      %{workspace: workspace_fixture(context.account)} |> Map.merge(context)
    end

    test "filters the projects by status", %{conn: conn, workspace: workspace, account: account} do
      planning = project_fixture(workspace, account, status: :planning)
      completed = project_fixture(workspace, account, status: :completed)

      {:ok, view, _html} = live(conn, path(workspace))
      assert has_element?(view, "#status-filter-all[aria-current=page]")
      assert has_element?(view, "#projects-#{planning.id}", "Managed by you")

      view |> element("#status-filter-completed") |> render_click()
      assert_patch(view, ~p"/workspaces/#{workspace.uuid}?status=completed")
      assert has_element?(view, "#status-filter-completed[aria-current=page]")
      assert has_element?(view, "#projects-#{completed.id}")
      refute has_element?(view, "#projects-#{planning.id}")

      view |> element("#status-filter-on_hold") |> render_click()
      assert has_element?(view, "#projects-empty")
    end

    test "creates a project from the form above the list", context do
      %{conn: conn, workspace: workspace, account: account} = context
      {:ok, view, _html} = live(conn, path(workspace))

      view |> element("#new-project") |> render_click()
      assert_patch(view, ~p"/workspaces/#{workspace.uuid}/projects/new")
      assert has_element?(view, "#project_starting_date", KairosWeb.Dates.long(Date.utc_today()))

      # Selects and date pickers send their value in hidden inputs.
      view
      |> form("#project-form", project: %{name: "Warehouse move"})
      |> render_submit(%{
        project: %{
          status: "in_progress",
          type: "non_continuous",
          starting_date: "2027-01-04",
          deadline: "2027-01-29"
        }
      })

      assert_patch(view, path(workspace))
      project = Repo.get_by!(Project, name: "Warehouse move")
      assert project.owner_id == account.id
      assert project.deadline == ~D[2027-01-29]
      assert has_element?(view, "#projects-#{project.id}", "Managed by you")
      assert has_element?(view, "#flash-info")
      refute has_element?(view, "#project-form")
    end

    test "hides the deadline of a continuous project", %{conn: conn, workspace: workspace} do
      {:ok, view, _html} = live(conn, ~p"/workspaces/#{workspace.uuid}/projects/new")
      assert has_element?(view, "#project_deadline")

      view |> form("#project-form") |> render_change(%{project: %{type: "continuous"}})
      refute has_element?(view, "#project_deadline")

      view
      |> form("#project-form", project: %{name: "Daily maintenance"})
      |> render_submit(%{project: %{type: "continuous"}})

      project = Repo.get_by!(Project, name: "Daily maintenance")
      assert has_element?(view, "#projects-#{project.id}", "Continuous")
    end

    test "shows errors next to the fields", %{conn: conn, workspace: workspace} do
      {:ok, view, _html} = live(conn, ~p"/workspaces/#{workspace.uuid}/projects/new")

      view
      |> form("#project-form", project: %{name: " "})
      |> render_submit(%{project: %{starting_date: "2027-01-04", deadline: "2027-01-03"}})

      assert has_element?(view, "#project-form", "can't be blank")
      assert has_element?(view, "#project-form", "must be on or after the starting date")
      assert has_element?(view, "#project_deadline[aria-invalid=true]")
      refute Repo.exists?(Project)
    end

    test "cancels", %{conn: conn, workspace: workspace} do
      {:ok, view, _html} = live(conn, ~p"/workspaces/#{workspace.uuid}/projects/new")
      view |> element("#project-cancel") |> render_click()
      assert_patch(view, path(workspace))
      refute has_element?(view, "#project-form")
    end

    test "is available in French", %{conn: conn, workspace: workspace, account: account} do
      project_fixture(workspace, account, status: :on_hold)
      {:ok, view, _html} = conn |> put_session(:locale, "fr") |> live(path(workspace))

      assert has_element?(view, "h1", "Projets")
      assert has_element?(view, "#new-project", "Nouveau projet")
      assert has_element?(view, "#projects", "29 janv. 2027")
      assert has_element?(view, "#projects", "En pause")
    end
  end

  describe "as a sudo account" do
    setup context, do: log_in_as(context, :sudo)

    test "creates projects in someone else's workspace, and its owner is told", context do
      owner = account_fixture(type: :admin)
      workspace = workspace_fixture(owner, name: "Studio")
      owner_conn = log_in(build_conn(), owner)
      {:ok, owner_view, _html} = live(owner_conn, ~p"/workspaces")
      refute has_element?(owner_view, "#notifications-unread")

      {:ok, view, _html} = live(context.conn, ~p"/workspaces/#{workspace.uuid}/projects/new")

      view
      |> form("#project-form", project: %{name: "Supplier review"})
      |> render_submit(%{project: %{type: "continuous"}})

      assert has_element?(owner_view, "#notifications-unread")

      owner_view |> element("#notifications-button") |> render_click()

      assert has_element?(
               owner_view,
               "#notifications-list a[href='/workspaces/#{workspace.uuid}']",
               "Alex Morgan created the project Supplier review in Studio."
             )

      refute has_element?(owner_view, "#notifications-unread")
    end
  end
end
