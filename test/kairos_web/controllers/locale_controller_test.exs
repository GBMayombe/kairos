defmodule KairosWeb.LocaleControllerTest do
  use KairosWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  defp language(conn, path) do
    page = conn |> get(path) |> html_response(200) |> LazyHTML.from_document()
    LazyHTML.attribute(page["html"], "lang")
  end

  test "remembers the language on every page", %{conn: conn} do
    assert language(conn, ~p"/") == ["en"]

    conn = put(conn, ~p"/locale", locale: "fr")
    assert language(conn, ~p"/") == ["fr"]
    assert language(conn, ~p"/login") == ["fr"]
  end

  test "applies to connected LiveViews", %{conn: conn} do
    conn = put(conn, ~p"/locale", locale: "fr")
    {:ok, view, _html} = live(conn, ~p"/login")
    assert has_element?(view, "#login-submit", "Se connecter")
  end

  test "ignores unknown languages", %{conn: conn} do
    conn = put(conn, ~p"/locale", locale: "xx")
    refute get_session(conn, :locale)
  end

  test "returns to the previous page, and never to another site", %{conn: conn} do
    for {referer, path} <- [
          {"http://localhost/login", "/login"},
          {"https://evil.example//evil.example/login", "/"},
          {"not a url", "/"}
        ] do
      conn = conn |> put_req_header("referer", referer) |> put(~p"/locale", locale: "fr")
      assert redirected_to(conn) == path
    end
  end
end
