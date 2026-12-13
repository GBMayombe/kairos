defmodule Kairos.TasksTest do
  use Kairos.DataCase, async: true

  import Kairos.AccountsFixtures
  import Kairos.ProjectsFixtures
  import Kairos.TasksFixtures
  import Kairos.WorkspacesFixtures

  alias Kairos.Notifications.Notification
  alias Kairos.{Projects, Tasks}
  alias Kairos.Tasks.{Task, TaskWatcher}

  setup do
    manager = account_fixture(type: :admin)
    project = project_fixture(workspace_fixture(manager), manager)
    member = account_fixture(type: :user)
    add_member(project, member)

    %{manager: manager, member: member, project: project}
  end

  defp watcher_ids(task) do
    TaskWatcher
    |> where(task_id: ^task.id)
    |> select([w], w.account_id)
    |> Repo.all()
    |> Enum.sort()
  end

  describe "create_task/3" do
    test "lets members create tasks, watched by the author and the assignee", context do
      %{manager: manager, member: member, project: project} = context
      Projects.subscribe(project)
      Kairos.Notifications.subscribe(member)

      attrs = %{"name" => " Order shelving ", "priority" => "high", "assignee_id" => member.id}
      assert {:ok, task} = Tasks.create_task(manager, project, attrs)

      assert %{name: "Order shelving", priority: :high, status: :to_do, comments: []} = task
      assert task.author_id == manager.id
      assert task.assignee.id == member.id
      refute task.completed_at
      assert watcher_ids(task) == Enum.sort([manager.id, member.id])

      assert [%{type: :task_assigned, account_id: account_id}] = Repo.all(Notification)
      assert account_id == member.id
      assert_receive {Kairos.Notifications, :created}
      assert_receive {Projects, :changed}
    end

    test "does not notify someone who assigns a task to themselves", context do
      attrs = %{"name" => "Count stock", "assignee_id" => context.member.id}

      assert {:ok, task} = Tasks.create_task(context.member, context.project, attrs)
      assert watcher_ids(task) == [context.member.id]
      refute Repo.exists?(Notification)
    end

    test "lets sudo accounts create tasks without watching them", context do
      sudo = account_fixture(type: :sudo)

      assert {:ok, task} = Tasks.create_task(sudo, context.project, %{"name" => "Count stock"})
      assert watcher_ids(task) == []
    end

    test "sets completed_at for a completed task", context do
      attrs = %{"name" => "Count stock", "status" => "completed"}
      assert {:ok, task} = Tasks.create_task(context.member, context.project, attrs)
      assert task.completed_at
    end

    test "refuses accounts outside the project", context do
      outsider = account_fixture(type: :admin)

      assert {:error, :unauthorized} =
               Tasks.create_task(outsider, context.project, %{"name" => "Count stock"})

      refute Repo.exists?(Task)
    end

    test "only assigns active members of the project", context do
      suspended = account_fixture(status: :suspended)
      add_member(context.project, suspended)

      for assignee <- [account_fixture(), suspended] do
        attrs = %{"name" => "Count stock", "assignee_id" => assignee.id}
        assert {:error, changeset} = Tasks.create_task(context.manager, context.project, attrs)
        assert %{assignee_id: ["must be an active member of the project"]} = errors_on(changeset)
      end

      assert {:error, changeset} = Tasks.create_task(context.manager, context.project, %{})
      assert %{name: ["can't be blank"]} = errors_on(changeset)
      refute Repo.exists?(Task)
    end
  end

  describe "move_task/4" do
    test "changes the status, and completed_at with it", context do
      task = task_fixture(context.project, context.manager)
      Projects.subscribe(context.project)

      assert {:ok, task} =
               Tasks.move_task(context.member, context.project, task.uuid, "completed")

      assert task.status == :completed
      assert task.completed_at
      assert_receive {Projects, :changed}

      assert {:ok, task} = Tasks.move_task(context.member, context.project, task.uuid, :on_hold)
      assert task.status == :on_hold
      refute task.completed_at
    end

    test "refuses outsiders, unknown statuses, and tasks of other projects", context do
      task = task_fixture(context.project, context.manager)
      other = project_fixture(workspace_fixture(context.manager), context.manager)
      outsider = account_fixture(type: :admin)

      assert {:error, :unauthorized} =
               Tasks.move_task(outsider, context.project, task.uuid, :completed)

      assert {:error, :not_found} = Tasks.move_task(context.manager, other, task.uuid, :completed)
      assert {:error, :not_found} = Tasks.move_task(context.manager, other, "nope", :completed)

      assert {:error, %Ecto.Changeset{}} =
               Tasks.move_task(context.manager, context.project, task.uuid, "lost")

      assert Repo.reload!(task).status == :to_do
    end
  end

  describe "list_tasks/2" do
    test "filters by priority and assignee", context do
      %{manager: manager, member: member, project: project} = context
      high = task_fixture(project, manager, priority: :high, assignee_id: member.id)
      low = task_fixture(project, manager, priority: :low)
      task_fixture(project_fixture(workspace_fixture(manager), manager), manager)

      ids = &(project |> Tasks.list_tasks(&1) |> Enum.map(fn task -> task.id end))

      assert ids.(%{}) == [high.id, low.id]
      assert ids.(%{priority: :low}) == [low.id]
      assert ids.(%{assignee: member.id}) == [high.id]
      assert ids.(%{assignee: :unassigned}) == [low.id]
    end
  end

  describe "dashboard figures" do
    test "count, list overdue and soon due tasks, and completed tasks per member", context do
      %{manager: manager, member: member, project: project} = context
      today = ~D[2027-01-10]

      overdue = task_fixture(project, manager, deadline: ~D[2027-01-09])
      due_today = task_fixture(project, manager, deadline: today, status: :in_progress)
      due_in_7 = task_fixture(project, manager, deadline: ~D[2027-01-17], status: :on_hold)
      task_fixture(project, manager, deadline: ~D[2027-01-18])

      task_fixture(project, manager,
        deadline: ~D[2027-01-01],
        status: :completed,
        assignee_id: member.id
      )

      task_fixture(project, manager,
        status: :completed,
        assignee_id: member.id,
        completed_at: DateTime.add(DateTime.utc_now(:second), -40, :day)
      )

      assert Tasks.count_by_status(project) == %{
               to_do: 2,
               in_progress: 1,
               on_hold: 1,
               completed: 2
             }

      assert Enum.map(Tasks.list_overdue(project, today), & &1.id) == [overdue.id]
      assert Enum.map(Tasks.list_due_soon(project, today), & &1.id) == [due_today.id, due_in_7.id]

      since = DateTime.add(DateTime.utc_now(:second), -30, :day)

      assert [{%{id: manager_id}, 0}, {%{id: member_id}, 1}] =
               Tasks.count_completed_per_member(project, since)

      assert {manager_id, member_id} == {manager.id, member.id}
    end
  end

  describe "database constraints" do
    test "completed_at is set if, and only if, the task is completed", context do
      task = task_fixture(context.project, context.manager)

      assert_raise Postgrex.Error, ~r/completed_at_matches_status/, fn ->
        Repo.query!("UPDATE tasks SET status = 'completed' WHERE id = $1", [task.id])
      end
    end

    test "the assignee belongs to the project, and leaving it unassigns the task", context do
      task = task_fixture(context.project, context.manager, assignee_id: context.member.id)

      assert_raise Postgrex.Error, ~r/tasks_assignee_id_fkey/, fn ->
        Repo.query!("UPDATE tasks SET assignee_id = $1 WHERE id = $2", [
          account_fixture().id,
          task.id
        ])
      end

      Repo.delete_all(
        where(Kairos.Projects.ProjectMember,
          project_id: ^context.project.id,
          account_id: ^context.member.id
        )
      )

      refute Repo.reload!(task).assignee_id
    end

    test "deleting the project deletes its tasks and their watchers", context do
      {:ok, _task} =
        Tasks.create_task(context.manager, context.project, %{"name" => "Count stock"})

      Repo.delete!(context.project)
      refute Repo.exists?(Task)
      refute Repo.exists?(TaskWatcher)
    end
  end
end
