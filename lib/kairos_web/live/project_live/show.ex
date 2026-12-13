defmodule KairosWeb.ProjectLive.Show do
  @moduledoc """
  A project: its dashboard and its task board, with forms over them to invite a
  member, edit the project and create a task.

  Open pages reload when the project or its tasks change, through
  `Kairos.Projects.subscribe/1`.
  """
  use KairosWeb, :live_view

  import KairosWeb.ProjectComponents

  alias Kairos.Accounts.Account
  alias Kairos.{Projects, Tasks}
  alias Kairos.Tasks.Task
  alias KairosWeb.Dates

  @periods [7, 30, 90]
  @shown_members 5

  @impl true
  def mount(%{"uuid" => uuid}, _session, socket) do
    account = socket.assigns.current_scope.account
    project = Projects.get_project!(account, uuid)
    if connected?(socket), do: Projects.subscribe(project)

    socket =
      Enum.reduce(Task.statuses(), socket, fn status, socket ->
        stream_configure(socket, column(status), dom_id: &"tasks-#{&1.id}")
      end)

    {:ok,
     socket
     |> stream_configure(:per_member,
       dom_id: fn {member, _count} -> "completed-by-#{member.id}" end
     )
     |> assign(
       page_title: project.name,
       project: project,
       can_manage?: Projects.can_manage_project?(account, project),
       period: 30,
       filters: %{priority: nil, assignee: nil},
       form: nil,
       form_action: nil,
       assignees: []
     )}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    action = socket.assigns.live_action
    tab = if action in [:tasks, :new_task], do: :tasks, else: :dashboard

    {:noreply,
     socket
     |> assign(tab: tab, today: Date.utc_today())
     |> assign(filters: parse_filters(params, socket.assigns.project))
     |> load()
     |> apply_action(action)}
  end

  defp parse_filters(params, project) do
    assignee =
      case params["assignee"] do
        "unassigned" ->
          :unassigned

        uuid ->
          Enum.find_value(project.members, &(&1.account.uuid == uuid && &1.account))
      end

    %{
      priority: Enum.find(Task.priorities(), &(to_string(&1) == params["priority"])),
      assignee: assignee
    }
  end

  # Loads what the current tab shows.
  defp load(%{assigns: %{tab: :dashboard, project: project, today: today}} = socket) do
    counts = Tasks.count_by_status(project)
    since = DateTime.add(DateTime.utc_now(:second), -socket.assigns.period, :day)
    per_member = Tasks.count_completed_per_member(project, since)

    socket
    |> assign(counts: counts, total: counts |> Map.values() |> Enum.sum())
    |> assign(per_member_max: per_member |> Enum.map(&elem(&1, 1)) |> Enum.max(fn -> 0 end))
    |> stream(:overdue, Tasks.list_overdue(project, today), reset: true)
    |> stream(:due_soon, Tasks.list_due_soon(project, today), reset: true)
    |> stream(:per_member, per_member, reset: true)
  end

  defp load(%{assigns: %{tab: :tasks, project: project, filters: filters}} = socket) do
    tasks = Tasks.list_tasks(project, filter_ids(filters)) |> Enum.group_by(& &1.status)

    Enum.reduce(Task.statuses(), socket, fn status, socket ->
      stream(socket, column(status), Map.get(tasks, status, []), reset: true)
    end)
    |> assign(column_counts: Map.new(Task.statuses(), &{&1, length(Map.get(tasks, &1, []))}))
  end

  defp filter_ids(%{priority: priority, assignee: assignee}) do
    %{
      priority: priority,
      assignee: if(match?(%Account{}, assignee), do: assignee.id, else: assignee)
    }
  end

  defp column(:to_do), do: :to_do_tasks
  defp column(:in_progress), do: :in_progress_tasks
  defp column(:on_hold), do: :on_hold_tasks
  defp column(:completed), do: :completed_tasks

  defp apply_action(socket, action) when action in [:dashboard, :tasks] do
    assign(socket, form: nil, form_action: nil)
  end

  defp apply_action(%{assigns: %{can_manage?: false}} = socket, action)
       when action in [:invite, :edit],
       do: refuse(socket)

  # A form that is already open keeps what was typed in it.
  defp apply_action(%{assigns: %{form_action: action}} = socket, action), do: socket

  defp apply_action(socket, action) do
    form =
      case action do
        :invite -> to_form(Projects.change_invitation(), as: :invitation)
        :edit -> to_form(Projects.change_project(socket.assigns.project))
        :new_task -> to_form(Tasks.change_task())
      end

    socket
    |> assign(form: form, form_action: action)
    |> assign(assignees: Tasks.list_assignees(socket.assigns.project))
  end

  @impl true
  def handle_event("validate-invitation", %{"invitation" => params}, socket) do
    form = to_form(Projects.change_invitation(params), as: :invitation, action: :validate)
    {:noreply, assign(socket, form: form)}
  end

  def handle_event("invite", %{"invitation" => params}, socket) do
    %{current_scope: scope, project: project} = socket.assigns

    case Projects.invite_member(scope.account, project, params) do
      {:ok, invitee} ->
        {:noreply,
         socket
         |> put_flash(
           :info,
           gettext("%{name} was added to the project.", name: Account.display_name(invitee))
         )
         |> reload_project()
         |> push_patch(to: dashboard_path(project))}

      {:error, :unauthorized} ->
        {:noreply, refuse(socket)}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset, as: :invitation))}
    end
  end

  # The project form of KairosWeb.ProjectComponents sends validate and save.
  def handle_event("validate", %{"project" => params}, socket) do
    changeset = Projects.change_project(socket.assigns.project, params)
    {:noreply, assign(socket, form: to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"project" => params}, socket) do
    %{current_scope: scope, project: project} = socket.assigns

    case Projects.update_project(scope.account, project, params) do
      {:ok, _project} ->
        {:noreply,
         socket
         |> put_flash(:info, gettext("Project updated."))
         |> reload_project()
         |> push_patch(to: dashboard_path(project))}

      {:error, :unauthorized} ->
        {:noreply, refuse(socket)}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  def handle_event("validate-task", %{"task" => params}, socket) do
    {:noreply, assign(socket, form: to_form(Tasks.change_task(params), action: :validate))}
  end

  def handle_event("save-task", %{"task" => params}, socket) do
    %{current_scope: scope, project: project, filters: filters} = socket.assigns

    case Tasks.create_task(scope.account, project, params) do
      {:ok, _task} ->
        {:noreply,
         socket
         |> put_flash(:info, gettext("Task created."))
         |> push_patch(to: tasks_path(project, filters))}

      {:error, :unauthorized} ->
        {:noreply, push_navigate(socket, to: ~p"/workspaces")}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  def handle_event("move-task", %{"id" => uuid, "status" => status}, socket) do
    %{current_scope: scope, project: project} = socket.assigns

    case Tasks.move_task(scope.account, project, uuid, status) do
      {:ok, _task} ->
        {:noreply, load(socket)}

      {:error, _reason} ->
        {:noreply,
         socket
         |> put_flash(
           :error,
           gettext("The task could not be moved. The board shows it as it is now.")
         )
         |> load()}
    end
  end

  def handle_event("filter", params, socket) do
    %{project: project} = socket.assigns
    filters = parse_filters(params, project)
    {:noreply, push_patch(socket, to: tasks_path(project, filters))}
  end

  def handle_event("period", %{"period" => period}, socket) do
    period = Enum.find(@periods, 30, &(to_string(&1) == period))
    {:noreply, socket |> assign(period: period) |> load()}
  end

  @impl true
  def handle_info({Projects, :changed}, socket) do
    {:noreply, socket |> reload_project() |> load()}
  end

  defp reload_project(socket) do
    %{current_scope: scope, project: project} = socket.assigns
    project = Projects.get_project!(scope.account, project.uuid)

    assign(socket,
      project: project,
      page_title: project.name,
      can_manage?: Projects.can_manage_project?(scope.account, project)
    )
  end

  defp refuse(socket) do
    socket
    |> put_flash(:error, gettext("Only the project manager can do this."))
    |> push_navigate(to: dashboard_path(socket.assigns.project))
  end

  defp dashboard_path(project), do: ~p"/projects/#{project.uuid}"

  defp tasks_path(project, filters) do
    case filter_query(filters) do
      [] -> ~p"/projects/#{project.uuid}/tasks"
      query -> ~p"/projects/#{project.uuid}/tasks?#{query}"
    end
  end

  defp new_task_path(project, filters) do
    case filter_query(filters) do
      [] -> ~p"/projects/#{project.uuid}/tasks/new"
      query -> ~p"/projects/#{project.uuid}/tasks/new?#{query}"
    end
  end

  defp filter_query(%{priority: priority, assignee: assignee}) do
    assignee =
      case assignee do
        %Account{uuid: uuid} -> uuid
        other -> other
      end

    Enum.reject([priority: priority, assignee: assignee], &is_nil(elem(&1, 1)))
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
            <.link navigate={~p"/workspaces"} class={breadcrumb_link()}>
              {@project.workspace.name}
            </.link>
          </li>
          <li aria-hidden="true">/</li>
          <li>
            <.link
              id="breadcrumb-projects"
              navigate={~p"/workspaces/#{@project.workspace.uuid}"}
              class={breadcrumb_link()}
            >
              {gettext("Projects")}
            </.link>
          </li>
          <li aria-hidden="true">/</li>
          <li class="min-w-0 break-words">
            <.link id="breadcrumb-project" patch={dashboard_path(@project)} class={breadcrumb_link()}>
              {@project.name}
            </.link>
          </li>
          <li aria-hidden="true">/</li>
          <li aria-current="page" class="font-semibold text-green-ink">{tab_label(@tab)}</li>
        </ol>
      </nav>

      <div class="mt-4 flex flex-wrap items-center justify-between gap-x-6 gap-y-3">
        <div class="flex min-w-0 flex-wrap items-center gap-x-3 gap-y-1">
          <h1 class="font-display text-[1.75rem] leading-9 font-bold tracking-tight break-words">
            {@project.name}
          </h1>
          <.status id="project-status" status={@project.status} />
        </div>

        <div class="flex flex-wrap items-center gap-2">
          <.member_list members={Enum.map(@project.members, & &1.account)} />
          <.button :if={@can_manage?} id="invite-member" patch={~p"/projects/#{@project.uuid}/invite"}>
            <Lucideicons.user_plus class="size-4" aria-hidden="true" />
            {gettext("Invite member")}
          </.button>
          <.button :if={@can_manage?} id="edit-project" patch={~p"/projects/#{@project.uuid}/edit"}>
            <Lucideicons.pencil class="size-4" aria-hidden="true" />
            {gettext("Edit project")}
          </.button>
        </div>
      </div>

      <.invite_form
        :if={@form_action == :invite}
        form={@form}
        cancel_path={dashboard_path(@project)}
      />
      <.project_form
        :if={@form_action == :edit}
        form={@form}
        cancel_path={dashboard_path(@project)}
        submit_label={gettext("Save")}
        class="mt-5"
      />

      <nav aria-label={gettext("Project sections")} class="mt-6 flex gap-6 border-b border-line">
        <.link
          id="tab-dashboard"
          patch={dashboard_path(@project)}
          aria-current={@tab == :dashboard && "page"}
          class={tab_class(@tab == :dashboard)}
        >
          {tab_label(:dashboard)}
        </.link>
        <.link
          id="tab-tasks"
          patch={tasks_path(@project, @filters)}
          aria-current={@tab == :tasks && "page"}
          class={tab_class(@tab == :tasks)}
        >
          {tab_label(:tasks)}
        </.link>
      </nav>

      <.dashboard
        :if={@tab == :dashboard}
        project={@project}
        today={@today}
        counts={@counts}
        total={@total}
        overdue={@streams.overdue}
        due_soon={@streams.due_soon}
        per_member={@streams.per_member}
        per_member_max={@per_member_max}
        period={@period}
      />

      <.board
        :if={@tab == :tasks}
        project={@project}
        today={@today}
        filters={@filters}
        streams={@streams}
        column_counts={@column_counts}
        form={@form_action == :new_task && @form}
        assignees={@assignees}
      />
    </Layouts.app_shell>
    """
  end

  defp breadcrumb_link, do: "underline underline-offset-2 transition-colors hover:text-ink"

  defp tab_label(:dashboard), do: gettext("Dashboard")
  defp tab_label(:tasks), do: gettext("Tasks")

  defp tab_class(active?) do
    [
      "-mb-px border-b-2 pb-2.5 text-sm font-medium transition-colors",
      if(active?,
        do: "border-brand text-ink",
        else: "border-transparent text-muted hover:text-ink"
      )
    ]
  end

  attr :members, :list, required: true

  defp member_list(assigns) do
    assigns =
      assign(assigns,
        shown: Enum.take(assigns.members, @shown_members),
        hidden: max(length(assigns.members) - @shown_members, 0)
      )

    ~H"""
    <ul id="project-members" aria-label={gettext("Members")} class="mr-2 flex -space-x-1">
      <li :for={member <- @shown} id={"member-#{member.uuid}"}>
        <.avatar
          name={Account.display_name(member)}
          class="size-7 text-[0.625rem] ring-2 ring-canvas"
        />
      </li>
      <li :if={@hidden > 0}>
        <span class="grid size-7 place-items-center rounded-full bg-line text-[0.625rem] font-bold text-muted ring-2 ring-canvas">
          +{@hidden}
        </span>
      </li>
    </ul>
    """
  end

  attr :form, Phoenix.HTML.Form, required: true
  attr :cancel_path, :string, required: true

  defp invite_form(assigns) do
    ~H"""
    <.form
      for={@form}
      id="invite-form"
      phx-change="validate-invitation"
      phx-submit="invite"
      class="mt-5 rounded-xl border border-line bg-surface p-5"
    >
      <div class="flex flex-col gap-3 sm:flex-row sm:items-start">
        <div class="sm:w-80">
          <.input
            field={@form[:username]}
            label={gettext("Username")}
            autocomplete="off"
            required
            phx-mounted={JS.focus()}
          />
        </div>
        <div class="flex gap-2 sm:mt-6.5">
          <.button id="invite-submit" type="submit" variant="primary" class="h-11 px-4">
            {gettext("Invite")}
          </.button>
          <.button id="invite-cancel" patch={@cancel_path} class="h-11 px-3.5">
            {gettext("Cancel")}
          </.button>
        </div>
      </div>
      <p class="mt-2 text-sm text-muted">{gettext("The person is added right away.")}</p>
    </.form>
    """
  end

  attr :project, :map, required: true
  attr :today, Date, required: true
  attr :counts, :map, required: true
  attr :total, :integer, required: true
  attr :overdue, :any, required: true
  attr :due_soon, :any, required: true
  attr :per_member, :any, required: true
  attr :per_member_max, :integer, required: true
  attr :period, :integer, required: true

  defp dashboard(assigns) do
    ~H"""
    <section id="dashboard" class="mt-7">
      <div class="flex flex-wrap items-end justify-between gap-x-6 gap-y-2">
        <p
          id="tasks-completed"
          class="font-display text-4xl leading-tight font-bold tracking-tight md:text-5xl"
        >
          {ngettext(
            "%{completed} of %{count} task completed",
            "%{completed} of %{count} tasks completed",
            @total,
            completed: @counts.completed
          )}
        </p>
        <p :if={@project.deadline} id="project-deadline" class="pb-1.5 text-sm text-muted">
          {deadline_text(@project.deadline, @today)}
        </p>
      </div>

      <div class="mt-5 flex h-2.5 gap-1" aria-hidden="true">
        <div :if={@total == 0} class="flex-1 rounded-full bg-line" />
        <div
          :for={status <- Task.statuses()}
          :if={@counts[status] > 0}
          class={["basis-0 rounded-full", bar_class(status)]}
          style={"flex-grow: #{@counts[status]}"}
        />
      </div>

      <dl class="mt-4 grid grid-cols-2 gap-4 md:grid-cols-4">
        <div :for={status <- Task.statuses()} id={"count-#{status}"} class="flex flex-col-reverse">
          <dt><.status status={status} /></dt>
          <dd class="text-2xl font-semibold">{@counts[status]}</dd>
        </div>
      </dl>

      <div class="mt-7 grid gap-4 lg:grid-cols-3">
        <.dashboard_card id="overdue-card" title={gettext("Overdue")}>
          <.task_lines id="overdue" tasks={@overdue} overdue empty={gettext("Nothing is overdue.")} />
        </.dashboard_card>

        <.dashboard_card id="due-soon-card" title={gettext("Due in the next 7 days")}>
          <.task_lines
            id="due-soon"
            tasks={@due_soon}
            empty={gettext("Nothing is due in the next 7 days.")}
          />
        </.dashboard_card>

        <.dashboard_card id="per-member-card" title={gettext("Completed per person")}>
          <:action>
            <.form for={%{}} id="period-form" phx-change="period">
              <.select
                id="period"
                name="period"
                value={@period}
                align="end"
                aria-label={gettext("Period")}
                options={[
                  {gettext("Last 7 days"), 7},
                  {gettext("Last 30 days"), 30},
                  {gettext("Last 90 days"), 90}
                ]}
                class="flex h-9 items-center gap-2 rounded-lg border border-field-line bg-surface px-2.5 text-[0.8125rem] whitespace-nowrap"
              />
            </.form>
          </:action>
          <ul id="per-member" phx-update="stream" class="flex flex-col gap-3">
            <li :for={{id, {member, count}} <- @per_member} id={id}>
              <div class="flex justify-between gap-3 text-[0.8125rem]">
                <span class="min-w-0 truncate">{Account.display_name(member)}</span>
                <span class="font-semibold">{count}</span>
              </div>
              <div class="mt-1.5 h-1.5 overflow-hidden rounded-full bg-line" aria-hidden="true">
                <div
                  class="h-full rounded-full bg-bar-done"
                  style={"width: #{share(count, @per_member_max)}%"}
                />
              </div>
            </li>
          </ul>
        </.dashboard_card>
      </div>
    </section>
    """
  end

  defp deadline_text(deadline, today) do
    date = Dates.short(deadline, today)

    case Date.diff(deadline, today) do
      0 ->
        gettext("Deadline %{date}, today", date: date)

      days when days > 0 ->
        ngettext(
          "Deadline %{date}, %{count} day left",
          "Deadline %{date}, %{count} days left",
          days,
          date: date
        )

      days ->
        ngettext(
          "Deadline %{date}, %{count} day late",
          "Deadline %{date}, %{count} days late",
          -days,
          date: date
        )
    end
  end

  # Written in full, because Tailwind only generates the classes it finds.
  defp bar_class(:to_do), do: "bg-bar-todo"
  defp bar_class(:in_progress), do: "bg-bar-progress"
  defp bar_class(:on_hold), do: "bg-workspace-violet"
  defp bar_class(:completed), do: "bg-bar-done"

  defp share(_count, 0), do: 0
  defp share(count, max), do: round(count * 100 / max)

  attr :id, :string, required: true
  attr :title, :string, required: true
  slot :action
  slot :inner_block, required: true

  defp dashboard_card(assigns) do
    ~H"""
    <section
      id={@id}
      aria-labelledby={"#{@id}-title"}
      class="flex min-w-0 flex-col rounded-xl border border-line bg-surface p-4"
    >
      <div class="flex min-h-9 items-center justify-between gap-3 border-b border-line pb-3">
        <h2 id={"#{@id}-title"} class="font-semibold">{@title}</h2>
        {render_slot(@action)}
      </div>
      <div class="pt-3">{render_slot(@inner_block)}</div>
    </section>
    """
  end

  attr :id, :string, required: true
  attr :tasks, :any, required: true
  attr :overdue, :boolean, default: false
  attr :empty, :string, required: true

  defp task_lines(assigns) do
    ~H"""
    <ul id={@id} phx-update="stream">
      <li id={"#{@id}-empty"} class="hidden py-2 text-sm text-muted only:block">{@empty}</li>
      <li
        :for={{id, task} <- @tasks}
        id={id}
        class="flex gap-3 border-t border-line py-3 first:border-t-0 first:pt-0"
      >
        <.priority_icon priority={task.priority} class="mt-1 size-3.5 shrink-0" />
        <div class="min-w-0 flex-1">
          <p class="text-sm break-words">{task.name}</p>
          <p class="text-xs text-muted">
            {priority_text(task.priority)}, {assignee_name(task.assignee)}
          </p>
        </div>
        <span class={[
          "text-xs whitespace-nowrap",
          if(@overdue, do: "text-danger", else: "text-muted")
        ]}>
          {Dates.short(task.deadline)}
        </span>
      </li>
    </ul>
    """
  end

  defp priority_text(:high), do: gettext("High priority")
  defp priority_text(:medium), do: gettext("Medium priority")
  defp priority_text(:low), do: gettext("Low priority")

  defp assignee_name(nil), do: gettext("Unassigned")
  defp assignee_name(account), do: Account.display_name(account)

  attr :project, :map, required: true
  attr :today, Date, required: true
  attr :filters, :map, required: true
  attr :streams, :any, required: true
  attr :column_counts, :map, required: true
  attr :form, :any, required: true
  attr :assignees, :list, required: true

  defp board(assigns) do
    ~H"""
    <section id="board" class="mt-5">
      <div class="flex flex-wrap items-center justify-between gap-3">
        <.form for={%{}} id="task-filters" phx-change="filter" class="flex flex-wrap gap-2">
          <.select
            id="filter-priority"
            name="priority"
            value={@filters.priority}
            aria-label={gettext("Priority")}
            options={[
              {gettext("All priorities"), ""} | Enum.map(Task.priorities(), &{priority_label(&1), &1})
            ]}
            class="flex h-10 min-w-40 items-center gap-2 rounded-lg border border-field-line bg-surface px-3 text-sm"
          />
          <.select
            id="filter-assignee"
            name="assignee"
            value={assignee_value(@filters.assignee)}
            aria-label={gettext("Assignee")}
            options={[
              {gettext("Everyone"), ""},
              {gettext("Unassigned"), "unassigned"}
              | Enum.map(@project.members, &{Account.display_name(&1.account), &1.account.uuid})
            ]}
            class="flex h-10 min-w-40 items-center gap-2 rounded-lg border border-field-line bg-surface px-3 text-sm"
          />
        </.form>
        <.button
          id="new-task"
          patch={new_task_path(@project, @filters)}
          variant="primary"
          class="px-4"
        >
          <Lucideicons.plus class="size-4" aria-hidden="true" />
          {gettext("New task")}
        </.button>
      </div>

      <.task_form
        :if={@form}
        form={@form}
        assignees={@assignees}
        cancel_path={tasks_path(@project, @filters)}
      />

      <div
        id="task-board"
        phx-hook="TaskBoard"
        class="mt-5 grid items-start gap-4 md:grid-cols-2 xl:grid-cols-4"
      >
        <section
          :for={status <- Task.statuses()}
          id={"column-#{status}"}
          data-column={status}
          aria-labelledby={"column-#{status}-title"}
          class="rounded-xl p-1.5 transition-colors data-drop-target:bg-line"
        >
          <h2
            id={"column-#{status}-title"}
            class="flex items-center justify-between gap-2 px-1.5 pt-1 pb-3 text-sm font-semibold"
          >
            <span class="flex items-center gap-2">
              <.status_icon status={status} class={["size-4", status_icon_class(status)]} />
              {status_label(status)}
            </span>
            <span class="font-normal text-muted">{@column_counts[status]}</span>
          </h2>
          <ul id={"tasks-#{status}"} phx-update="stream" class="flex min-h-16 flex-col gap-2">
            <li
              id={"tasks-#{status}-empty"}
              class="hidden rounded-xl border border-dashed border-line p-4 text-center text-xs text-muted only:block"
            >
              {gettext("No tasks")}
            </li>
            <.task_card
              :for={{id, task} <- @streams[column(status)]}
              id={id}
              task={task}
              today={@today}
            />
          </ul>
        </section>
      </div>
    </section>
    """
  end

  defp assignee_value(%Account{uuid: uuid}), do: uuid
  defp assignee_value(other), do: other

  defp status_icon_class(:to_do), do: "text-workspace-slate"
  defp status_icon_class(:in_progress), do: "text-workspace-blue"
  defp status_icon_class(:on_hold), do: "text-workspace-amber"
  defp status_icon_class(:completed), do: "text-workspace-green"

  attr :id, :string, required: true
  attr :task, Task, required: true
  attr :today, Date, required: true

  defp task_card(assigns) do
    assigns =
      assign(assigns,
        overdue?:
          assigns.task.deadline && assigns.task.status != :completed &&
            Date.before?(assigns.task.deadline, assigns.today),
        menu: "#{assigns.id}-menu"
      )

    ~H"""
    <li
      id={@id}
      data-task={@task.uuid}
      data-status={@task.status}
      draggable="true"
      class="cursor-grab rounded-xl border border-line bg-surface p-3 shadow-xs active:cursor-grabbing"
    >
      <div class="flex items-start justify-between gap-2">
        <p class="min-w-0 text-sm font-semibold break-words">{@task.name}</p>
        <div class="relative -mt-0.5 -mr-1 shrink-0" phx-click-away={JS.hide(to: "##{@menu}")}>
          <button
            id={"#{@id}-move"}
            type="button"
            aria-label={gettext("Move the task")}
            aria-haspopup="menu"
            aria-controls={@menu}
            phx-click={JS.toggle(to: "##{@menu}")}
            class="grid size-7 cursor-pointer place-items-center rounded-md text-muted transition-colors hover:bg-line hover:text-ink"
          >
            <Lucideicons.grip_vertical class="size-4" aria-hidden="true" />
          </button>
          <div
            id={@menu}
            role="menu"
            aria-label={gettext("Move to")}
            phx-window-keydown={JS.hide(to: "##{@menu}")}
            phx-key="Escape"
            class="absolute top-full right-0 z-10 mt-1 hidden w-44 rounded-lg border border-line bg-surface p-1 shadow-md"
          >
            <p class="px-2 py-1.5 text-xs text-muted">{gettext("Move to")}</p>
            <button
              :for={status <- Task.statuses() -- [@task.status]}
              id={"#{@id}-move-#{status}"}
              type="button"
              role="menuitem"
              phx-click={
                JS.push("move-task", value: %{id: @task.uuid, status: status})
                |> JS.hide(to: "##{@menu}")
              }
              class="flex min-h-9 w-full cursor-pointer items-center rounded-md px-2 hover:bg-line"
            >
              <.status status={status} />
            </button>
          </div>
        </div>
      </div>
      <div class="mt-2.5 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-muted">
        <.priority priority={@task.priority} />
        <span :if={@task.deadline} class={@overdue? && "text-danger"}>
          <%= if @overdue? do %>
            {gettext("Overdue, %{date}", date: Dates.short(@task.deadline, @today))}
          <% else %>
            {Dates.short(@task.deadline, @today)}
          <% end %>
        </span>
        <.avatar
          name={@task.assignee && Account.display_name(@task.assignee)}
          class="ml-auto size-6 text-[0.5625rem]"
          aria-label={assignee_name(@task.assignee)}
        />
      </div>
    </li>
    """
  end

  attr :form, Phoenix.HTML.Form, required: true
  attr :assignees, :list, required: true
  attr :cancel_path, :string, required: true

  defp task_form(assigns) do
    ~H"""
    <.form
      for={@form}
      id="task-form"
      phx-change="validate-task"
      phx-submit="save-task"
      class="mt-5 grid gap-4 rounded-xl border border-line bg-surface p-5 md:grid-cols-2"
    >
      <div class="md:col-span-2">
        <.input
          field={@form[:name]}
          label={gettext("Name")}
          maxlength={Task.name_max_length()}
          autocomplete="off"
          required
          phx-mounted={JS.focus()}
        />
      </div>
      <div class="md:col-span-2">
        <.input field={@form[:description]} type="textarea" label={gettext("Description")} rows="3" />
      </div>
      <.input
        field={@form[:priority]}
        type="select"
        label={gettext("Priority")}
        options={Enum.map(Task.priorities(), &{priority_label(&1), &1})}
      />
      <.input
        field={@form[:status]}
        type="select"
        label={gettext("Status")}
        options={Enum.map(Task.statuses(), &{status_label(&1), &1})}
      />
      <.input
        field={@form[:assignee_id]}
        type="select"
        label={gettext("Assignee")}
        prompt={gettext("Nobody")}
        options={Enum.map(@assignees, &{Account.display_name(&1), &1.id})}
      />
      <.input field={@form[:deadline]} type="date" label={gettext("Deadline")} />

      <div class="flex justify-end gap-2 md:col-span-2">
        <.button id="task-cancel" patch={@cancel_path} class="h-11 px-3.5">
          {gettext("Cancel")}
        </.button>
        <.button id="task-submit" type="submit" variant="primary" class="h-11 px-4">
          {gettext("Create")}
        </.button>
      </div>
    </.form>
    """
  end
end
