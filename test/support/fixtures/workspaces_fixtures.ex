defmodule Kairos.WorkspacesFixtures do
  @moduledoc """
  Workspaces to use in tests.
  """
  alias Kairos.Repo
  alias Kairos.Workspaces.Workspace

  def workspace_fixture(owner, attrs \\ %{}) do
    %Workspace{name: "Workspace #{System.unique_integer([:positive])}", owner_id: owner.id}
    |> Map.merge(Map.new(attrs))
    |> Repo.insert!()
  end
end
