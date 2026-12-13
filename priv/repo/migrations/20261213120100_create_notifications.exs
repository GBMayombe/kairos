defmodule Kairos.Repo.Migrations.CreateNotifications do
  use Ecto.Migration

  # task_id, and the references to project members, come with the tasks table.
  def change do
    create table(:notifications) do
      add :uuid, :uuid, null: false
      add :account_id, references(:accounts, on_delete: :delete_all), null: false
      add :actor_id, references(:accounts, on_delete: :restrict)
      add :project_id, references(:projects, on_delete: :delete_all), null: false
      add :type, :string, null: false
      add :read_at, :utc_datetime

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:notifications, [:uuid])
    create index(:notifications, [:account_id, :inserted_at])
    create index(:notifications, [:actor_id])
    create index(:notifications, [:project_id])

    create constraint(:notifications, :type_allowed,
             check: """
             type IN ('project_created', 'project_invited', 'task_assigned',
                      'task_priority_changed', 'task_deadline_reached', 'task_updated',
                      'task_commented')
             """
           )

    create constraint(:notifications, :actor_present_unless_deadline,
             check: "type = 'task_deadline_reached' OR actor_id IS NOT NULL"
           )
  end
end
