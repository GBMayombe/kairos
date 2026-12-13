defmodule Kairos.Workspaces do
  @moduledoc """
  Workspaces, and who may see and create them.
  """
  import Ecto.Query

  alias Kairos.Accounts.Account
  alias Kairos.Projects
  alias Kairos.Repo
  alias Kairos.Workspaces.Workspace

  @doc """
  Lists the workspaces the account can see, oldest first, with their owners.
  """
  def list_workspaces(%Account{} = account) do
    counts =
      account
      |> Projects.visible_query()
      |> group_by([p], p.workspace_id)
      |> select([p], %{workspace_id: p.workspace_id, count: count(p.id)})

    account
    |> visible_query()
    |> join(:left, [w], c in subquery(counts), on: c.workspace_id == w.id)
    |> select_merge([_w, c], %{project_count: coalesce(c.count, 0)})
    |> order_by(:id)
    |> preload(:owner)
    |> Repo.all()
  end

  @doc """
  Gets a workspace the account can see by its uuid, with its owner.

  Raises `Ecto.NoResultsError` if it does not exist or the account cannot see it,
  so both cases show the same "Not found" page.
  """
  def get_workspace!(%Account{} = account, uuid) do
    with {:ok, uuid} <- Ecto.UUID.cast(uuid),
         %Workspace{} = workspace <-
           account |> visible_query() |> preload(:owner) |> Repo.get_by(uuid: uuid) do
      workspace
    else
      _ -> raise Ecto.NoResultsError, queryable: Workspace
    end
  end

  defp visible_query(%Account{type: :sudo}), do: Workspace

  # Owners see their workspaces, and project members the workspace of their projects.
  defp visible_query(%Account{id: id} = account) do
    member_of = account |> Projects.visible_query() |> select([p], p.workspace_id)

    where(Workspace, [w], w.owner_id == ^id or w.id in subquery(member_of))
  end

  @doc """
  Whether the account may create workspaces.
  """
  def can_create_workspace?(%Account{type: type}), do: type in [:sudo, :admin]

  @doc """
  Creates a workspace owned by the account.
  """
  def create_workspace(%Account{} = account, attrs) do
    if can_create_workspace?(account) do
      %Workspace{owner_id: account.id, owner: account}
      |> Workspace.changeset(attrs)
      |> Repo.insert()
    else
      {:error, :unauthorized}
    end
  end

  @doc """
  Returns a changeset for the workspace form.
  """
  def change_workspace(%Workspace{} = workspace, attrs \\ %{}) do
    Workspace.changeset(workspace, attrs)
  end
end
