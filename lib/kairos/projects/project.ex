defmodule Kairos.Projects.Project do
  @moduledoc """
  A piece of work inside a workspace, managed by its owner, the project manager.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias Kairos.Accounts.Account
  alias Kairos.Projects.ProjectMember
  alias Kairos.Workspaces.Workspace

  @statuses [:planning, :in_progress, :on_hold, :completed]
  @types [:non_continuous, :continuous]
  @name_max_length 100

  schema "projects" do
    field :uuid, Ecto.UUID, autogenerate: true
    field :name, :string
    field :description, :string
    field :status, Ecto.Enum, values: @statuses, default: :planning
    field :type, Ecto.Enum, values: @types, default: :non_continuous
    field :starting_date, :date
    field :deadline, :date
    field :task_count, :integer, virtual: true, default: 0
    field :completed_task_count, :integer, virtual: true, default: 0

    belongs_to :workspace, Workspace
    belongs_to :owner, Account
    has_many :members, ProjectMember

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @statuses

  def types, do: @types

  def name_max_length, do: @name_max_length

  @doc false
  def changeset(project, attrs) do
    project
    |> cast(attrs, [:name, :status, :type, :starting_date, :deadline])
    |> update_change(:name, &(&1 && String.trim(&1)))
    |> validate_required([:name, :status, :type, :starting_date])
    |> validate_length(:name, max: @name_max_length)
    |> validate_deadline()
    |> check_constraint(:deadline, name: :deadline_matches_type)
  end

  # A continuous project never ends, so a deadline given with it is dropped.
  defp validate_deadline(changeset) do
    case get_field(changeset, :type) do
      :continuous ->
        put_change(changeset, :deadline, nil)

      _non_continuous ->
        changeset
        |> validate_required([:deadline])
        |> validate_deadline_after_start()
    end
  end

  defp validate_deadline_after_start(changeset) do
    start = get_field(changeset, :starting_date)
    deadline = get_field(changeset, :deadline)

    if start && deadline && Date.before?(deadline, start) do
      add_error(changeset, :deadline, "must be on or after the starting date")
    else
      changeset
    end
  end
end
