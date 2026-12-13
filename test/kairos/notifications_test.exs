defmodule Kairos.NotificationsTest do
  use Kairos.DataCase, async: true

  import Kairos.AccountsFixtures
  import Kairos.WorkspacesFixtures

  alias Kairos.{Notifications, Projects}

  @attrs %{"name" => "Warehouse move", "type" => "continuous", "starting_date" => "2027-01-04"}

  setup do
    owner = account_fixture(type: :admin, first_name: "Priya", last_name: "Nair")
    %{owner: owner, workspace: workspace_fixture(owner), sudo: account_fixture(type: :sudo)}
  end

  test "a project created by someone else reaches the workspace owner's open pages", context do
    Notifications.subscribe(context.owner)
    refute Notifications.unread?(context.owner)

    {:ok, project} = Projects.create_project(context.sudo, context.workspace, @attrs)

    assert_receive {Notifications, :created}
    assert Notifications.unread?(context.owner)
    refute Notifications.unread?(context.sudo)

    assert [notification] = Notifications.list_notifications(context.owner)
    assert notification.project.id == project.id
    assert notification.project.workspace.id == context.workspace.id
    assert notification.actor.id == context.sudo.id
  end

  test "nothing is sent about the owner's own project", context do
    Notifications.subscribe(context.owner)
    {:ok, _project} = Projects.create_project(context.owner, context.workspace, @attrs)

    refute_receive {Notifications, :created}
    assert Notifications.list_notifications(context.owner) == []
  end

  test "lists the newest first, and marks them all as read", context do
    {:ok, first} = Projects.create_project(context.sudo, context.workspace, @attrs)
    {:ok, second} = Projects.create_project(context.sudo, context.workspace, @attrs)

    assert [%{project: %{id: id_2}}, %{project: %{id: id_1}}] =
             Notifications.list_notifications(context.owner)

    assert {id_1, id_2} == {first.id, second.id}

    assert :ok = Notifications.mark_all_read(context.owner)
    refute Notifications.unread?(context.owner)
    assert Enum.all?(Notifications.list_notifications(context.owner), & &1.read_at)
  end
end
