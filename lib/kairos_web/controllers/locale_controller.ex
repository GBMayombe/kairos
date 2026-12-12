defmodule KairosWeb.LocaleController do
  use KairosWeb, :controller

  alias KairosWeb.Locale

  def update(conn, %{"locale" => locale}) do
    conn = if Locale.supported?(locale), do: put_session(conn, :locale, locale), else: conn
    redirect(conn, to: previous_path(conn))
  end

  # Only the path is used, so this cannot redirect to another site.
  defp previous_path(conn) do
    with [referer | _] <- get_req_header(conn, "referer"),
         {:ok, %URI{path: "/" <> rest = path}} <- URI.new(referer),
         false <- String.starts_with?(rest, "/") do
      path
    else
      _ -> ~p"/"
    end
  end
end
