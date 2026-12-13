defmodule KairosWeb.ProjectComponents do
  @moduledoc """
  Components shared by the pages of workspaces and projects.
  """
  use KairosWeb, :html

  alias Kairos.Projects.Project

  @doc """
  Renders the form to create or update a project. Sends `validate` and `save`.
  """
  attr :form, Phoenix.HTML.Form, required: true
  attr :cancel_path, :string, required: true
  attr :submit_label, :string, required: true
  attr :class, :any, default: nil

  def project_form(assigns) do
    ~H"""
    <.form
      for={@form}
      id="project-form"
      phx-change="validate"
      phx-submit="save"
      class={["grid gap-4 rounded-xl border border-line bg-surface p-5 md:grid-cols-2", @class]}
    >
      <div class="md:col-span-2">
        <.input
          field={@form[:name]}
          label={gettext("Name")}
          maxlength={Project.name_max_length()}
          autocomplete="off"
          required
          phx-mounted={JS.focus()}
        />
      </div>

      <.input
        field={@form[:status]}
        type="select"
        label={gettext("Status")}
        options={Enum.map(Project.statuses(), &{status_label(&1), &1})}
      />
      <.input
        field={@form[:type]}
        type="select"
        label={gettext("Type")}
        options={[
          {gettext("With a deadline"), :non_continuous},
          {gettext("Continuous"), :continuous}
        ]}
      />

      <.input field={@form[:starting_date]} type="date" label={gettext("Starting date")} />
      <.input
        :if={to_string(@form[:type].value) != "continuous"}
        field={@form[:deadline]}
        type="date"
        label={gettext("Deadline")}
      />

      <div class="flex justify-end gap-2 md:col-span-2">
        <.button id="project-cancel" patch={@cancel_path} class="h-11 px-3.5">
          {gettext("Cancel")}
        </.button>
        <.button id="project-submit" type="submit" variant="primary" class="h-11 px-4">
          {@submit_label}
        </.button>
      </div>
    </.form>
    """
  end

  @doc """
  Renders "4 of 14 tasks completed" with a progress bar.
  """
  attr :completed, :integer, required: true
  attr :total, :integer, required: true
  attr :class, :any, default: nil

  def task_progress(assigns) do
    assigns = assign(assigns, :percent, percent(assigns.completed, assigns.total))

    ~H"""
    <div class={@class}>
      <p class="text-[0.8125rem] text-muted">
        {ngettext(
          "%{completed} of %{count} task completed",
          "%{completed} of %{count} tasks completed",
          @total,
          completed: @completed
        )}
      </p>
      <div
        class="mt-1.5 h-1.5 overflow-hidden rounded-full bg-line"
        role="progressbar"
        aria-label={gettext("Tasks completed")}
        aria-valuemin="0"
        aria-valuemax="100"
        aria-valuenow={@percent}
      >
        <div class="h-full rounded-full bg-bar-done" style={"width: #{@percent}%"} />
      </div>
    </div>
    """
  end

  defp percent(_completed, 0), do: 0
  defp percent(completed, total), do: round(completed * 100 / total)
end
