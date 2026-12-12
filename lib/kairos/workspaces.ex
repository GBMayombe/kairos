defmodule Kairos.Workspaces do
  @moduledoc """
  Workspaces, and who may see and create them.
  """
  import Ecto.Query

  alias Kairos.Accounts.Account
  alias Kairos.Repo
  alias Kairos.Workspaces.Workspace

  @doc """
  Lists the workspaces the account can see, oldest first, with their owners.
  """
  def list_workspaces(%Account{} = account) do
    account
    |> visible_query()
    |> order_by(:id)
    |> preload(:owner)
    |> Repo.all()
  end

  defp visible_query(%Account{type: :sudo}), do: Workspace

  # Belonging to one of its projects will also give access, once projects exist.
  defp visible_query(%Account{id: id}), do: where(Workspace, owner_id: ^id)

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
