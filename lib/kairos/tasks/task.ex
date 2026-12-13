defmodule Kairos.Tasks.Task do
  @moduledoc """
  A piece of work in a project, written by its author and possibly assigned to a
  member of the project.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias Kairos.Accounts.Account
  alias Kairos.Projects.Project

  @priorities [:high, :medium, :low]
  @statuses [:to_do, :in_progress, :on_hold, :completed]
  @name_max_length 200

  schema "tasks" do
    field :uuid, Ecto.UUID, autogenerate: true
    field :name, :string
    field :description, :string
    field :priority, Ecto.Enum, values: @priorities, default: :medium
    field :status, Ecto.Enum, values: @statuses, default: :to_do
    field :deadline, :date
    field :deadline_notified_for, :date
    field :completed_at, :utc_datetime
    field :comments, {:array, :map}, default: []
    field :lock_version, :integer, default: 1

    belongs_to :project, Project
    belongs_to :author, Account
    belongs_to :assignee, Account

    timestamps(type: :utc_datetime)
  end

  def priorities, do: @priorities

  def statuses, do: @statuses

  def name_max_length, do: @name_max_length

  @doc """
  Changeset for a new task. `assignees` are the ids of the accounts it may be
  assigned to: the project's active members.
  """
  def create_changeset(task, attrs, assignees) do
    task
    |> cast(attrs, [:name, :description, :priority, :status, :deadline, :assignee_id])
    |> update_change(:name, &(&1 && String.trim(&1)))
    |> update_change(:description, &(&1 && String.trim(&1)))
    |> validate_required([:name, :priority, :status])
    |> validate_length(:name, max: @name_max_length)
    |> validate_inclusion(:assignee_id, assignees,
      message: "must be an active member of the project"
    )
    |> put_completed_at()
    |> foreign_key_constraint(:assignee_id,
      name: :tasks_assignee_id_fkey,
      message: "must be an active member of the project"
    )
  end

  @doc """
  Changeset that moves a task to another status.
  """
  def status_changeset(task, status) do
    task
    |> cast(%{status: status}, [:status])
    |> validate_required([:status])
    |> put_completed_at()
    |> optimistic_lock(:lock_version)
  end

  # completed_at is set if, and only if, the task is completed.
  defp put_completed_at(changeset) do
    case {get_field(changeset, :status), get_field(changeset, :completed_at)} do
      {:completed, nil} -> put_change(changeset, :completed_at, DateTime.utc_now(:second))
      {:completed, _at} -> changeset
      {_status, _at} -> put_change(changeset, :completed_at, nil)
    end
  end
end
