defmodule Kairos.Workspaces.Workspace do
  @moduledoc """
  A group of projects, owned by a sudo or admin account.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias Kairos.Accounts.Account

  @colors [:slate, :red, :amber, :green, :blue, :violet]
  @name_max_length 100

  schema "workspaces" do
    field :uuid, Ecto.UUID, autogenerate: true
    field :name, :string
    field :description, :string
    field :color, Ecto.Enum, values: @colors, default: :blue
    field :project_count, :integer, virtual: true, default: 0

    belongs_to :owner, Account

    timestamps(type: :utc_datetime)
  end

  def colors, do: @colors

  def name_max_length, do: @name_max_length

  @doc false
  def changeset(workspace, attrs) do
    workspace
    |> cast(attrs, [:name, :color])
    |> update_change(:name, &(&1 && String.trim(&1)))
    |> validate_required([:name, :color])
    |> validate_length(:name, max: @name_max_length)
  end
end
