defmodule Kairos.ProjectsFixtures do
  @moduledoc """
  Projects to use in tests.
  """
  alias Kairos.Projects.{Project, ProjectMember}
  alias Kairos.Repo

  @doc """
  Inserts a project managed by `owner`, who becomes a member, as
  `Kairos.Projects.create_project/3` does, but without its permission check or
  notification.
  """
  def project_fixture(workspace, owner, attrs \\ %{}) do
    project =
      %Project{
        name: "Project #{System.unique_integer([:positive])}",
        workspace_id: workspace.id,
        owner_id: owner.id,
        type: :non_continuous,
        starting_date: ~D[2027-01-04],
        deadline: ~D[2027-01-29]
      }
      |> Map.merge(Map.new(attrs))
      |> Repo.insert!()

    add_member(project, owner)
    project
  end

  def add_member(project, account) do
    Repo.insert!(%ProjectMember{project_id: project.id, account_id: account.id})
  end
end
