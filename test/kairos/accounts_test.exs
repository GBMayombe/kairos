defmodule Kairos.AccountsTest do
  use Kairos.DataCase, async: true

  import Kairos.AccountsFixtures

  alias Kairos.Accounts
  alias Kairos.Accounts.{Account, AccountToken}

  describe "authenticate/2" do
    test "returns the account, ignoring the case of the username" do
      %{id: id} = account_fixture(username: "Alice")
      assert {:ok, %Account{id: ^id}} = Accounts.authenticate("aLICE", valid_password())
    end

    test "refuses a wrong password and an unknown username alike" do
      account = account_fixture()
      assert {:error, :invalid_credentials} = Accounts.authenticate(account.username, "wrong")
      assert {:error, :invalid_credentials} = Accounts.authenticate("nobody", valid_password())
    end

    test "only reports a suspended account when the password is correct" do
      account = account_fixture(status: :suspended)
      assert {:error, :suspended} = Accounts.authenticate(account.username, valid_password())
      assert {:error, :invalid_credentials} = Accounts.authenticate(account.username, "wrong")
    end

    test "refuses a pending account" do
      account = account_fixture(status: :pending)

      assert {:error, :invalid_credentials} =
               Accounts.authenticate(account.username, valid_password())
    end
  end

  describe "session tokens" do
    test "identify the account until deleted" do
      account = account_fixture()
      token = Accounts.create_session_token(account)
      assert Accounts.get_account_by_session_token(token).id == account.id

      Accounts.delete_session_token(token)
      refute Accounts.get_account_by_session_token(token)
    end

    test "are stored as a hash only" do
      token = Accounts.create_session_token(account_fixture())
      refute Repo.get_by(AccountToken, token_hash: token)
    end

    test "stop working once expired" do
      token = Accounts.create_session_token(account_fixture())
      Repo.update_all(AccountToken, set: [expires_at: DateTime.utc_now(:second)])
      refute Accounts.get_account_by_session_token(token)
    end

    test "stop working when the account is suspended" do
      account = account_fixture()
      token = Accounts.create_session_token(account)
      account |> change(status: :suspended) |> Repo.update!()
      refute Accounts.get_account_by_session_token(token)
    end

    test "are deleted with the account" do
      account = account_fixture()
      Accounts.create_session_token(account)
      Repo.delete!(account)
      refute Repo.exists?(AccountToken)
    end
  end

  describe "database constraints" do
    test "usernames are unique, ignoring case" do
      account_fixture(username: "alice")

      assert_raise Ecto.ConstraintError, ~r/accounts_username_index/, fn ->
        account_fixture(username: "ALICE")
      end
    end

    test "emails are unique, ignoring case" do
      account_fixture(email: "alice@example.com")

      assert_raise Ecto.ConstraintError, ~r/accounts_email_index/, fn ->
        account_fixture(email: "Alice@Example.com")
      end
    end

    test "only a pending account can be without a username or password" do
      assert account_fixture(status: :pending, username: nil, password_hash: nil)

      assert_raise Ecto.ConstraintError, ~r/credentials_present_unless_pending/, fn ->
        account_fixture(password_hash: nil)
      end
    end
  end
end
