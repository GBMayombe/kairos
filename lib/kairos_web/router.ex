defmodule KairosWeb.Router do
  use KairosWeb, :router

  import KairosWeb.AccountAuth,
    only: [fetch_current_scope: 2, redirect_if_authenticated: 2, require_authenticated: 2]

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {KairosWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug KairosWeb.Locale
    plug :fetch_current_scope
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", KairosWeb do
    pipe_through :browser

    get "/", PageController, :home
    put "/locale", LocaleController, :update
    delete "/logout", SessionController, :delete
  end

  scope "/", KairosWeb do
    pipe_through [:browser, :redirect_if_authenticated]

    live_session :logged_out, on_mount: KairosWeb.Locale do
      live "/login", SessionLive.New
    end

    post "/login", SessionController, :create
  end

  scope "/", KairosWeb do
    pipe_through [:browser, :require_authenticated]

    live_session :logged_in,
      on_mount: [
        KairosWeb.Locale,
        {KairosWeb.AccountAuth, :require_authenticated},
        KairosWeb.NotificationBell
      ] do
      live "/workspaces", WorkspaceLive.Index, :index
      live "/workspaces/new", WorkspaceLive.Index, :new
      live "/workspaces/:uuid", WorkspaceLive.Show, :show
      live "/workspaces/:uuid/projects/new", WorkspaceLive.Show, :new_project
      live "/projects/:uuid", ProjectLive.Show, :dashboard
      live "/projects/:uuid/tasks", ProjectLive.Show, :tasks
      live "/projects/:uuid/tasks/new", ProjectLive.Show, :new_task
      live "/projects/:uuid/invite", ProjectLive.Show, :invite
      live "/projects/:uuid/edit", ProjectLive.Show, :edit
    end
  end

  # Other scopes may use custom stacks.
  # scope "/api", KairosWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:kairos, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: KairosWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
