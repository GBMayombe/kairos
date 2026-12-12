defmodule KairosWeb.SessionLive.New do
  @moduledoc """
  Login page. The form is submitted to `KairosWeb.SessionController`, because a
  WebSocket cannot set the session cookie.
  """
  use KairosWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    username = Phoenix.Flash.get(socket.assigns.flash, :username)

    {:ok,
     assign(socket,
       page_title: gettext("Log in"),
       form: to_form(%{"username" => username}, as: :account)
     ), temporary_assigns: [form: nil]}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} login_link={false}>
      <div class="px-3 pt-11 pb-16">
        <section class="mx-auto max-w-[25rem] rounded-xl border border-line bg-surface p-6 sm:p-[2.1875rem]">
          <h1 class="font-display text-[1.75rem] leading-9 font-bold tracking-tight">
            {gettext("Log in")}
          </h1>

          <%!-- Ignored after the first render, so connecting does not undo what was typed --%>
          <.form
            for={@form}
            id="login-form"
            action={~p"/login"}
            method="post"
            phx-update="ignore"
            class="mt-3.5 space-y-4.5"
          >
            <.input
              field={@form[:username]}
              label={gettext("Username")}
              autocomplete="username"
              autocapitalize="none"
              spellcheck="false"
              required
              autofocus
            />
            <.input
              field={@form[:password]}
              type="password"
              label={gettext("Password")}
              autocomplete="current-password"
              required
              revealable
            />
            <.button id="login-submit" type="submit" variant="primary" class="h-11 w-full">
              {gettext("Log in")}
            </.button>
          </.form>

          <p class="mt-8 border-t border-line pt-4 text-[0.85rem] leading-5 text-muted">
            {gettext("No account yet? Ask your administrator for a registration link.")}
          </p>
        </section>
      </div>
    </Layouts.app>
    """
  end
end
