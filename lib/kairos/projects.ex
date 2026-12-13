defmodule Kairos.Projects do
  @moduledoc """
  Projects and their members, and who may see, create, update and join them.
  """
  import Ecto.Query

  alias Kairos.Accounts.Account
  alias Kairos.Notifications
  alias Kairos.Projects.{Project, ProjectMember}
  alias Kairos.Repo
  alias Kairos.Tasks.Task
  alias Kairos.Workspaces.Workspace

  @doc """
  Lists the projects of a workspace that the account can see, oldest first, with
  their project managers. Only lists those with the given status, if there is one.
  """
  def list_projects(%Account{} = account, %Workspace{id: workspace_id}, status \\ nil) do
    account
    |> visible_query()
    |> where(workspace_id: ^workspace_id)
    |> with_status(status)
    |> join(:left, [p], c in subquery(task_counts()), on: c.project_id == p.id)
    |> select_merge([..., c], %{
      task_count: coalesce(c.total, 0),
      completed_task_count: coalesce(c.completed, 0)
    })
    |> order_by(:id)
    |> preload(:owner)
    |> Repo.all()
  end

  defp task_counts do
    from t in Task,
      group_by: t.project_id,
      select: %{
        project_id: t.project_id,
        total: count(t.id),
        completed: filter(count(t.id), t.status == ^:completed)
      }
  end

  defp with_status(query, nil), do: query
  defp with_status(query, status), do: where(query, status: ^status)

  @doc """
  Query of the projects the account can see: every project for sudo accounts, and
  the projects they are members of for the others.
  """
  def visible_query(%Account{type: :sudo}), do: Project

  def visible_query(%Account{id: id}) do
    from p in Project,
      join: m in ProjectMember,
      on: m.project_id == p.id and m.account_id == ^id
  end

  @doc """
  Gets a project the account can see by its uuid, with its workspace, project
  manager and members.

  Raises `Ecto.NoResultsError` if it does not exist or the account cannot see it,
  so both cases show the same "Not found" page.
  """
  def get_project!(%Account{} = account, uuid) do
    with {:ok, uuid} <- Ecto.UUID.cast(uuid),
         %Project{} = project <- account |> visible_query() |> Repo.get_by(uuid: uuid) do
      Repo.preload(project, [:workspace, :owner, members: members_query()])
    else
      _ -> raise Ecto.NoResultsError, queryable: Project
    end
  end

  # Members in the order they joined, with their accounts.
  defp members_query do
    from m in ProjectMember, order_by: [m.inserted_at, m.account_id], preload: :account
  end

  @doc """
  The accounts that belong to the project, in the order they joined.
  """
  def list_members(%Project{id: id}) do
    members_query() |> where(project_id: ^id) |> Repo.all() |> Enum.map(& &1.account)
  end

  @doc """
  Whether the account may see the project and work with its tasks: sudo accounts
  and the project's members may.
  """
  def can_view_project?(%Account{type: :sudo}, %Project{}), do: true

  def can_view_project?(%Account{id: id}, %Project{id: project_id}) do
    Repo.exists?(where(ProjectMember, project_id: ^project_id, account_id: ^id))
  end

  @doc """
  Whether the account may update the project and invite people to it: sudo
  accounts and the project manager may.
  """
  def can_manage_project?(%Account{type: :sudo}, %Project{}), do: true
  def can_manage_project?(%Account{id: id}, %Project{owner_id: id}), do: true
  def can_manage_project?(%Account{}, %Project{}), do: false

  @doc """
  Subscribes the current process to changes in the project, its members and its
  tasks. Messages are `{Kairos.Projects, :changed}`.
  """
  def subscribe(%Project{uuid: uuid}), do: Phoenix.PubSub.subscribe(Kairos.PubSub, topic(uuid))

  @doc """
  Tells the project's open pages that it changed. Call it once the transaction has
  committed.
  """
  def broadcast_changed(%Project{uuid: uuid}) do
    Phoenix.PubSub.broadcast(Kairos.PubSub, topic(uuid), {__MODULE__, :changed})
  end

  defp topic(uuid), do: "project:#{uuid}"

  @doc """
  Whether the account may create projects in the workspace: sudo accounts and the
  workspace owner may.
  """
  def can_create_project?(%Account{type: :sudo}, %Workspace{}), do: true
  def can_create_project?(%Account{id: id}, %Workspace{owner_id: id}), do: true
  def can_create_project?(%Account{}, %Workspace{}), do: false

  @doc """
  Creates a project in the workspace. The account becomes its project manager and
  a member. The workspace owner is notified if someone else created it.
  """
  def create_project(%Account{} = account, %Workspace{} = workspace, attrs) do
    if can_create_project?(account, workspace) do
      workspace = Repo.preload(workspace, :owner)

      Repo.transact(fn ->
        with {:ok, project} <- Repo.insert(project_changeset(account, workspace, attrs)),
             {:ok, _member} <- add_member(project, account),
             {:ok, notified?} <- notify_owner(project, account, workspace.owner) do
          {:ok, {project, notified?}}
        end
      end)
      |> case do
        {:ok, {project, notified?}} ->
          if notified?, do: Notifications.broadcast_created(workspace.owner)
          {:ok, %{project | owner: account, workspace: workspace}}

        {:error, changeset} ->
          {:error, changeset}
      end
    else
      {:error, :unauthorized}
    end
  end

  defp project_changeset(account, workspace, attrs) do
    Project.changeset(%Project{workspace_id: workspace.id, owner_id: account.id}, attrs)
  end

  defp add_member(project, account) do
    Repo.insert(%ProjectMember{project_id: project.id, account_id: account.id})
  end

  # Nobody is notified about a change they made themselves.
  defp notify_owner(_project, %Account{id: id}, %Account{id: id}), do: {:ok, false}

  defp notify_owner(project, account, owner) do
    with {:ok, _notification} <-
           Repo.insert(Notifications.project_created(project, account, owner)),
         do: {:ok, true}
  end

  @doc """
  Updates the project's name, status, type and dates.
  """
  def update_project(%Account{} = account, %Project{} = project, attrs) do
    if can_manage_project?(account, project) do
      with {:ok, updated} <- project |> Project.changeset(attrs) |> Repo.update() do
        broadcast_changed(updated)
        {:ok, updated}
      end
    else
      {:error, :unauthorized}
    end
  end

  @doc """
  Returns a changeset for the form of a new project, which starts today.
  """
  def change_new_project(attrs \\ %{}) do
    Project.changeset(%Project{starting_date: Date.utc_today()}, attrs)
  end

  @doc """
  Returns a changeset for the form that updates a project.
  """
  def change_project(%Project{} = project, attrs \\ %{}) do
    Project.changeset(project, attrs)
  end

  @invite_types %{username: :string}

  @doc """
  Returns a changeset for the invitation form, which has a username.
  """
  def change_invitation(attrs \\ %{}) do
    {%{}, @invite_types}
    |> Ecto.Changeset.cast(attrs, [:username])
    |> Ecto.Changeset.update_change(:username, &String.trim/1)
    |> Ecto.Changeset.validate_required([:username])
  end

  @doc """
  Adds the active account with the given username to the project at once, and
  notifies them unless they added themselves.

  Returns `{:ok, account}`, or `{:error, changeset}` with an error on `username`.
  """
  def invite_member(%Account{} = account, %Project{} = project, attrs) do
    if can_manage_project?(account, project) do
      changeset = change_invitation(attrs)

      with {:ok, %{username: username}} <- Ecto.Changeset.apply_action(changeset, :insert),
           {:ok, invitee} <- find_invitee(project, username, changeset),
           {:ok, notified?} <- add_invitee(project, account, invitee) do
        if notified?, do: Notifications.broadcast_created(invitee)
        broadcast_changed(project)
        {:ok, invitee}
      end
    else
      {:error, :unauthorized}
    end
  end

  defp find_invitee(project, username, changeset) do
    case Repo.get_by(Account, username: username) do
      %Account{status: :active} = invitee ->
        if Repo.exists?(where(ProjectMember, project_id: ^project.id, account_id: ^invitee.id)),
          do: invitation_error(changeset, "already belongs to the project"),
          else: {:ok, invitee}

      _missing_or_inactive ->
        invitation_error(changeset, "does not match an active account")
    end
  end

  defp invitation_error(changeset, message) do
    changeset
    |> Ecto.Changeset.add_error(:username, message)
    |> Ecto.Changeset.apply_action(:insert)
  end

  defp add_invitee(project, account, invitee) do
    Repo.transact(fn ->
      with {:ok, _member} <- add_member(project, invitee) do
        notify_invitee(project, account, invitee)
      end
    end)
  end

  defp notify_invitee(_project, %Account{id: id}, %Account{id: id}), do: {:ok, false}

  defp notify_invitee(project, account, invitee) do
    with {:ok, _notification} <-
           Repo.insert(Notifications.project_invited(project, account, invitee)),
         do: {:ok, true}
  end
end
