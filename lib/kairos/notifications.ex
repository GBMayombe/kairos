defmodule Kairos.Notifications do
  @moduledoc """
  Notifications inbox, and their delivery to the recipient's open pages.

  Open pages subscribe with `subscribe/1` and receive `{Kairos.Notifications, :created}`.
  """
  import Ecto.Query

  alias Kairos.Accounts.Account
  alias Kairos.Notifications.Notification
  alias Kairos.Repo

  @list_limit 20

  @doc """
  Subscribes the current process to the account's new notifications.
  """
  def subscribe(%Account{uuid: uuid}), do: Phoenix.PubSub.subscribe(Kairos.PubSub, topic(uuid))

  @doc """
  Tells the account's open pages that it has a new notification. Call it once the
  transaction that saved the notification has committed.
  """
  def broadcast_created(%Account{uuid: uuid}), do: broadcast_created(uuid)

  def broadcast_created(uuid) when is_binary(uuid) do
    Phoenix.PubSub.broadcast(Kairos.PubSub, topic(uuid), {__MODULE__, :created})
  end

  defp topic(uuid), do: "account:#{uuid}"

  @doc """
  Builds the notification sent to a workspace owner when someone else creates a
  project in their workspace. Insert it in the same transaction as the project.
  """
  def project_created(project, %Account{} = actor, %Account{} = recipient) do
    %Notification{
      type: :project_created,
      account_id: recipient.id,
      actor_id: actor.id,
      project_id: project.id
    }
  end

  @doc """
  Builds the notification sent to someone added to a project. Insert it in the
  same transaction as the membership.
  """
  def project_invited(project, %Account{} = actor, %Account{} = recipient) do
    %Notification{
      type: :project_invited,
      account_id: recipient.id,
      actor_id: actor.id,
      project_id: project.id
    }
  end

  @doc """
  Builds the notification sent to the assignee of a task. Insert it in the same
  transaction as the task.
  """
  def task_assigned(task, %Account{} = actor, recipient_id) do
    %Notification{
      type: :task_assigned,
      account_id: recipient_id,
      actor_id: actor.id,
      project_id: task.project_id,
      task_id: task.id
    }
  end

  @doc """
  Lists the account's latest notifications, newest first, with what they concern.
  """
  def list_notifications(%Account{id: id}) do
    Notification
    |> where(account_id: ^id)
    |> order_by(desc: :inserted_at, desc: :id)
    |> limit(@list_limit)
    |> preload([:actor, :task, project: :workspace])
    |> Repo.all()
  end

  @doc """
  Whether the account has notifications it has not read.
  """
  def unread?(%Account{id: id}) do
    Notification |> where(account_id: ^id) |> where([n], is_nil(n.read_at)) |> Repo.exists?()
  end

  @doc """
  Marks all of the account's notifications as read.
  """
  def mark_all_read(%Account{id: id}) do
    Notification
    |> where(account_id: ^id)
    |> where([n], is_nil(n.read_at))
    |> Repo.update_all(set: [read_at: DateTime.utc_now(:second)])

    :ok
  end
end
