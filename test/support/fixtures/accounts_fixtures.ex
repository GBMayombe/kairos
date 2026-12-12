defmodule Kairos.AccountsFixtures do
  @moduledoc """
  Accounts to use in tests.
  """
  alias Kairos.Accounts.Account
  alias Kairos.Repo

  def valid_password, do: "correct horse battery"

  def account_fixture(attrs \\ %{}) do
    n = System.unique_integer([:positive])

    %Account{
      username: "person#{n}",
      email: "person#{n}@example.com",
      password_hash: Argon2.hash_pwd_salt(valid_password()),
      status: :active,
      type: :user
    }
    |> Map.merge(Map.new(attrs))
    |> Repo.insert!()
  end
end
