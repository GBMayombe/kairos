defmodule Kairos.Tasks.TaskWatcher do
  @moduledoc """
  A project member who follows a task and is notified about it.
  """
  use Ecto.Schema

  alias Kairos.Accounts.Account
  alias Kairos.Projects.Project
  alias Kairos.Tasks.Task

  @primary_key false
  schema "task_watchers" do
    belongs_to :task, Task, primary_key: true
    belongs_to :account, Account, primary_key: true
    belongs_to :project, Project

    timestamps(type: :utc_datetime, updated_at: false)
  end
end
