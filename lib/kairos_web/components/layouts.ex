defmodule KairosWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use KairosWeb, :html

  alias Kairos.Accounts.Account

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  attr :login_link, :boolean, default: true, doc: "whether logged-out visitors see a login link"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header class="mx-auto flex max-w-[68rem] items-center justify-between gap-2 px-3 py-4">
      <.link href={~p"/"} class="flex items-center gap-2.5 rounded-lg">
        <span class="grid size-[2.1875rem] place-items-center rounded-lg bg-brand text-on-brand">
          <Lucideicons.check_check class="size-5" stroke-width="1.75" aria-hidden="true" />
        </span>
        <span class="font-display text-lg font-bold tracking-tight">Kairos</span>
      </.link>

      <div class="flex items-center gap-1 sm:gap-2">
        <.locale_select />
        <.theme_toggle />
        <%= if @current_scope do %>
          <span class="mx-1 h-6 w-px bg-line sm:mx-2" aria-hidden="true"></span>
          <span id="current-username" class="hidden max-w-40 truncate text-sm font-medium sm:block">
            {@current_scope.account.username}
          </span>
          <.button id="logout" href={~p"/logout"} method="delete" class="max-sm:px-2.5">
            <Lucideicons.log_out class="size-[1.125rem] sm:hidden" aria-hidden="true" />
            <span class="max-sm:sr-only">{gettext("Log out")}</span>
          </.button>
        <% else %>
          <%!-- On phones the login button of the page itself is close enough --%>
          <.button
            :if={@login_link}
            id="header-login"
            href={~p"/login"}
            variant="primary"
            class="max-sm:hidden"
          >
            {gettext("Log in")}
          </.button>
        <% end %>
      </div>
    </header>

    <main>{render_slot(@inner_block)}</main>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Renders the layout of pages for logged-in accounts: the navigation, beside the
  page on desktop and above it on phones, and a header.

  ## Examples

      <Layouts.app_shell
        flash={@flash}
        current_scope={@current_scope}
        notifications={@notifications}
        active={:workspaces}
      >
        <h1>Content</h1>
      </Layouts.app_shell>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :current_scope, :map, required: true, doc: "the scope of the logged-in account"
  attr :active, :atom, required: true, doc: "the navigation entry of the current page"

  attr :notifications, :map,
    required: true,
    doc: "the state of the notification bell, assigned by KairosWeb.NotificationBell"

  slot :inner_block, required: true

  def app_shell(assigns) do
    ~H"""
    <div class="md:flex">
      <aside
        id="sidebar"
        class="border-b border-line bg-surface px-2 pt-3.5 pb-2.5 md:sticky md:top-0 md:flex md:h-dvh md:w-57 md:shrink-0 md:flex-col md:overflow-y-auto md:border-r md:border-b-0 md:px-3.5 collapsed:w-17"
      >
        <div class="flex items-center justify-between gap-2 px-2 md:px-0 collapsed:flex-col">
          <.link href={~p"/"} class="flex items-center gap-2.5 rounded-lg">
            <span class="grid size-[2.1875rem] place-items-center rounded-lg bg-brand text-on-brand">
              <Lucideicons.check_check class="size-5" stroke-width="1.75" aria-hidden="true" />
            </span>
            <span class="font-display text-lg font-bold tracking-tight collapsed:sr-only">
              Kairos
            </span>
          </.link>
          <button
            id="sidebar-toggle"
            type="button"
            phx-click={JS.dispatch("phx:toggle-sidebar")}
            aria-label={gettext("Reduce or expand the menu")}
            class="hidden size-9 cursor-pointer place-items-center rounded-lg text-muted transition-colors hover:bg-line hover:text-ink md:grid"
          >
            <Lucideicons.panel_left_close class="size-4 collapsed:hidden" aria-hidden="true" />
            <Lucideicons.panel_left_open class="hidden size-4 collapsed:block" aria-hidden="true" />
          </button>
        </div>

        <p class="mt-4.5 mb-3 hidden px-2.5 text-xs font-semibold text-muted md:block collapsed:hidden">
          {gettext("Workspace")}
        </p>

        <nav
          aria-label={gettext("Main menu")}
          class="mt-4 flex gap-1 md:mt-0 md:flex-col md:gap-1.5 collapsed:mt-4"
        >
          <%!-- Entries without a link are for pages that do not exist yet --%>
          <.nav_item id="nav-dashboard" label={gettext("Dashboard")}>
            <Lucideicons.layout_dashboard class="size-4.5 shrink-0" aria-hidden="true" />
          </.nav_item>
          <.nav_item
            id="nav-workspaces"
            label={gettext("Workspaces")}
            navigate={~p"/workspaces"}
            active={@active == :workspaces}
          >
            <Lucideicons.layers class="size-4.5 shrink-0" aria-hidden="true" />
          </.nav_item>
          <.nav_item id="nav-projects" label={gettext("Projects")} active={@active == :projects}>
            <Lucideicons.folder_kanban class="size-4.5 shrink-0" aria-hidden="true" />
          </.nav_item>
          <.nav_item id="nav-tasks" label={gettext("My tasks")}>
            <Lucideicons.square_check_big class="size-4.5 shrink-0" aria-hidden="true" />
          </.nav_item>
          <.nav_item
            :if={@current_scope.account.type == :sudo}
            id="nav-accounts"
            label={gettext("Manage accounts")}
          >
            <Lucideicons.users class="size-4.5 shrink-0" aria-hidden="true" />
          </.nav_item>
        </nav>

        <div class="mt-auto hidden border-t border-line pt-3 md:block">
          <.link
            id="logout"
            href={~p"/logout"}
            method="delete"
            title={gettext("Disconnect")}
            class="flex min-h-10 items-center gap-3 rounded-lg px-2.5 text-[0.9375rem] font-semibold text-muted transition-colors hover:bg-line hover:text-ink collapsed:justify-center"
          >
            <Lucideicons.log_out class="size-4.5 shrink-0" aria-hidden="true" />
            <span class="collapsed:sr-only">{gettext("Disconnect")}</span>
          </.link>
        </div>
      </aside>

      <div class="min-w-0 flex-1">
        <header class="relative flex h-16.5 items-center justify-end gap-1 border-b border-line bg-surface px-4 md:gap-2 md:px-7">
          <.locale_select compact />
          <.theme_toggle />
          <span class="mx-1 h-6 w-px bg-line md:mx-3" aria-hidden="true"></span>
          <.notification_bell notifications={@notifications} />
          <.account_menu account={@current_scope.account} />
        </header>

        <main class="mx-auto max-w-[68rem] px-4 pt-7 pb-16 md:px-3">
          {render_slot(@inner_block)}
        </main>
      </div>
    </div>

    <.flash_group flash={@flash} />
    """
  end

  attr :id, :string, required: true
  attr :label, :string, required: true
  attr :navigate, :string, default: nil
  attr :active, :boolean, default: false
  slot :inner_block, required: true, doc: "the icon"

  defp nav_item(assigns) do
    assigns =
      assign(assigns, :class, [
        "flex min-w-0 flex-1 flex-col items-center gap-1 rounded-lg px-0.5 py-2 text-center text-[0.625rem] leading-tight font-semibold",
        "md:min-h-10 md:flex-none md:flex-row md:gap-3 md:px-2.5 md:py-1 md:text-left md:text-[0.9375rem]",
        "collapsed:justify-center",
        if(assigns.active, do: "bg-green-soft text-green-ink", else: "text-muted"),
        assigns.navigate && not assigns.active && "transition-colors hover:bg-line hover:text-ink"
      ])

    ~H"""
    <.link
      :if={@navigate}
      id={@id}
      navigate={@navigate}
      title={@label}
      aria-current={@active && "page"}
      class={@class}
    >
      {render_slot(@inner_block)}
      <span class="collapsed:sr-only">{@label}</span>
    </.link>
    <span
      :if={!@navigate}
      id={@id}
      title={@label}
      aria-disabled={!@active && "true"}
      aria-current={@active && "page"}
      class={@class}
    >
      {render_slot(@inner_block)}
      <span class="collapsed:sr-only">{@label}</span>
    </span>
    """
  end

  # Events are handled by KairosWeb.NotificationBell.
  attr :notifications, :map, required: true

  defp notification_bell(assigns) do
    ~H"""
    <div class="md:relative" phx-click-away={@notifications.open? && "close-notifications"}>
      <button
        id="notifications-button"
        type="button"
        phx-click="toggle-notifications"
        aria-label={gettext("Notifications")}
        aria-expanded={to_string(@notifications.open?)}
        aria-controls="notifications-panel"
        class="relative grid size-10 cursor-pointer place-items-center rounded-lg text-muted transition-colors hover:bg-line hover:text-ink"
      >
        <Lucideicons.bell class="size-[1.125rem]" aria-hidden="true" />
        <span
          :if={@notifications.unread?}
          id="notifications-unread"
          class="absolute top-2 right-2.5 size-2 rounded-full bg-workspace-amber ring-2 ring-surface"
        >
          <span class="sr-only">{gettext("Unread notifications")}</span>
        </span>
      </button>

      <div
        :if={@notifications.open?}
        id="notifications-panel"
        phx-window-keydown="close-notifications"
        phx-key="Escape"
        class="absolute top-full right-4 left-4 z-20 mt-1 rounded-xl border border-line bg-surface p-1.5 shadow-lg md:right-0 md:left-auto md:mt-2 md:w-88"
      >
        <p class="border-b border-line px-2.5 pt-1.5 pb-2.5 text-sm font-semibold">
          {gettext("Notifications")}
        </p>
        <p
          :if={@notifications.list == []}
          id="notifications-empty"
          class="px-2.5 py-6 text-center text-sm text-muted"
        >
          {gettext("No notifications yet.")}
        </p>
        <ul id="notifications-list" class="mt-1.5 max-h-96 overflow-y-auto">
          <li :for={notification <- @notifications.list} id={"notification-#{notification.uuid}"}>
            <.link
              navigate={notification_path(notification)}
              class="flex gap-3 rounded-lg px-2.5 py-2 transition-colors hover:bg-line"
            >
              <span
                class={[
                  "mt-1.5 size-2 shrink-0 rounded-full",
                  if(notification.read_at, do: "bg-transparent", else: "bg-brand")
                ]}
                aria-hidden="true"
              />
              <span class="min-w-0">
                <span class="block text-sm break-words">{notification_text(notification)}</span>
                <span class="block text-xs text-muted">
                  {KairosWeb.Dates.short(DateTime.to_date(notification.inserted_at))}
                </span>
              </span>
            </.link>
          </li>
        </ul>
      </div>
    </div>
    """
  end

  defp notification_path(%{type: :project_created, project: project}) do
    ~p"/workspaces/#{project.workspace.uuid}"
  end

  defp notification_path(%{type: :project_invited, project: project}) do
    ~p"/projects/#{project.uuid}"
  end

  # Tasks have no page of their own yet.
  defp notification_path(%{project: project}), do: ~p"/projects/#{project.uuid}/tasks"

  defp notification_text(%{type: :project_invited} = notification) do
    gettext("%{actor} added you to the project %{project}.",
      actor: Account.display_name(notification.actor),
      project: notification.project.name
    )
  end

  defp notification_text(%{type: :task_assigned} = notification) do
    gettext("%{actor} assigned you the task %{task} in %{project}.",
      actor: Account.display_name(notification.actor),
      task: notification.task.name,
      project: notification.project.name
    )
  end

  defp notification_text(%{type: :project_created} = notification) do
    gettext("%{actor} created the project %{project} in %{workspace}.",
      actor: Account.display_name(notification.actor),
      project: notification.project.name,
      workspace: notification.project.workspace.name
    )
  end

  attr :account, :map, required: true

  defp account_menu(assigns) do
    assigns = assign(assigns, :name, Account.display_name(assigns.account))

    ~H"""
    <div class="relative" phx-click-away={close_account_menu()}>
      <button
        id="account-menu-button"
        type="button"
        phx-click={
          JS.toggle(to: "#account-menu")
          |> JS.toggle_attribute({"aria-expanded", "true", "false"})
        }
        phx-window-keydown={close_account_menu()}
        phx-key="Escape"
        aria-expanded="false"
        aria-controls="account-menu"
        class="flex min-h-10 cursor-pointer items-center gap-2 rounded-lg px-1.5 transition-colors hover:bg-line"
      >
        <span
          class="grid size-8.5 shrink-0 place-items-center rounded-full bg-green-soft text-xs font-bold text-green-ink"
          aria-hidden="true"
        >
          {initials(@name)}
        </span>
        <span id="current-account" class="max-w-48 truncate text-sm font-semibold max-md:sr-only">
          {@name}
        </span>
        <Lucideicons.chevron_down class="size-3.5 text-muted max-md:hidden" aria-hidden="true" />
      </button>

      <div
        id="account-menu"
        class="absolute top-full right-0 z-10 mt-2 hidden w-56 rounded-xl border border-line bg-surface p-1.5 shadow-lg"
      >
        <div class="border-b border-line px-2.5 pt-1.5 pb-2.5">
          <p class="truncate text-sm font-semibold">{@name}</p>
          <p class="truncate text-xs text-muted">{@account.username}</p>
        </div>
        <.link
          id="account-menu-logout"
          href={~p"/logout"}
          method="delete"
          class="mt-1.5 flex min-h-10 items-center gap-3 rounded-lg px-2.5 text-sm font-semibold text-muted transition-colors hover:bg-line hover:text-ink"
        >
          <Lucideicons.log_out class="size-4" aria-hidden="true" />
          {gettext("Disconnect")}
        </.link>
      </div>
    </div>
    """
  end

  defp close_account_menu do
    JS.hide(to: "#account-menu")
    |> JS.set_attribute({"aria-expanded", "false"}, to: "#account-menu-button")
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        auto_close={false}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        auto_close={false}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Switches between the light and dark themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <button
      id="theme-toggle"
      type="button"
      phx-click={JS.dispatch("phx:toggle-theme")}
      aria-label={gettext("Switch between light and dark")}
      class="grid size-10 cursor-pointer place-items-center rounded-lg text-muted transition-colors hover:bg-line hover:text-ink"
    >
      <Lucideicons.moon class="size-[1.125rem] dark:hidden" aria-hidden="true" />
      <Lucideicons.sun class="hidden size-[1.125rem] dark:block" aria-hidden="true" />
    </button>
    """
  end

  # Submitted by assets/js/select.js as soon as a language is chosen.
  attr :compact, :boolean, default: false, doc: "only shows the icon on phones"

  defp locale_select(assigns) do
    ~H"""
    <.form for={%{}} id="locale-form" action={~p"/locale"} method="put">
      <.select
        id="locale-select"
        name="locale"
        options={KairosWeb.Locale.options()}
        value={KairosWeb.Locale.current()}
        align="end"
        compact={@compact}
        aria-label={gettext("Language")}
        data-submit-on-change
        class={[
          "flex h-10 items-center gap-2 rounded-lg border border-line bg-surface px-2.5 text-sm font-medium hover:bg-line",
          @compact &&
            "max-md:w-10 max-md:justify-center max-md:border-transparent max-md:bg-transparent"
        ]}
      >
        <:icon>
          <Lucideicons.globe class="size-4 shrink-0 text-muted" aria-hidden="true" />
        </:icon>
      </.select>
    </.form>
    """
  end
end
