defmodule KairosWeb.ProjectLiveTest do
  use KairosWeb.ConnCase, async: true

  import Kairos.AccountsFixtures
  import Kairos.ProjectsFixtures
  import Kairos.TasksFixtures
  import Kairos.WorkspacesFixtures
  import Phoenix.LiveViewTest

  alias Kairos.{Projects, Repo, Tasks}
  alias Kairos.Tasks.Task

  defp path(project), do: ~p"/projects/#{project.uuid}"

  # A project in Studio, managed by Alex Morgan and joined by Mei Tanaka.
  defp setup_project(_context) do
    manager = account_fixture(type: :admin, first_name: "Alex", last_name: "Morgan")
    member = account_fixture(type: :user, first_name: "Mei", last_name: "Tanaka")
    workspace = workspace_fixture(manager, name: "Studio")
    project = project_fixture(workspace, manager, name: "Warehouse move", status: :in_progress)
    add_member(project, member)

    %{manager: manager, member: member, workspace: workspace, project: project}
  end

  defp log_in_as(%{conn: conn}, account), do: %{conn: log_in(conn, account), account: account}

  describe "access" do
    setup :setup_project

    test "logged-out visitors are sent to the login page", %{conn: conn, project: project} do
      assert {:error, {:redirect, %{to: "/login"}}} = live(conn, path(project))
    end

    test "opens from the workspace's list of projects", %{conn: conn} = context do
      conn = log_in(conn, context.member)
      {:ok, view, _html} = live(conn, ~p"/workspaces/#{context.workspace.uuid}")

      assert {:ok, view, _html} =
               view
               |> element("#projects-#{context.project.id}")
               |> render_click()
               |> follow_redirect(conn, path(context.project))

      assert has_element?(view, "h1", "Warehouse move")

      assert has_element?(
               view,
               "#breadcrumb-projects[href='/workspaces/#{context.workspace.uuid}']"
             )

      assert has_element?(view, "#nav-projects[aria-current=page]")
      assert has_element?(view, "#tab-dashboard[aria-current=page]")
      assert has_element?(view, "#member-#{context.member.uuid} [title='Mei Tanaka']")
    end

    test "outsiders get Not found", %{conn: conn, project: project} do
      conn = log_in(conn, account_fixture(type: :admin))
      assert_raise Ecto.NoResultsError, fn -> live(conn, path(project)) end
    end
  end

  describe "as a member who does not manage the project" do
    setup [:setup_project, :log_in_member]

    defp log_in_member(context), do: log_in_as(context, context.member)

    test "cannot invite or edit", %{conn: conn, project: project} do
      {:ok, view, _html} = live(conn, path(project))
      refute has_element?(view, "#invite-member")
      refute has_element?(view, "#edit-project")

      for path <- [~p"/projects/#{project.uuid}/invite", ~p"/projects/#{project.uuid}/edit"] do
        {:ok, view, _html} = conn |> live(path) |> follow_redirect(conn)

        assert has_element?(view, "#flash-error")
        refute has_element?(view, "#invite-form")
      end
    end

    test "cannot submit the forms by hand", %{conn: conn, project: project} do
      {:ok, view, _html} = live(conn, path(project))

      render_hook(view, "save", %{"project" => %{"name" => "Renamed"}})
      assert_redirect(view, path(project))
      assert Repo.reload!(project).name == "Warehouse move"

      {:ok, view, _html} = live(conn, path(project))
      render_hook(view, "invite", %{"invitation" => %{"username" => account_fixture().username}})
      assert_redirect(view, path(project))
    end

    test "sees the dashboard", %{conn: conn, project: project, manager: manager} = context do
      task_fixture(project, manager,
        name: "Order shelving",
        deadline: Date.add(Date.utc_today(), -1),
        priority: :high,
        assignee_id: context.member.id
      )

      task_fixture(project, manager,
        name: "Draw the floor plan",
        deadline: Date.add(Date.utc_today(), 3)
      )

      task_fixture(project, manager, status: :completed, assignee_id: context.member.id)

      {:ok, view, _html} = live(conn, path(project))

      assert has_element?(view, "#tasks-completed", "1 of 3 tasks completed")
      assert has_element?(view, "#project-deadline", "Deadline 29 Jan 2027")
      assert has_element?(view, "#count-to_do", "2")
      assert has_element?(view, "#overdue", "Order shelving")
      assert has_element?(view, "#overdue", "High priority, Mei Tanaka")
      assert has_element?(view, "#due-soon", "Draw the floor plan")
      assert has_element?(view, "#completed-by-#{context.member.id}", "1")

      view |> form("#period-form") |> render_change(%{period: "7"})
      assert has_element?(view, "#period[aria-controls=period-listbox]")
    end

    test "moves tasks between columns", %{conn: conn, project: project, manager: manager} do
      task = task_fixture(project, manager, name: "Order shelving")
      {:ok, view, _html} = live(conn, ~p"/projects/#{project.uuid}/tasks")

      assert has_element?(view, "#tasks-to_do #tasks-#{task.id}", "Order shelving")

      # The menu of the card's handle, as with the keyboard.
      view |> element("#tasks-#{task.id}-move-in_progress") |> render_click()
      assert has_element?(view, "#tasks-in_progress #tasks-#{task.id}")
      refute has_element?(view, "#tasks-to_do #tasks-#{task.id}")

      # A drop sent by the TaskBoard hook.
      render_hook(view, "move-task", %{"id" => task.uuid, "status" => "completed"})
      assert has_element?(view, "#tasks-completed #tasks-#{task.id}")
      assert Repo.reload!(task).completed_at
    end

    test "filters the board", %{conn: conn, project: project, manager: manager} = context do
      mine = task_fixture(project, manager, priority: :high, assignee_id: context.member.id)
      other = task_fixture(project, manager, priority: :low)
      {:ok, view, _html} = live(conn, ~p"/projects/#{project.uuid}/tasks")

      view |> form("#task-filters") |> render_change(%{priority: "high", assignee: ""})
      assert_patch(view, ~p"/projects/#{project.uuid}/tasks?priority=high")
      assert has_element?(view, "#tasks-#{mine.id}")
      refute has_element?(view, "#tasks-#{other.id}")

      view |> form("#task-filters") |> render_change(%{priority: "", assignee: "unassigned"})
      assert_patch(view, ~p"/projects/#{project.uuid}/tasks?assignee=unassigned")
      assert has_element?(view, "#tasks-#{other.id}")
      refute has_element?(view, "#tasks-#{mine.id}")
    end

    test "creates a task", %{conn: conn, project: project, manager: manager} do
      {:ok, view, _html} = live(conn, ~p"/projects/#{project.uuid}/tasks")

      view |> element("#new-task") |> render_click()
      assert_patch(view, ~p"/projects/#{project.uuid}/tasks/new")

      # Selects and date pickers send their value in hidden inputs.
      view
      |> form("#task-form", task: %{name: "Order shelving", description: "Two aisles"})
      |> render_submit(%{
        task: %{
          priority: "high",
          status: "in_progress",
          assignee_id: manager.id,
          deadline: "2027-01-20"
        }
      })

      assert_patch(view, ~p"/projects/#{project.uuid}/tasks")
      task = Repo.get_by!(Task, name: "Order shelving")
      assert %{priority: :high, status: :in_progress, deadline: ~D[2027-01-20]} = task
      assert task.assignee_id == manager.id
      assert has_element?(view, "#tasks-in_progress #tasks-#{task.id}", "Order shelving")
      assert has_element?(view, "#tasks-#{task.id} [title='Alex Morgan']")
    end

    test "shows errors in the task form", %{conn: conn, project: project} do
      {:ok, view, _html} = live(conn, ~p"/projects/#{project.uuid}/tasks/new")
      view |> form("#task-form", task: %{name: " "}) |> render_submit()
      assert has_element?(view, "#task-form", "can't be blank")
      refute Repo.exists?(Task)
    end

    test "sees tasks created and moved on other pages", %{
      conn: conn,
      project: project,
      manager: manager
    } do
      {:ok, view, _html} = live(conn, ~p"/projects/#{project.uuid}/tasks")

      {:ok, task} = Tasks.create_task(manager, project, %{"name" => "Count stock"})
      assert render(view) =~ "Count stock"

      {:ok, _task} = Tasks.move_task(manager, project, task.uuid, :on_hold)
      assert has_element?(view, "#tasks-on_hold #tasks-#{task.id}")
    end
  end

  describe "as the project manager" do
    setup [:setup_project, :log_in_manager]

    defp log_in_manager(context), do: log_in_as(context, context.manager)

    test "invites a member, who is notified", %{conn: conn, project: project} do
      invitee = account_fixture(username: "jonas", first_name: "Jonas", last_name: "Weber")
      {:ok, invitee_view, _html} = live(log_in(build_conn(), invitee), ~p"/workspaces")

      {:ok, view, _html} = live(conn, path(project))
      view |> element("#invite-member") |> render_click()
      assert_patch(view, ~p"/projects/#{project.uuid}/invite")

      view |> form("#invite-form", invitation: %{username: "nobody"}) |> render_submit()
      assert has_element?(view, "#invite-form", "does not match an active account")

      view |> form("#invite-form", invitation: %{username: "jonas"}) |> render_submit()
      assert_patch(view, path(project))
      assert has_element?(view, "#member-#{invitee.uuid}")
      assert has_element?(view, "#flash-info", "Jonas Weber was added to the project.")

      assert has_element?(invitee_view, "#notifications-unread")
      invitee_view |> element("#notifications-button") |> render_click()

      assert has_element?(
               invitee_view,
               "#notifications-list a[href='/projects/#{project.uuid}']",
               "Alex Morgan added you to the project Warehouse move."
             )
    end

    test "edits the project", %{conn: conn, project: project} do
      {:ok, view, _html} = live(conn, path(project))
      view |> element("#edit-project") |> render_click()
      assert_patch(view, ~p"/projects/#{project.uuid}/edit")
      assert has_element?(view, "#project_name[value='Warehouse move']")

      view
      |> form("#project-form", project: %{name: "Warehouse relocation"})
      |> render_submit(%{project: %{status: "on_hold"}})

      assert_patch(view, path(project))
      assert has_element?(view, "h1", "Warehouse relocation")
      assert has_element?(view, "#project-status", "On hold")
      assert %{name: "Warehouse relocation", status: :on_hold} = Repo.reload!(project)
    end

    test "is available in French", %{conn: conn, project: project} do
      {:ok, view, _html} =
        conn |> put_session(:locale, "fr") |> live(~p"/projects/#{project.uuid}/tasks")

      assert has_element?(view, "#tab-tasks", "Tâches")
      assert has_element?(view, "#column-to_do", "À faire")
      assert has_element?(view, "#edit-project", "Modifier le projet")
    end
  end

  test "the assignee of a new task is notified", %{conn: conn} do
    %{manager: manager, member: member, project: project} = setup_project(%{})
    {:ok, view, _html} = live(log_in(conn, member), ~p"/workspaces")

    {:ok, _task} =
      Tasks.create_task(manager, project, %{"name" => "Count stock", "assignee_id" => member.id})

    view |> element("#notifications-button") |> render_click()

    assert has_element?(
             view,
             "#notifications-list a[href='/projects/#{project.uuid}/tasks']",
             "Alex Morgan assigned you the task Count stock in Warehouse move."
           )

    assert Projects.can_view_project?(member, project)
  end
end
