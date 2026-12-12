defmodule KairosWeb.Locale do
  @moduledoc """
  Applies the language chosen by the visitor, kept in the session.

  Used as a plug for regular requests and as an `on_mount` hook for LiveViews,
  which run in their own process.
  """
  @behaviour Plug

  @locales [{"English", "en"}, {"Français", "fr"}]
  @codes Enum.map(@locales, &elem(&1, 1))

  @doc "Names and codes of the available languages, as select options."
  def options, do: @locales

  def supported?(locale), do: locale in @codes

  def current, do: Gettext.get_locale(KairosWeb.Gettext)

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _opts) do
    conn |> Plug.Conn.get_session(:locale) |> put()
    conn
  end

  def on_mount(:default, _params, session, socket) do
    put(session["locale"])
    {:cont, socket}
  end

  defp put(locale) when locale in @codes, do: Gettext.put_locale(KairosWeb.Gettext, locale)
  defp put(_locale), do: :ok
end
