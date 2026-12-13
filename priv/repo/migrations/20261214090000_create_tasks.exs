defmodule Kairos.Repo.Migrations.CreateTasks do
  use Ecto.Migration

  def change do
    create table(:tasks) do
      add :uuid, :uuid, null: false
      add :project_id, references(:projects, on_delete: :delete_all), null: false
      add :author_id, references(:accounts, on_delete: :restrict), null: false

      # The assignee must be a member of the project, and leaves the task unassigned
      # when they leave it.
      add :assignee_id,
          references(:project_members,
            column: :account_id,
            with: [project_id: :project_id],
            on_delete: {:nilify, [:assignee_id]}
          )

      add :name, :string, null: false
      add :description, :text
      add :priority, :string, null: false, default: "medium"
      add :status, :string, null: false, default: "to_do"
      add :deadline, :date
      add :deadline_notified_for, :date
      add :completed_at, :utc_datetime
      add :comments, :map, null: false, default: fragment("'[]'::jsonb")
      add :lock_version, :integer, null: false, default: 1

      timestamps(type: :utc_datetime)
    end

    create unique_index(:tasks, [:uuid])
    # Lets watchers and notifications reference a task together with its project.
    create unique_index(:tasks, [:id, :project_id])
    create index(:tasks, [:project_id, :status])
    create index(:tasks, [:author_id])
    create index(:tasks, [:assignee_id])

    create constraint(:tasks, :priority_allowed, check: "priority IN ('high', 'medium', 'low')")

    create constraint(:tasks, :status_allowed,
             check: "status IN ('to_do', 'in_progress', 'on_hold', 'completed')"
           )

    create constraint(:tasks, :completed_at_matches_status,
             check: "(status = 'completed') = (completed_at IS NOT NULL)"
           )

    create table(:task_watchers, primary_key: false) do
      add :task_id,
          references(:tasks, with: [project_id: :project_id], on_delete: :delete_all),
          primary_key: true

      add :account_id,
          references(:project_members,
            column: :account_id,
            with: [project_id: :project_id],
            on_delete: :delete_all
          ),
          primary_key: true

      add :project_id, :bigint, null: false

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:task_watchers, [:account_id, :project_id])

    alter table(:notifications) do
      add :task_id, references(:tasks, with: [project_id: :project_id], on_delete: :delete_all)
    end

    create index(:notifications, [:task_id])

    create constraint(:notifications, :task_present_unless_project,
             check: "type IN ('project_created', 'project_invited') OR task_id IS NOT NULL"
           )
  end
end
