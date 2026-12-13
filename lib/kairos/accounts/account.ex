defmodule Kairos.Accounts.Account do
  @moduledoc """
  A person who can use Kairos.

  A `pending` account only has an email, a type and a status. The other fields
  are filled in when the person registers.
  """
  use Ecto.Schema

  schema "accounts" do
    field :uuid, Ecto.UUID, autogenerate: true
    field :username, :string
    field :first_name, :string
    field :last_name, :string
    field :email, :string
    field :phone, :string
    field :password_hash, :string, redact: true
    field :status, Ecto.Enum, values: [:pending, :active, :suspended], default: :pending
    field :type, Ecto.Enum, values: [:sudo, :admin, :user]

    timestamps(type: :utc_datetime)
  end

  @doc """
  Full name, or the username of an account that has none.
  """
  def display_name(%__MODULE__{} = account) do
    case Enum.filter([account.first_name, account.last_name], & &1) do
      [] -> account.username
      names -> Enum.join(names, " ")
    end
  end
end
