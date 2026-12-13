defmodule KairosWeb.NotificationBell do
  @moduledoc """
  State of the notification bell in `KairosWeb.Layouts.app_shell/1`, kept up to
  date on every logged-in LiveView.

  Assigns `notifications`: whether some are unread, whether the list is open, and
  the list itself. Opening the list marks them all as read; those that were unread
  keep their dot until the list is closed.
  """
  import Phoenix.Component, only: [assign: 3, update: 3]
  import Phoenix.LiveView, only: [attach_hook: 4, connected?: 1]

  alias Kairos.Notifications

  def on_mount(:default, _params, _session, socket) do
    account = socket.assigns.current_scope.account
    if connected?(socket), do: Notifications.subscribe(account)

    {:cont,
     socket
     |> assign(:notifications, %{unread?: Notifications.unread?(account), open?: false, list: []})
     |> attach_hook(:notification_bell, :handle_event, &handle_event/3)
     |> attach_hook(:notification_bell, :handle_info, &handle_info/2)}
  end

  defp handle_event("toggle-notifications", _params, socket) do
    if socket.assigns.notifications.open?,
      do: {:halt, close(socket)},
      else: {:halt, open(socket)}
  end

  defp handle_event("close-notifications", _params, socket), do: {:halt, close(socket)}
  defp handle_event(_event, _params, socket), do: {:cont, socket}

  defp handle_info({Notifications, :created}, socket) do
    if socket.assigns.notifications.open?,
      do: {:halt, open(socket)},
      else: {:halt, update(socket, :notifications, &%{&1 | unread?: true})}
  end

  defp handle_info(_message, socket), do: {:cont, socket}

  defp open(socket) do
    account = socket.assigns.current_scope.account
    list = Notifications.list_notifications(account)
    :ok = Notifications.mark_all_read(account)

    assign(socket, :notifications, %{unread?: false, open?: true, list: list})
  end

  defp close(socket),
    do: assign(socket, :notifications, %{unread?: false, open?: false, list: []})
end
