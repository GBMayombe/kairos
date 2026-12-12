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

# One account of each type to log in with during development. Never created in
# production. They all have the same password.
if Application.get_env(:kairos, :dev_routes) do
  password_hash = Argon2.hash_pwd_salt("kairos-demo-password")

  for {username, first_name, type} <- [
        {"demo", "Demo", :sudo},
        {"admin", "Admin", :admin},
        {"user", "User", :user}
      ] do
    Kairos.Repo.insert!(
      %Kairos.Accounts.Account{
        username: username,
        first_name: first_name,
        last_name: "Account",
        email: "#{username}@example.com",
        password_hash: password_hash,
        status: :active,
        type: type
      },
      on_conflict: :nothing
    )
  end
end
