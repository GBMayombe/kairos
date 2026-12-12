defmodule Kairos.Repo.Migrations.CreateAccounts do
  use Ecto.Migration

  def change do
    execute "CREATE EXTENSION IF NOT EXISTS citext", ""

    create table(:accounts) do
      add :uuid, :uuid, null: false
      add :username, :citext
      add :first_name, :string
      add :last_name, :string
      add :email, :citext, null: false
      add :phone, :string
      add :password_hash, :string
      add :status, :string, null: false, default: "pending"
      add :type, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:accounts, [:uuid])
    create unique_index(:accounts, [:username])
    create unique_index(:accounts, [:email])

    create constraint(:accounts, :status_allowed,
             check: "status IN ('pending', 'active', 'suspended')"
           )

    create constraint(:accounts, :type_allowed, check: "type IN ('sudo', 'admin', 'user')")

    create constraint(:accounts, :credentials_present_unless_pending,
             check: "status = 'pending' OR (username IS NOT NULL AND password_hash IS NOT NULL)"
           )

    create table(:account_tokens) do
      add :account_id, references(:accounts, on_delete: :delete_all), null: false
      add :context, :string, null: false
      add :token_hash, :binary, null: false
      add :expires_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:account_tokens, [:account_id])
    create unique_index(:account_tokens, [:token_hash])

    create constraint(:account_tokens, :context_allowed,
             check: "context IN ('registration', 'session', 'password_reset')"
           )
  end
end
