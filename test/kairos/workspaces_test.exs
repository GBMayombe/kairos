defmodule Kairos.WorkspacesTest do
  use Kairos.DataCase, async: true

  import Kairos.AccountsFixtures
  import Kairos.WorkspacesFixtures

  alias Kairos.Workspaces
  alias Kairos.Workspaces.Workspace

  defp listed_ids(account), do: account |> Workspaces.list_workspaces() |> Enum.map(& &1.id)

  describe "list_workspaces/1" do
    setup do
      admin = account_fixture(type: :admin)
      other = account_fixture(type: :admin)

      %{admin: admin, own: workspace_fixture(admin), foreign: workspace_fixture(other)}
    end

    test "gives admins the workspaces they own", %{admin: admin, own: own} do
      assert listed_ids(admin) == [own.id]
    end

    test "gives sudo accounts every workspace, with its owner", %{own: own, foreign: foreign} do
      sudo = account_fixture(type: :sudo)
      assert listed_ids(sudo) == [own.id, foreign.id]
      assert [%{owner: %{username: _}} | _] = Workspaces.list_workspaces(sudo)
    end

    test "gives user accounts none" do
      assert listed_ids(account_fixture(type: :user)) == []
    end
  end

  describe "create_workspace/2" do
    test "makes sudo and admin accounts the owner" do
      for type <- [:sudo, :admin] do
        account = account_fixture(type: type)

        assert {:ok, workspace} =
                 Workspaces.create_workspace(account, %{"name" => " Studio ", "color" => "red"})

        assert %{name: "Studio", color: :red, description: nil} = workspace
        assert workspace.owner_id == account.id
        assert workspace.uuid
      end
    end

    test "refuses user accounts" do
      account = account_fixture(type: :user)
      assert {:error, :unauthorized} = Workspaces.create_workspace(account, %{"name" => "Studio"})
      refute Repo.exists?(Workspace)
    end

    test "ignores an owner given with the form" do
      account = account_fixture(type: :admin)
      other = account_fixture(type: :admin)
      attrs = %{"name" => "Studio", "owner_id" => other.id}

      assert {:ok, workspace} = Workspaces.create_workspace(account, attrs)
      assert workspace.owner_id == account.id
    end

    test "requires a name that is not too long, and an allowed color" do
      account = account_fixture(type: :admin)

      assert {:error, changeset} =
               Workspaces.create_workspace(account, %{"name" => "  ", "color" => "pink"})

      assert %{name: ["can't be blank"], color: ["is invalid"]} = errors_on(changeset)

      assert {:error, changeset} =
               Workspaces.create_workspace(account, %{"name" => String.duplicate("a", 101)})

      assert %{name: ["should be at most 100 character(s)"]} = errors_on(changeset)
    end
  end

  describe "database constraints" do
    test "only the listed colors are allowed" do
      workspace = workspace_fixture(account_fixture(type: :admin))

      assert_raise Postgrex.Error, ~r/color_allowed/, fn ->
        Repo.query!("UPDATE workspaces SET color = 'pink' WHERE id = $1", [workspace.id])
      end
    end

    test "an account that owns a workspace cannot be deleted" do
      account = account_fixture(type: :admin)
      workspace_fixture(account)

      assert_raise Ecto.ConstraintError, ~r/workspaces_owner_id_fkey/, fn ->
        Repo.delete!(account)
      end
    end
  end
end
