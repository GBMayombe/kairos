defmodule Kairos.Tasks do
  @moduledoc """
  Tasks of a project, who watches them, and the figures of the project dashboard.

  Changes are announced on the project's topic, see `Kairos.Projects.subscribe/1`.
  """
  import Ecto.Query

  alias Kairos.Accounts.Account
  alias Kairos.{Notifications, Projects, Repo}
  alias Kairos.Projects.{Project, ProjectMember}
  alias Kairos.Tasks.{Task, TaskWatcher}

  @doc """
  Lists the tasks of the project, oldest first, with their assignees.

  Filters: `:priority`, and `:assignee`, an account id or `:unassigned`.
  """
  def list_tasks(%Project{id: project_id}, filters \\ %{}) do
    Task
    |> where(project_id: ^project_id)
    |> filter_priority(filters[:priority])
    |> filter_assignee(filters[:assignee])
    |> order_by(:id)
    |> preload(:assignee)
    |> Repo.all()
  end

  defp filter_priority(query, nil), do: query
  defp filter_priority(query, priority), do: where(query, priority: ^priority)

  defp filter_assignee(query, nil), do: query
  defp filter_assignee(query, :unassigned), do: where(query, [t], is_nil(t.assignee_id))
  defp filter_assignee(query, id), do: where(query, assignee_id: ^id)

  @doc """
  The accounts a task of the project may be assigned to: its active members.
  """
  def list_assignees(%Project{} = project) do
    project |> Projects.list_members() |> Enum.filter(&(&1.status == :active))
  end

  @doc """
  Creates a task in the project, written by the account. The author watches it if
  they are a member. The assignee watches it too, and is notified unless they
  assigned it to themselves.
  """
  def create_task(%Account{} = account, %Project{} = project, attrs) do
    if Projects.can_view_project?(account, project) do
      Repo.transact(fn ->
        with {:ok, task} <- account |> new_task_changeset(project, attrs) |> Repo.insert(),
             :ok <- watch(task, [account.id, task.assignee_id]),
             {:ok, notified} <- notify_assignee(task, account) do
          {:ok, {task, notified}}
        end
      end)
      |> case do
        {:ok, {task, notified}} ->
          if notified, do: Notifications.broadcast_created(notified)
          Projects.broadcast_changed(project)
          {:ok, Repo.preload(task, :assignee)}

        {:error, changeset} ->
          {:error, changeset}
      end
    else
      {:error, :unauthorized}
    end
  end

  defp new_task_changeset(account, project, attrs) do
    assignees = project |> list_assignees() |> Enum.map(& &1.id)

    %Task{project_id: project.id, author_id: account.id}
    |> Task.create_changeset(attrs, assignees)
  end

  # Only project members can watch, so a sudo account that is not one does not.
  defp watch(task, account_ids) do
    member_ids =
      ProjectMember
      |> where([m], m.project_id == ^task.project_id and m.account_id in ^account_ids)
      |> select([m], m.account_id)
      |> Repo.all()

    now = DateTime.utc_now(:second)

    rows =
      for id <- member_ids,
          do: %{task_id: task.id, project_id: task.project_id, account_id: id, inserted_at: now}

    Repo.insert_all(TaskWatcher, rows, on_conflict: :nothing)
    :ok
  end

  defp notify_assignee(%Task{assignee_id: nil}, _account), do: {:ok, nil}
  defp notify_assignee(%Task{assignee_id: id}, %Account{id: id}), do: {:ok, nil}

  defp notify_assignee(task, account) do
    with {:ok, _notification} <-
           Repo.insert(Notifications.task_assigned(task, account, task.assignee_id)) do
      {:ok, Repo.get!(Account, task.assignee_id)}
    end
  end

  @doc """
  Moves a task of the project to another status.
  """
  def move_task(%Account{} = account, %Project{} = project, task_uuid, status) do
    with true <- Projects.can_view_project?(account, project),
         {:ok, uuid} <- Ecto.UUID.cast(task_uuid),
         %Task{} = task <- Repo.get_by(Task, uuid: uuid, project_id: project.id) do
      changeset = Task.status_changeset(task, status)

      with {:ok, task} <- Repo.update(changeset, stale_error_field: :lock_version) do
        Projects.broadcast_changed(project)
        {:ok, task}
      end
    else
      false -> {:error, :unauthorized}
      _missing -> {:error, :not_found}
    end
  end

  @doc """
  Returns a changeset for the form of a new task.
  """
  def change_task(attrs \\ %{}), do: Task.create_changeset(%Task{}, attrs, [])

  @doc """
  Number of tasks of the project in each status.
  """
  def count_by_status(%Project{id: project_id}) do
    counts =
      Task
      |> where(project_id: ^project_id)
      |> group_by(:status)
      |> select([t], {t.status, count(t.id)})
      |> Repo.all()
      |> Map.new()

    Map.new(Task.statuses(), &{&1, Map.get(counts, &1, 0)})
  end

  @doc """
  Unfinished tasks whose deadline is before `today`, earliest first.
  """
  def list_overdue(%Project{} = project, %Date{} = today) do
    project
    |> unfinished_query()
    |> where([t], t.deadline < ^today)
    |> by_deadline()
  end

  @doc """
  Unfinished tasks due from `today` to 7 days later, earliest first.
  """
  def list_due_soon(%Project{} = project, %Date{} = today) do
    project
    |> unfinished_query()
    |> where([t], t.deadline >= ^today and t.deadline <= ^Date.add(today, 7))
    |> by_deadline()
  end

  defp unfinished_query(%Project{id: project_id}) do
    where(Task, [t], t.project_id == ^project_id and t.status != ^:completed)
  end

  defp by_deadline(query) do
    query |> order_by([:deadline, :id]) |> preload(:assignee) |> Repo.all()
  end

  @doc """
  For each member of the project, in the order they joined, the number of tasks
  assigned to them that were completed since `since`.
  """
  def count_completed_per_member(%Project{id: project_id}, %DateTime{} = since) do
    from(m in ProjectMember,
      join: a in assoc(m, :account),
      left_join: t in Task,
      on:
        t.project_id == m.project_id and t.assignee_id == m.account_id and
          t.completed_at >= ^since,
      where: m.project_id == ^project_id,
      group_by: [m.inserted_at, a.id],
      order_by: [m.inserted_at, a.id],
      select: {a, count(t.id)}
    )
    |> Repo.all()
  end
end
