defmodule KairosWeb.WorkspaceLive.Show do
  @moduledoc """
  Projects of a workspace that the account can see, filtered by status, and the
  form to create one above them.
  """
  use KairosWeb, :live_view

  import KairosWeb.ProjectComponents

  alias Kairos.Accounts.Account
  alias Kairos.{Projects, Workspaces}
  alias Kairos.Projects.Project

  @impl true
  def mount(%{"uuid" => uuid}, _session, socket) do
    account = socket.assigns.current_scope.account
    workspace = Workspaces.get_workspace!(account, uuid)

    {:ok,
     assign(socket,
       page_title: workspace.name,
       workspace: workspace,
       can_create?: Projects.can_create_project?(account, workspace),
       status: :unset,
       form: nil
     )}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    {:noreply,
     socket
     |> filter(parse_status(params["status"]))
     |> apply_action(socket.assigns.live_action)}
  end

  defp parse_status(status) do
    Enum.find(Project.statuses(), &(to_string(&1) == status))
  end

  # Only reloads the projects when the filter changes, not when the form opens.
  defp filter(%{assigns: %{status: status}} = socket, status), do: socket

  defp filter(socket, status) do
    %{current_scope: scope, workspace: workspace} = socket.assigns
    projects = Projects.list_projects(scope.account, workspace, status)

    socket
    |> assign(status: status)
    |> stream(:projects, projects, reset: true)
  end

  defp apply_action(socket, :show), do: assign(socket, form: nil)

  defp apply_action(%{assigns: %{can_create?: false}} = socket, :new_project), do: refuse(socket)

  # A form that is already open keeps what was typed in it.
  defp apply_action(socket, :new_project) do
    assign(socket, form: socket.assigns.form || to_form(Projects.change_new_project()))
  end

  @impl true
  def handle_event("validate", %{"project" => params}, socket) do
    changeset = Projects.change_new_project(params)
    {:noreply, assign(socket, form: to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"project" => params}, socket) do
    %{current_scope: scope, workspace: workspace, status: status} = socket.assigns

    case Projects.create_project(scope.account, workspace, params) do
      {:ok, project} ->
        {:noreply,
         socket
         |> insert_if_shown(project)
         |> put_flash(:info, gettext("Project created."))
         |> push_patch(to: list_path(workspace, status))}

      {:error, :unauthorized} ->
        {:noreply, refuse(socket)}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  # A project hidden by the status filter stays out of the list.
  defp insert_if_shown(socket, project) do
    if socket.assigns.status in [nil, project.status],
      do: stream_insert(socket, :projects, project),
      else: socket
  end

  defp refuse(socket) do
    socket
    |> put_flash(:error, gettext("You are not allowed to create projects in this workspace."))
    |> push_navigate(to: list_path(socket.assigns.workspace, socket.assigns.status))
  end

  defp list_path(workspace, nil), do: ~p"/workspaces/#{workspace.uuid}"
  defp list_path(workspace, status), do: ~p"/workspaces/#{workspace.uuid}?#{[status: status]}"

  defp new_project_path(workspace, nil), do: ~p"/workspaces/#{workspace.uuid}/projects/new"

  defp new_project_path(workspace, status) do
    ~p"/workspaces/#{workspace.uuid}/projects/new?#{[status: status]}"
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app_shell
      flash={@flash}
      current_scope={@current_scope}
      notifications={@notifications}
      active={:projects}
    >
      <nav aria-label={gettext("Breadcrumb")} class="text-sm text-muted">
        <ol class="flex flex-wrap items-center gap-1.5">
          <li class="min-w-0 break-words">
            <.link
              id="breadcrumb-workspace"
              navigate={~p"/workspaces"}
              class="underline underline-offset-2 transition-colors hover:text-ink"
            >
              {@workspace.name}
            </.link>
          </li>
          <li aria-hidden="true">/</li>
          <li aria-current="page" class="font-semibold text-green-ink">{gettext("Projects")}</li>
        </ol>
      </nav>

      <div class="mt-4 flex flex-wrap items-center justify-between gap-3">
        <h1 class="font-display text-[1.75rem] leading-9 font-bold tracking-tight">
          {gettext("Projects")}
        </h1>
        <.button
          :if={@can_create?}
          id="new-project"
          patch={new_project_path(@workspace, @status)}
          variant="primary"
          class="px-4"
        >
          <Lucideicons.plus class="size-4" aria-hidden="true" />
          {gettext("New project")}
        </.button>
      </div>

      <.project_form
        :if={@form}
        form={@form}
        cancel_path={list_path(@workspace, @status)}
        submit_label={gettext("Create")}
        class="mt-5"
      />

      <nav
        id="status-filters"
        aria-label={gettext("Filter by status")}
        class="mt-5 -mb-1 flex gap-2 overflow-x-auto pb-1"
      >
        <.link
          :for={status <- [nil | Project.statuses()]}
          id={"status-filter-#{status || "all"}"}
          patch={list_path(@workspace, status)}
          aria-current={@status == status && "page"}
          class={[
            "inline-flex min-h-9 shrink-0 items-center rounded-lg border px-3 text-sm font-medium transition-colors",
            if(@status == status,
              do: "border-brand bg-green-soft text-green-ink",
              else: "border-line bg-surface text-muted hover:bg-line hover:text-ink"
            )
          ]}
        >
          {if status, do: status_label(status), else: gettext("All")}
        </.link>
      </nav>

      <div id="projects" phx-update="stream" class="mt-4 flex flex-col gap-3">
        <p
          id="projects-empty"
          class="hidden rounded-xl border border-dashed border-line p-8 text-center text-muted only:block"
        >
          {gettext("No projects to show.")}
        </p>
        <.project_row
          :for={{id, project} <- @streams.projects}
          id={id}
          project={project}
          account={@current_scope.account}
        />
      </div>
    </Layouts.app_shell>
    """
  end

  attr :id, :string, required: true
  attr :project, Project, required: true
  attr :account, Account, required: true, doc: "the account looking at the page"

  defp project_row(assigns) do
    ~H"""
    <.link
      id={@id}
      navigate={~p"/projects/#{@project.uuid}"}
      class="grid gap-3 rounded-xl border border-line bg-surface p-4 transition-colors hover:border-field-line md:grid-cols-[minmax(0,1fr)_8.5rem_8.5rem_minmax(0,12rem)] md:items-center md:gap-6"
    >
      <div class="min-w-0">
        <h2 class="font-semibold break-words">{@project.name}</h2>
        <p class="truncate text-[0.8125rem] text-muted">{manager_label(@project.owner, @account)}</p>
      </div>

      <div class="flex flex-wrap gap-x-5 gap-y-2 md:contents">
        <.status status={@project.status} />
        <span class="inline-flex items-center gap-1.5 text-[0.8125rem] whitespace-nowrap text-muted">
          <%= if @project.deadline do %>
            <Lucideicons.calendar class="size-4" aria-hidden="true" />
            <span class="sr-only">{gettext("Deadline")}</span>
            {KairosWeb.Dates.short(@project.deadline)}
          <% else %>
            <Lucideicons.repeat class="size-4" aria-hidden="true" />
            {gettext("Continuous")}
          <% end %>
        </span>
      </div>

      <.task_progress
        completed={@project.completed_task_count}
        total={@project.task_count}
        class="min-w-0"
      />
    </.link>
    """
  end

  defp manager_label(%Account{id: id}, %Account{id: id}), do: gettext("Managed by you")

  defp manager_label(owner, _account) do
    gettext("Managed by %{name}", name: Account.display_name(owner))
  end
end
