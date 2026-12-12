defmodule KairosWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use KairosWeb, :html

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

  # Submitted by assets/js/app.js as soon as a language is chosen.
  defp locale_select(assigns) do
    ~H"""
    <.form for={%{}} id="locale-form" action={~p"/locale"} method="put" class="relative">
      <Lucideicons.globe
        class="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted"
        aria-hidden="true"
      />
      <select
        id="locale-select"
        name="locale"
        aria-label={gettext("Language")}
        autocomplete="off"
        data-submit-on-change
        class="h-10 cursor-pointer rounded-lg border border-line bg-surface pr-1 pl-7.5 text-sm font-medium"
      >
        {Phoenix.HTML.Form.options_for_select(
          KairosWeb.Locale.options(),
          KairosWeb.Locale.current()
        )}
      </select>
    </.form>
    """
  end
end
