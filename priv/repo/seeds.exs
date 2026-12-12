# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     Kairos.Repo.insert!(%Kairos.SomeSchema{})
#
# We recommend using the bang functions (`insert!`, `update!`
# and so on) as they will fail if something goes wrong.

# An account to log in with during development. Never created in production.
if Application.get_env(:kairos, :dev_routes) do
  Kairos.Repo.insert!(
    %Kairos.Accounts.Account{
      username: "demo",
      first_name: "Demo",
      last_name: "Account",
      email: "demo@example.com",
      password_hash: Argon2.hash_pwd_salt("kairos-demo-password"),
      status: :active,
      type: :sudo
    },
    on_conflict: :nothing
  )
end
