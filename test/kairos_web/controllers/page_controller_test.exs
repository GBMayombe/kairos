defmodule KairosWeb.PageControllerTest do
  use KairosWeb.ConnCase, async: true

  import Kairos.AccountsFixtures

  test "visitors are offered to log in", %{conn: conn} do
    page = conn |> get(~p"/") |> html_response(200) |> LazyHTML.from_document()

    assert Enum.count(page["#header-login"]) == 1
    assert Enum.count(page["#hero-login"]) == 1
    assert Enum.empty?(page["#logout"])
  end

  test "logged-in accounts see their name and can log out", %{conn: conn} do
    account = account_fixture()
    page = conn |> log_in(account) |> get(~p"/") |> html_response(200) |> LazyHTML.from_document()

    assert LazyHTML.text(page["#current-username"]) =~ account.username
    assert Enum.count(page["#logout"]) == 1
    assert LazyHTML.attribute(page["#hero-workspaces"], "href") == [~p"/workspaces"]
    assert Enum.empty?(page["#header-login"])
    assert Enum.empty?(page["#hero-login"])
  end
end
