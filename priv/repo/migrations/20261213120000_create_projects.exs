defmodule Kairos.Repo.Migrations.CreateProjects do
  use Ecto.Migration

  def change do
    create table(:projects) do
      add :uuid, :uuid, null: false
      add :workspace_id, references(:workspaces, on_delete: :delete_all), null: false
      add :owner_id, references(:accounts, on_delete: :restrict), null: false
      add :name, :string, null: false
      add :description, :text
      add :status, :string, null: false, default: "planning"
      add :type, :string, null: false
      add :starting_date, :date, null: false
      add :deadline, :date

      timestamps(type: :utc_datetime)
    end

    create unique_index(:projects, [:uuid])
    create index(:projects, [:workspace_id])
    create index(:projects, [:owner_id])

    create constraint(:projects, :status_allowed,
             check: "status IN ('planning', 'in_progress', 'on_hold', 'completed')"
           )

    create constraint(:projects, :type_allowed, check: "type IN ('continuous', 'non_continuous')")

    create constraint(:projects, :deadline_matches_type,
             check: """
             (type <> 'continuous' OR deadline IS NULL)
             AND (type <> 'non_continuous' OR (deadline IS NOT NULL AND deadline >= starting_date))
             """
           )

    create table(:project_members, primary_key: false) do
      add :project_id, references(:projects, on_delete: :delete_all), primary_key: true
      add :account_id, references(:accounts, on_delete: :restrict), primary_key: true

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:project_members, [:account_id])
  end
end
