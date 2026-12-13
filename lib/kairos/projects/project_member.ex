defmodule Kairos.Projects.ProjectMember do
  @moduledoc """
  An account that belongs to a project.
  """
  use Ecto.Schema

  alias Kairos.Accounts.Account
  alias Kairos.Projects.Project

  @primary_key false
  schema "project_members" do
    belongs_to :project, Project, primary_key: true
    belongs_to :account, Account, primary_key: true

    timestamps(type: :utc_datetime, updated_at: false)
  end
end
