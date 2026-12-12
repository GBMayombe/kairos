defmodule KairosWeb.PageHTML do
  @moduledoc """
  This module contains pages rendered by PageController.

  See the `page_html` directory for all templates available.
  """
  use KairosWeb, :html

  embed_templates "page_html/*"

  # An example project, to show visitors what Kairos looks like.
  defp project_preview(assigns) do
    ~H"""
    <div
      id="project-preview"
      class="rounded-xl border border-line bg-surface px-4.5 pt-5 pb-6.5 shadow-[0_1.5rem_3rem_-0.75rem_rgb(0_0_0/0.2)] sm:px-6.5 sm:pt-6"
    >
      <h2 class="font-display text-xl font-bold tracking-tight">{gettext("Website refresh")}</h2>
      <p class="text-[0.85rem] leading-5 text-muted">
        {gettext("%{done} of %{total} tasks done", done: 18, total: 48)}
      </p>
      <div class="mt-3 mb-5 flex h-[0.6875rem] gap-1" aria-hidden="true">
        <span class="grow-18 rounded-sm bg-bar-done"></span>
        <span class="grow-12 rounded-sm bg-bar-progress"></span>
        <span class="grow-18 rounded-sm bg-bar-todo"></span>
      </div>
      <ul>
        <.preview_task
          initials="AM"
          name={gettext("Update homepage design")}
          status={gettext("In progress")}
          status_class="bg-blue-soft text-blue-ink"
        />
        <.preview_task
          initials="JW"
          name={gettext("Review brand guidelines")}
          status={gettext("To do")}
          status_class="bg-amber-soft text-amber-ink"
        />
        <.preview_task
          initials="MT"
          name={gettext("Prepare project kickoff")}
          status={gettext("Done")}
          status_class="bg-green-soft text-green-ink"
        />
      </ul>
    </div>
    """
  end

  attr :initials, :string, required: true
  attr :name, :string, required: true
  attr :status, :string, required: true
  attr :status_class, :string, required: true

  defp preview_task(assigns) do
    ~H"""
    <li class="flex min-h-[4.125rem] items-center gap-3 border-t border-line">
      <span
        class="grid size-[2.1875rem] shrink-0 place-items-center rounded-full bg-green-soft text-xs font-bold text-green-ink"
        aria-hidden="true"
      >
        {@initials}
      </span>
      <span class="grow text-[0.9375rem] font-medium">{@name}</span>
      <span class={["shrink-0 rounded-md px-2 py-0.5 text-xs font-bold", @status_class]}>
        {@status}
      </span>
    </li>
    """
  end

  attr :title, :string, required: true
  attr :icon_class, :string, required: true
  slot :icon, required: true
  slot :inner_block, required: true

  defp feature(assigns) do
    ~H"""
    <div>
      <span class={["grid size-[2.375rem] place-items-center rounded-lg", @icon_class]}>
        {render_slot(@icon)}
      </span>
      <h2 class="mt-3 font-display text-lg leading-6 font-bold tracking-tight">{@title}</h2>
      <p class="mt-1 text-[0.9375rem] leading-[1.45] text-muted">{render_slot(@inner_block)}</p>
    </div>
    """
  end
end
