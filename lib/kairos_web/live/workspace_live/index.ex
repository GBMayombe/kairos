defmodule KairosWeb.WorkspaceLive.Index do
  @moduledoc """
  Workspaces the account can see, and the form to create one above them. Each
  workspace opens its projects.
  """
  use KairosWeb, :live_view

  alias Kairos.Accounts.Account
  alias Kairos.Workspaces
  alias Kairos.Workspaces.Workspace

  @impl true
  def mount(_params, _session, socket) do
    account = socket.assigns.current_scope.account

    {:ok,
     socket
     |> assign(
       page_title: gettext("Workspaces"),
       can_create?: Workspaces.can_create_workspace?(account),
       form: nil
     )
     |> stream(:workspaces, Workspaces.list_workspaces(account))}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action)}
  end

  defp apply_action(socket, :index), do: assign(socket, form: nil)

  defp apply_action(%{assigns: %{can_create?: false}} = socket, :new), do: refuse(socket)

  # A form that is already open keeps what was typed in it.
  defp apply_action(socket, :new) do
    assign(socket,
      form: socket.assigns.form || to_form(Workspaces.change_workspace(%Workspace{}))
    )
  end

  @impl true
  def handle_event("validate", %{"workspace" => params}, socket) do
    changeset = Workspaces.change_workspace(%Workspace{}, params)
    {:noreply, assign(socket, form: to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"workspace" => params}, socket) do
    case Workspaces.create_workspace(socket.assigns.current_scope.account, params) do
      {:ok, workspace} ->
        {:noreply,
         socket
         |> stream_insert(:workspaces, workspace)
         |> put_flash(:info, gettext("Workspace created."))
         |> push_patch(to: ~p"/workspaces")}

      {:error, :unauthorized} ->
        {:noreply, refuse(socket)}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp refuse(socket) do
    socket
    |> put_flash(:error, gettext("You are not allowed to create workspaces."))
    |> push_navigate(to: ~p"/workspaces")
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app_shell
      flash={@flash}
      current_scope={@current_scope}
      notifications={@notifications}
      active={:workspaces}
    >
      <p class="text-sm font-semibold text-green-ink">{gettext("Workspaces")}</p>

      <div class="mt-4 flex flex-wrap items-center justify-between gap-3">
        <h1 class="font-display text-[1.75rem] leading-9 font-bold tracking-tight">
          {gettext("Workspaces")}
        </h1>
        <.button
          :if={@can_create?}
          id="new-workspace"
          patch={~p"/workspaces/new"}
          variant="primary"
          class="px-4"
        >
          <Lucideicons.plus class="size-4" aria-hidden="true" />
          {gettext("New workspace")}
        </.button>
      </div>

      <.workspace_form :if={@form} form={@form} />

      <div
        id="workspaces"
        phx-update="stream"
        class="mt-5 grid gap-4 md:grid-cols-2 lg:grid-cols-3"
      >
        <p
          id="workspaces-empty"
          class="col-span-full hidden rounded-xl border border-dashed border-line p-8 text-center text-muted only:block"
        >
          {gettext("No workspaces yet.")}
        </p>
        <.workspace_card
          :for={{id, workspace} <- @streams.workspaces}
          id={id}
          workspace={workspace}
          account={@current_scope.account}
        />
      </div>
    </Layouts.app_shell>
    """
  end

  attr :form, Phoenix.HTML.Form, required: true

  defp workspace_form(assigns) do
    ~H"""
    <.form
      for={@form}
      id="workspace-form"
      phx-change="validate"
      phx-submit="save"
      class="mt-5 flex flex-col gap-4 rounded-xl border border-line bg-surface p-5 lg:flex-row lg:items-start"
    >
      <div class="lg:flex-1">
        <.input
          field={@form[:name]}
          label={gettext("Name")}
          maxlength={Workspace.name_max_length()}
          autocomplete="off"
          required
          phx-mounted={JS.focus()}
        />
      </div>

      <div class="flex flex-wrap items-end gap-x-3 gap-y-4">
        <fieldset>
          <legend class="mb-1.5 text-sm font-semibold">{gettext("Color")}</legend>
          <div class="flex h-11 items-center">
            <label
              :for={color <- Workspace.colors()}
              title={color_name(color)}
              class="grid size-10 cursor-pointer place-items-center"
            >
              <input
                type="radio"
                id={"workspace-color-#{color}"}
                name={@form[:color].name}
                value={color}
                checked={to_string(@form[:color].value) == to_string(color)}
                aria-label={color_name(color)}
                class="peer sr-only"
              />
              <span class={[
                "size-5 rounded-md ring-offset-2 ring-offset-surface transition-shadow",
                "peer-checked:ring-2 peer-checked:ring-ink",
                "peer-focus-visible:outline-2 peer-focus-visible:outline-offset-6 peer-focus-visible:outline-brand",
                color_class(color)
              ]} />
            </label>
          </div>
        </fieldset>

        <div class="flex gap-2">
          <.button id="workspace-submit" type="submit" variant="primary" class="h-11 px-4">
            {gettext("Create")}
          </.button>
          <.button id="workspace-cancel" patch={~p"/workspaces"} class="h-11 px-3.5">
            {gettext("Cancel")}
          </.button>
        </div>
      </div>
    </.form>
    """
  end

  attr :id, :string, required: true
  attr :workspace, Workspace, required: true
  attr :account, Account, required: true, doc: "the account looking at the page"

  defp workspace_card(assigns) do
    ~H"""
    <.link
      id={@id}
      navigate={~p"/workspaces/#{@workspace.uuid}"}
      class="flex min-w-0 flex-col rounded-xl border border-line bg-surface p-5 transition-colors hover:border-field-line"
    >
      <span class={["size-6.5 rounded-lg", color_class(@workspace.color)]} aria-hidden="true" />
      <h2 class="mt-3.5 text-[1.0625rem] leading-6 font-semibold break-words">{@workspace.name}</h2>
      <p :if={@workspace.description} class="mt-0.5 text-sm break-words text-muted">
        {@workspace.description}
      </p>
      <div class="mt-auto flex justify-between gap-4 pt-4 text-[0.8125rem] text-muted">
        <span class="shrink-0">
          {ngettext("%{count} project", "%{count} projects", @workspace.project_count)}
        </span>
        <span class="min-w-0 truncate">{owner_label(@workspace.owner, @account)}</span>
      </div>
    </.link>
    """
  end

  defp owner_label(%Account{id: id}, %Account{id: id}), do: gettext("Owned by you")

  defp owner_label(owner, _account) do
    gettext("Owned by %{name}", name: Account.display_name(owner))
  end

  # Written in full, because Tailwind only generates the classes it finds.
  defp color_class(:slate), do: "bg-workspace-slate"
  defp color_class(:red), do: "bg-workspace-red"
  defp color_class(:amber), do: "bg-workspace-amber"
  defp color_class(:green), do: "bg-workspace-green"
  defp color_class(:blue), do: "bg-workspace-blue"
  defp color_class(:violet), do: "bg-workspace-violet"

  defp color_name(:slate), do: gettext("Grey")
  defp color_name(:red), do: gettext("Red")
  defp color_name(:amber), do: gettext("Amber")
  defp color_name(:green), do: gettext("Green")
  defp color_name(:blue), do: gettext("Blue")
  defp color_name(:violet), do: gettext("Violet")
end
