defmodule Kairos.Notifications.Notification do
  @moduledoc """
  Something that happened and concerns an account, kept until it is read.

  `account_id` is the recipient and `actor_id` the account that made the change.
  """
  use Ecto.Schema

  alias Kairos.Accounts.Account
  alias Kairos.Projects.Project
  alias Kairos.Tasks.Task

  @types [
    :project_created,
    :project_invited,
    :task_assigned,
    :task_priority_changed,
    :task_deadline_reached,
    :task_updated,
    :task_commented
  ]

  schema "notifications" do
    field :uuid, Ecto.UUID, autogenerate: true
    field :type, Ecto.Enum, values: @types
    field :read_at, :utc_datetime

    belongs_to :account, Account
    belongs_to :actor, Account
    belongs_to :project, Project
    belongs_to :task, Task

    timestamps(type: :utc_datetime, updated_at: false)
  end
end
