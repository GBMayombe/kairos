defmodule Kairos.ProjectsTest do
  use Kairos.DataCase, async: true

  import Kairos.AccountsFixtures
  import Kairos.ProjectsFixtures
  import Kairos.WorkspacesFixtures

  alias Kairos.Notifications.Notification
  alias Kairos.Projects
  alias Kairos.Projects.{Project, ProjectMember}

  @valid_attrs %{
    "name" => " Warehouse move ",
    "status" => "in_progress",
    "type" => "non_continuous",
    "starting_date" => "2027-01-04",
    "deadline" => "2027-01-29"
  }

  defp listed_ids(account, workspace, status \\ nil) do
    account |> Projects.list_projects(workspace, status) |> Enum.map(& &1.id)
  end

  describe "list_projects/3" do
    setup do
      owner = account_fixture(type: :admin)
      workspace = workspace_fixture(owner)
      member = account_fixture(type: :user)

      shared = project_fixture(workspace, owner, status: :in_progress)
      add_member(shared, member)
      hidden = project_fixture(workspace, account_fixture(type: :admin), status: :planning)

      %{owner: owner, workspace: workspace, member: member, shared: shared, hidden: hidden}
    end

    test "gives sudo accounts every project of the workspace, with its manager", context do
      sudo = account_fixture(type: :sudo)
      project_fixture(workspace_fixture(context.owner), context.owner)

      assert listed_ids(sudo, context.workspace) == [context.shared.id, context.hidden.id]
      assert [%{owner: %{username: _}} | _] = Projects.list_projects(sudo, context.workspace)
    end

    test "gives other accounts the projects they are members of", context do
      assert listed_ids(context.member, context.workspace) == [context.shared.id]
      assert listed_ids(context.owner, context.workspace) == [context.shared.id]
    end

    test "only lists the given status", context do
      sudo = account_fixture(type: :sudo)
      assert listed_ids(sudo, context.workspace, :planning) == [context.hidden.id]
      assert listed_ids(sudo, context.workspace, :completed) == []
    end
  end

  describe "can_create_project?/2" do
    test "allows sudo accounts and the workspace owner only" do
      owner = account_fixture(type: :admin)
      workspace = workspace_fixture(owner)

      assert Projects.can_create_project?(owner, workspace)
      assert Projects.can_create_project?(account_fixture(type: :sudo), workspace)
      refute Projects.can_create_project?(account_fixture(type: :admin), workspace)
      refute Projects.can_create_project?(account_fixture(type: :user), workspace)
    end
  end

  describe "create_project/3" do
    test "makes the workspace owner the project manager and a member, without notifying them" do
      owner = account_fixture(type: :admin)
      workspace = workspace_fixture(owner)

      assert {:ok, project} = Projects.create_project(owner, workspace, @valid_attrs)

      assert %{name: "Warehouse move", status: :in_progress, type: :non_continuous} = project
      assert project.deadline == ~D[2027-01-29]
      assert project.owner_id == owner.id
      assert project.workspace_id == workspace.id
      assert Repo.get_by(ProjectMember, project_id: project.id, account_id: owner.id)
      refute Repo.exists?(Notification)
    end

    test "notifies the workspace owner when a sudo account creates the project" do
      owner = account_fixture(type: :admin)
      workspace = workspace_fixture(owner)
      sudo = account_fixture(type: :sudo)

      assert {:ok, project} = Projects.create_project(sudo, workspace, @valid_attrs)

      assert project.owner_id == sudo.id
      refute Repo.get_by(ProjectMember, project_id: project.id, account_id: owner.id)

      assert [notification] = Repo.all(Notification)
      assert notification.type == :project_created
      assert notification.account_id == owner.id
      assert notification.actor_id == sudo.id
      assert notification.project_id == project.id
      refute notification.read_at
    end

    test "refuses admins who do not own the workspace, and user accounts" do
      workspace = workspace_fixture(account_fixture(type: :admin))

      for type <- [:admin, :user] do
        assert {:error, :unauthorized} =
                 Projects.create_project(account_fixture(type: type), workspace, @valid_attrs)
      end

      refute Repo.exists?(Project)
    end

    test "requires a name, and a deadline on or after the starting date" do
      owner = account_fixture(type: :admin)
      workspace = workspace_fixture(owner)

      attrs = %{@valid_attrs | "name" => " ", "deadline" => ""}
      assert {:error, changeset} = Projects.create_project(owner, workspace, attrs)
      assert %{name: ["can't be blank"], deadline: ["can't be blank"]} = errors_on(changeset)

      attrs = %{@valid_attrs | "deadline" => "2027-01-03"}
      assert {:error, changeset} = Projects.create_project(owner, workspace, attrs)
      assert %{deadline: ["must be on or after the starting date"]} = errors_on(changeset)

      attrs = %{@valid_attrs | "status" => "lost", "type" => "sometimes"}
      assert {:error, changeset} = Projects.create_project(owner, workspace, attrs)
      assert %{status: ["is invalid"], type: ["is invalid"]} = errors_on(changeset)

      refute Repo.exists?(Project)
    end

    test "drops the deadline of a continuous project" do
      owner = account_fixture(type: :admin)
      attrs = %{@valid_attrs | "type" => "continuous"}

      assert {:ok, project} = Projects.create_project(owner, workspace_fixture(owner), attrs)
      assert project.type == :continuous
      refute project.deadline
    end

    test "ignores a project manager or workspace given with the form" do
      owner = account_fixture(type: :admin)
      workspace = workspace_fixture(owner)
      other = workspace_fixture(owner)

      attrs =
        Map.merge(@valid_attrs, %{"owner_id" => account_fixture().id, "workspace_id" => other.id})

      assert {:ok, project} = Projects.create_project(owner, workspace, attrs)
      assert project.owner_id == owner.id
      assert project.workspace_id == workspace.id
    end
  end

  describe "database constraints" do
    setup do
      owner = account_fixture(type: :admin)
      %{owner: owner, project: project_fixture(workspace_fixture(owner), owner)}
    end

    test "a deadline matches the type and is not before the start", %{project: project} do
      for sql <- [
            "UPDATE projects SET deadline = NULL WHERE id = $1",
            "UPDATE projects SET type = 'continuous' WHERE id = $1",
            "UPDATE projects SET deadline = starting_date - 1 WHERE id = $1"
          ] do
        assert_raise Postgrex.Error, ~r/deadline_matches_type/, fn ->
          Repo.query!(sql, [project.id])
        end
      end
    end

    test "only the listed statuses and types are allowed", %{project: project} do
      assert_raise Postgrex.Error, ~r/status_allowed/, fn ->
        Repo.query!("UPDATE projects SET status = 'lost' WHERE id = $1", [project.id])
      end

      assert_raise Postgrex.Error, ~r/type_allowed/, fn ->
        Repo.query!("UPDATE projects SET type = 'sometimes' WHERE id = $1", [project.id])
      end
    end

    test "deleting the workspace deletes its projects and their members", %{project: project} do
      Repo.delete!(Repo.get!(Kairos.Workspaces.Workspace, project.workspace_id))
      refute Repo.exists?(Project)
      refute Repo.exists?(ProjectMember)
    end

    test "an account that manages or belongs to a project cannot be deleted", %{owner: owner} do
      assert_raise Ecto.ConstraintError, fn -> Repo.delete!(owner) end
    end
  end

  describe "get_project!/2" do
    test "gets a project its members and sudo accounts can see" do
      manager = account_fixture(type: :admin, first_name: "Priya")
      project = project_fixture(workspace_fixture(manager), manager)

      assert %{id: id, workspace: %{}, owner: %{id: owner_id}, members: [member]} =
               Projects.get_project!(manager, project.uuid)

      assert {id, owner_id, member.account.first_name} == {project.id, manager.id, "Priya"}
      assert Projects.get_project!(account_fixture(type: :sudo), project.uuid)
    end

    test "raises the same error for a hidden, missing or malformed project" do
      manager = account_fixture(type: :admin)
      project = project_fixture(workspace_fixture(manager), manager)
      outsider = account_fixture(type: :admin)

      for uuid <- [project.uuid, Ecto.UUID.generate(), "not-a-uuid"] do
        assert_raise Ecto.NoResultsError, fn -> Projects.get_project!(outsider, uuid) end
      end
    end
  end

  describe "update_project/3" do
    setup do
      manager = account_fixture(type: :admin)
      %{manager: manager, project: project_fixture(workspace_fixture(manager), manager)}
    end

    test "lets the project manager and sudo accounts update the project", context do
      for account <- [context.manager, account_fixture(type: :sudo)] do
        attrs = %{"name" => "Fleet renewal", "status" => "on_hold"}
        assert {:ok, project} = Projects.update_project(account, context.project, attrs)
        assert %{name: "Fleet renewal", status: :on_hold} = project
      end
    end

    test "refuses other members, even admins", context do
      admin = account_fixture(type: :admin)
      add_member(context.project, admin)

      assert {:error, :unauthorized} =
               Projects.update_project(admin, context.project, %{"name" => "Fleet renewal"})
    end

    test "keeps the rules of new projects", context do
      attrs = %{"deadline" => "2026-01-01"}

      assert {:error, changeset} =
               Projects.update_project(context.manager, context.project, attrs)

      assert %{deadline: ["must be on or after the starting date"]} = errors_on(changeset)
    end
  end

  describe "invite_member/3" do
    setup do
      manager = account_fixture(type: :admin)
      %{manager: manager, project: project_fixture(workspace_fixture(manager), manager)}
    end

    test "adds an active account at once, and notifies them", context do
      invitee = account_fixture(username: "MeiTanaka")
      Kairos.Notifications.subscribe(invitee)
      Projects.subscribe(context.project)

      assert {:ok, %{id: id}} =
               Projects.invite_member(context.manager, context.project, %{
                 "username" => " meitanaka "
               })

      assert id == invitee.id
      assert Projects.can_view_project?(invitee, context.project)
      assert [%{type: :project_invited, account_id: ^id}] = Repo.all(Notification)
      assert_receive {Kairos.Notifications, :created}
      assert_receive {Projects, :changed}
    end

    test "does not notify a sudo account that adds itself", context do
      sudo = account_fixture(type: :sudo)

      assert {:ok, _sudo} =
               Projects.invite_member(sudo, context.project, %{"username" => sudo.username})

      refute Repo.exists?(Notification)
    end

    test "refuses unknown, inactive and existing members", context do
      suspended = account_fixture(status: :suspended)

      for {username, message} <- [
            {"", "can't be blank"},
            {"nobody", "does not match an active account"},
            {suspended.username, "does not match an active account"},
            {context.manager.username, "already belongs to the project"}
          ] do
        assert {:error, changeset} =
                 Projects.invite_member(context.manager, context.project, %{
                   "username" => username
                 })

        assert %{username: [^message]} = errors_on(changeset)
      end
    end

    test "refuses accounts other than the project manager and sudo accounts", context do
      admin = account_fixture(type: :admin)
      add_member(context.project, admin)
      invitee = account_fixture()

      assert {:error, :unauthorized} =
               Projects.invite_member(admin, context.project, %{"username" => invitee.username})

      refute Projects.can_view_project?(invitee, context.project)
    end
  end
end
