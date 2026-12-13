defmodule KairosWeb.CoreComponentsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest

  alias KairosWeb.CoreComponents

  defp render_select(assigns) do
    assigns =
      Map.merge(%{__changed__: nil, description: nil, errors: [], value: "design"}, assigns)

    ~H"""
    <CoreComponents.input
      type="select"
      id="department"
      name="department"
      label="Department"
      options={[{"Engineering", "eng"}, {"Design", "design"}]}
      value={@value}
      prompt="Choose a department"
      description={@description}
      errors={@errors}
    />
    """
    |> rendered_to_string()
    |> LazyHTML.from_fragment()
  end

  describe "select input" do
    test "labels the button and lists the options in a hidden listbox" do
      html = render_select(%{})

      assert LazyHTML.attribute(html["label"], "for") == ["department"]
      assert LazyHTML.attribute(html["button#department"], "role") == ["combobox"]

      assert LazyHTML.attribute(html["button#department"], "aria-controls") == [
               "department-listbox"
             ]

      assert Enum.count(html["#department-listbox[hidden] [role=option]"]) == 3
    end

    test "shows and sends the chosen option" do
      html = render_select(%{})

      assert LazyHTML.attribute(html["input[type=hidden]"], "name") == ["department"]
      assert LazyHTML.attribute(html["input[type=hidden]"], "value") == ["design"]
      assert LazyHTML.text(html["[data-select-value]"]) =~ "Design"
      assert LazyHTML.text(html["[aria-selected=true]"]) =~ "Design"
    end

    test "shows the prompt until a choice is made" do
      html = render_select(%{value: nil})

      assert LazyHTML.attribute(html["input[type=hidden]"], "value") == [""]
      assert LazyHTML.text(html["[data-select-value][data-placeholder]"]) =~ "Choose a department"
    end

    test "links the description to the button" do
      html = render_select(%{description: "Where you work."})

      assert LazyHTML.attribute(html["button"], "aria-describedby") == ["department-description"]
      assert LazyHTML.text(html["#department-description"]) =~ "Where you work."
    end

    test "marks the button as invalid when there are errors" do
      html = render_select(%{errors: ["can't be blank"]})

      assert LazyHTML.attribute(html["button"], "aria-invalid") == ["true"]
      assert LazyHTML.text(html) =~ "can't be blank"
      assert Enum.empty?(render_select(%{})["button[aria-invalid]"])
    end
  end

  describe "flash" do
    test "messages close by themselves" do
      assigns = %{}

      html =
        ~H"""
        <CoreComponents.flash kind={:info} flash={%{"info" => "Workspace created."}} />
        """
        |> rendered_to_string()
        |> LazyHTML.from_fragment()

      assert [hook] = LazyHTML.attribute(html["#flash-info"], "phx-hook")
      assert hook =~ "AutoCloseFlash"
    end

    test "can stay until closed" do
      assigns = %{}

      html =
        ~H"""
        <CoreComponents.flash id="client-error" kind={:error} auto_close={false}>
          Attempting to reconnect
        </CoreComponents.flash>
        """
        |> rendered_to_string()
        |> LazyHTML.from_fragment()

      assert Enum.empty?(html["#client-error[phx-hook]"])
    end
  end
end
