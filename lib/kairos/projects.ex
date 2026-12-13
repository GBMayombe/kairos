defmodule Kairos.Projects do
  @moduledoc """
  Projects and their members, and who may see and create them.
  """
  import Ecto.Query

  alias Ecto.Multi
  alias Kairos.Accounts.Account
  alias Kairos.Notifications
  alias Kairos.Projects.{Project, ProjectMember}
  alias Kairos.Repo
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
    |> order_by(:id)
    |> preload(:owner)
    |> Repo.all()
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

      Multi.new()
      |> Multi.insert(:project, project_changeset(account, workspace, attrs))
      |> Multi.insert(:member, fn %{project: project} ->
        %ProjectMember{project_id: project.id, account_id: account.id}
      end)
      |> notify_owner(account, workspace.owner)
      |> Repo.transaction()
      |> case do
        {:ok, %{project: project} = changes} ->
          if changes[:notification], do: Notifications.broadcast_created(workspace.owner)
          {:ok, %{project | owner: account, workspace: workspace}}

        {:error, :project, changeset, _changes} ->
          {:error, changeset}
      end
    else
      {:error, :unauthorized}
    end
  end

  defp project_changeset(account, workspace, attrs) do
    Project.changeset(%Project{workspace_id: workspace.id, owner_id: account.id}, attrs)
  end

  # Nobody is notified about a change they made themselves.
  defp notify_owner(multi, %Account{id: id}, %Account{id: id}), do: multi

  defp notify_owner(multi, account, owner) do
    Multi.insert(multi, :notification, fn %{project: project} ->
      Notifications.project_created(project, account, owner)
    end)
  end

  @doc """
  Returns a changeset for the form of a new project, which starts today.
  """
  def change_project(attrs \\ %{}) do
    Project.changeset(%Project{starting_date: Date.utc_today()}, attrs)
  end
end
