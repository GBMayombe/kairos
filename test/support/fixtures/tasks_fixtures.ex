defmodule Kairos.TasksFixtures do
  @moduledoc """
  Tasks to use in tests.
  """
  alias Kairos.Repo
  alias Kairos.Tasks.Task

  @doc """
  Inserts a task written by `author`, without the permission check, watchers or
  notification of `Kairos.Tasks.create_task/3`.
  """
  def task_fixture(project, author, attrs \\ %{}) do
    attrs = Map.new(attrs)

    completed_at =
      if attrs[:status] == :completed, do: attrs[:completed_at] || DateTime.utc_now(:second)

    %Task{
      name: "Task #{System.unique_integer([:positive])}",
      project_id: project.id,
      author_id: author.id
    }
    |> Map.merge(Map.put(attrs, :completed_at, completed_at))
    |> Repo.insert!()
  end
end
