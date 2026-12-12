defmodule Kairos.Repo.Migrations.CreateWorkspaces do
  use Ecto.Migration

  def change do
    create table(:workspaces) do
      add :uuid, :uuid, null: false
      add :name, :string, null: false
      add :description, :text
      add :color, :string, null: false
      add :owner_id, references(:accounts, on_delete: :restrict), null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:workspaces, [:uuid])
    create index(:workspaces, [:owner_id])

    create constraint(:workspaces, :color_allowed,
             check: "color IN ('slate', 'red', 'amber', 'green', 'blue', 'violet')"
           )
  end
end
