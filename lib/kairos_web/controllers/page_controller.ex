defmodule KairosWeb.PageController do
  use KairosWeb, :controller

  def home(conn, _params) do
    render(conn, :home, page_title: gettext("Know what your team is working on"))
  end
end
