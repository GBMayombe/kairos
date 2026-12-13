defmodule KairosWeb.CoreComponents do
  @moduledoc """
  Provides core UI components.

  At first glance, this module may seem daunting, but its goal is to provide
  core building blocks for your application, such as tables, forms, and
  inputs. The components consist mostly of markup and are well-documented
  with doc strings and declarative assigns. You may customize and style
  them in any way you want, based on your application growth and needs.

  The foundation for styling is Tailwind CSS, a utility-first CSS framework,
  augmented with daisyUI, a Tailwind CSS plugin that provides UI components
  and themes. Here are useful references:

    * [daisyUI](https://daisyui.com/docs/intro/) - a good place to get
      started and see the available components.

    * [Tailwind CSS](https://tailwindcss.com) - the foundational framework
      we build on. You will use it for layout, sizing, flexbox, grid, and
      spacing.

    * [Heroicons](https://heroicons.com) - see `icon/1` for usage.

    * [Phoenix.Component](https://hexdocs.pm/phoenix_live_view/Phoenix.Component.html) -
      the component system used by Phoenix. Some components, such as `<.link>`
      and `<.form>`, are defined there.

  """
  use Phoenix.Component
  use Gettext, backend: KairosWeb.Gettext

  alias Phoenix.LiveView.JS

  @doc """
  Renders flash notices.

  ## Examples

      <.flash kind={:info} flash={@flash} />
      <.flash kind={:info} phx-mounted={show("#flash")}>Welcome Back!</.flash>
  """
  attr :id, :string, doc: "the optional id of flash container"
  attr :flash, :map, default: %{}, doc: "the map of flash messages to display"
  attr :title, :string, default: nil
  attr :kind, :atom, values: [:info, :error], doc: "used for styling and flash lookup"

  attr :auto_close, :boolean,
    default: true,
    doc: "closes the flash after 10 seconds, as if it had been clicked"

  attr :rest, :global, doc: "the arbitrary HTML attributes to add to the flash container"

  slot :inner_block, doc: "the optional inner block that renders the flash message"

  def flash(assigns) do
    assigns = assign_new(assigns, :id, fn -> "flash-#{assigns.kind}" end)

    ~H"""
    <div
      :if={msg = render_slot(@inner_block) || Phoenix.Flash.get(@flash, @kind)}
      id={@id}
      phx-click={JS.push("lv:clear-flash", value: %{key: @kind}) |> hide("##{@id}")}
      phx-hook={@auto_close && "AutoCloseFlash"}
      role="alert"
      class="fixed top-4 right-4 left-4 z-50 sm:left-auto"
      {@rest}
    >
      <div class={[
        "flex items-start gap-3 rounded-lg border bg-surface p-4 text-sm shadow-lg sm:w-96",
        @kind == :info && "border-brand text-green-ink",
        @kind == :error && "border-danger text-danger"
      ]}>
        <.icon :if={@kind == :info} name="hero-information-circle" class="size-5 shrink-0" />
        <.icon :if={@kind == :error} name="hero-exclamation-circle" class="size-5 shrink-0" />
        <div>
          <p :if={@title} class="font-semibold">{@title}</p>
          <p>{msg}</p>
        </div>
        <div class="flex-1" />
        <button type="button" class="group self-start cursor-pointer" aria-label={gettext("close")}>
          <.icon name="hero-x-mark" class="size-5 opacity-40 group-hover:opacity-70" />
        </button>
      </div>
    </div>
    """
  end

  @doc """
  Renders a button with navigation support.

  ## Examples

      <.button>Send!</.button>
      <.button phx-click="go" variant="primary">Send!</.button>
      <.button navigate={~p"/"}>Home</.button>
  """
  attr :rest, :global, include: ~w(href navigate patch method download name value disabled)
  attr :class, :string, default: nil, doc: "classes added to those of the variant"
  attr :variant, :string, default: nil, values: ["primary", nil]
  slot :inner_block, required: true

  def button(%{rest: rest} = assigns) do
    variants = %{
      "primary" => "bg-brand text-on-brand hover:bg-brand-hover",
      nil => "border border-line bg-surface hover:bg-line"
    }

    assigns =
      assign(assigns, :class, [
        "inline-flex min-h-10 cursor-pointer items-center justify-center gap-2 rounded-lg px-4.5",
        "text-[0.9375rem] font-semibold transition-colors",
        Map.fetch!(variants, assigns.variant),
        assigns.class
      ])

    if rest[:href] || rest[:navigate] || rest[:patch] do
      ~H"""
      <.link class={@class} {@rest}>
        {render_slot(@inner_block)}
      </.link>
      """
    else
      ~H"""
      <button class={@class} {@rest}>
        {render_slot(@inner_block)}
      </button>
      """
    end
  end

  @doc """
  Renders an input with label and error messages.

  A `Phoenix.HTML.FormField` may be passed as argument,
  which is used to retrieve the input name, id, and values.
  Otherwise all attributes may be passed explicitly.

  ## Types

  This function accepts all HTML input types, considering that:

    * You may also set `type="select"` to render a `<select>` tag

    * `type="checkbox"` is used exclusively to render boolean values

    * For live file uploads, see `Phoenix.Component.live_file_input/1`

  See https://developer.mozilla.org/en-US/docs/Web/HTML/Element/input
  for more information. Unsupported types, such as hidden and radio,
  are best written directly in your templates.

  ## Examples

      <.input field={@form[:email]} type="email" />
      <.input name="my-input" errors={["oh no!"]} />
  """
  attr :id, :any, default: nil
  attr :name, :any
  attr :label, :string, default: nil
  attr :description, :string, default: nil, doc: "help text under select inputs"
  attr :value, :any

  attr :type, :string,
    default: "text",
    values: ~w(checkbox color date datetime-local email file month number password
               search select tel text textarea time url week)

  attr :field, Phoenix.HTML.FormField,
    doc: "a form field struct retrieved from the form, for example: @form[:email]"

  attr :errors, :list, default: []
  attr :checked, :boolean, doc: "the checked flag for checkbox inputs"
  attr :prompt, :string, default: nil, doc: "the prompt for select inputs"
  attr :options, :list, doc: "the options to pass to Phoenix.HTML.Form.options_for_select/2"
  attr :multiple, :boolean, default: false, doc: "sends a list; not supported by select inputs"
  attr :class, :string, default: nil, doc: "the input class to use over defaults"
  attr :error_class, :string, default: nil, doc: "the input error class to use over defaults"

  attr :revealable, :boolean, default: false, doc: "adds a button that shows a typed password"

  attr :rest, :global,
    include: ~w(accept autocomplete capture cols disabled form list max maxlength min minlength
                multiple pattern placeholder readonly required rows size step)

  def input(%{field: %Phoenix.HTML.FormField{} = field} = assigns) do
    errors = if Phoenix.Component.used_input?(field), do: field.errors, else: []

    assigns
    |> assign(field: nil, id: assigns.id || field.id)
    |> assign(:errors, Enum.map(errors, &translate_error(&1)))
    |> assign_new(:name, fn -> if assigns.multiple, do: field.name <> "[]", else: field.name end)
    |> assign_new(:value, fn -> field.value end)
    |> input()
  end

  def input(%{type: "checkbox"} = assigns) do
    assigns =
      assign_new(assigns, :checked, fn ->
        Phoenix.HTML.Form.normalize_value("checkbox", assigns[:value])
      end)

    ~H"""
    <div class="fieldset mb-2">
      <label>
        <input type="hidden" name={@name} value="false" disabled={@rest[:disabled]} />
        <span class="label">
          <input
            type="checkbox"
            id={@id}
            name={@name}
            value="true"
            checked={@checked}
            class={@class || "checkbox checkbox-sm"}
            {@rest}
          />{@label}
        </span>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  # Follows the shadcn field select: label, select, optional description, then
  # errors. See select/1 for the select itself.
  def input(%{type: "select"} = assigns) do
    ~H"""
    <div class="flex flex-col gap-2">
      <label :if={@label} for={@id} class="text-sm font-semibold">{@label}</label>
      <.select
        id={@id}
        name={@name}
        value={@value}
        options={@options}
        prompt={@prompt}
        invalid={@errors != []}
        class={@class}
        aria-describedby={@description && "#{@id}-description"}
        {@rest}
      />
      <p :if={@description} id={"#{@id}-description"} class="text-sm text-muted">
        {@description}
      </p>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  # Follows the shadcn basic date picker. See date_picker/1.
  def input(%{type: "date"} = assigns) do
    ~H"""
    <div class="flex flex-col gap-2">
      <label :if={@label} for={@id} class="text-sm font-semibold">{@label}</label>
      <.date_picker
        id={@id}
        name={@name}
        value={@value}
        invalid={@errors != []}
        class={@class}
        {@rest}
      />
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  def input(%{type: "textarea"} = assigns) do
    ~H"""
    <div>
      <label :if={@label} for={@id} class="mb-1.5 block text-sm font-semibold">{@label}</label>
      <textarea
        id={@id}
        name={@name}
        class={[
          @class ||
            "block min-h-24 w-full rounded-lg border border-field-line bg-canvas px-3 py-2.5 outline-brand focus:outline-2",
          @errors != [] && (@error_class || "border-danger")
        ]}
        {@rest}
      >{Phoenix.HTML.Form.normalize_value("textarea", @value)}</textarea>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  # All other inputs text, datetime-local, url, password, etc. are handled here...
  def input(assigns) do
    ~H"""
    <div>
      <label :if={@label} for={@id} class="mb-1.5 block text-sm font-semibold">{@label}</label>
      <div class="relative">
        <input
          type={@type}
          name={@name}
          id={@id}
          value={Phoenix.HTML.Form.normalize_value(@type, @value)}
          class={[
            @class ||
              "h-11 w-full rounded-lg border border-field-line bg-canvas px-3 outline-brand focus:outline-2",
            @revealable && "pr-11",
            @errors != [] && (@error_class || "border-danger")
          ]}
          {@rest}
        />
        <.reveal_button :if={@revealable} input_id={@id} />
      </div>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  @doc """
  Renders a select in the style of the shadcn select: a button showing the
  chosen option, which opens a list with a check beside the chosen option.

  The value is sent in a hidden input, so it works in any form. assets/js/select.js
  opens the list, handles the keyboard and sends `input` and `change` events, so
  `phx-change` works too. Add `data-submit-on-change` to submit the form as soon
  as an option is chosen.

  ## Examples

      <.select id="department" name="department" options={[{"Design", "design"}]} />
  """
  attr :id, :string, required: true
  attr :name, :string, required: true
  attr :value, :any, default: nil
  attr :options, :list, required: true, doc: "labels and values, as for options_for_select/2"
  attr :prompt, :string, default: nil, doc: "shown, and sent as an empty value, until a choice"
  attr :invalid, :boolean, default: false

  attr :align, :string,
    default: "start",
    values: ~w(start end),
    doc: "side the list lines up with"

  attr :class, :any, default: nil, doc: "the button class to use over defaults"
  attr :compact, :boolean, default: false, doc: "only shows the icon on phones"
  attr :rest, :global, include: ~w(disabled form data-submit-on-change)
  slot :icon, doc: "shown before the chosen option"

  def select(assigns) do
    options = normalize_options(assigns.options)
    value = if is_nil(assigns.value), do: "", else: to_string(assigns.value)
    options = if assigns.prompt, do: [{assigns.prompt, ""} | options], else: options
    selected = Enum.find(options, fn {_label, v} -> v == value end)

    assigns =
      assign(assigns,
        options: options,
        value: if(selected, do: value, else: ""),
        selected_label: selected && elem(selected, 0)
      )

    ~H"""
    <div class="relative" data-select data-submit-on-change={@rest[:"data-submit-on-change"]}>
      <input
        type="hidden"
        name={@name}
        value={@value}
        form={@rest[:form]}
        disabled={@rest[:disabled]}
        data-select-input
      />
      <button
        type="button"
        id={@id}
        role="combobox"
        aria-haspopup="listbox"
        aria-expanded="false"
        aria-controls={"#{@id}-listbox"}
        aria-invalid={@invalid && "true"}
        phx-mounted={JS.ignore_attributes(["aria-expanded"])}
        data-select-trigger
        class={[
          @class ||
            "flex h-11 w-full items-center gap-2 rounded-lg border border-field-line bg-canvas px-3 text-left text-sm shadow-xs",
          "cursor-pointer outline-brand transition-colors focus-visible:outline-2 disabled:cursor-not-allowed disabled:opacity-50",
          @invalid && "border-danger"
        ]}
        {Map.drop(@rest, [:form, :"data-submit-on-change"])}
      >
        {render_slot(@icon)}
        <span
          data-select-value
          data-placeholder={@value == "" && @prompt && ""}
          class={[
            "min-w-0 flex-1 truncate data-placeholder:text-muted",
            @compact && "max-md:sr-only"
          ]}
        >
          {@selected_label}
        </span>
        <Lucideicons.chevron_down
          class={["size-4 shrink-0 text-muted", @compact && "max-md:hidden"]}
          aria-hidden="true"
        />
      </button>
      <div
        id={"#{@id}-listbox"}
        role="listbox"
        aria-labelledby={@id}
        tabindex="-1"
        hidden
        phx-mounted={JS.ignore_attributes(["hidden"])}
        data-select-content
        class={[
          "absolute top-full z-50 mt-1 max-h-72 min-w-full overflow-y-auto rounded-lg border border-line bg-surface p-1 text-ink shadow-md",
          if(@align == "end", do: "right-0", else: "left-0")
        ]}
      >
        <div
          :for={{{label, value}, index} <- Enum.with_index(@options)}
          id={"#{@id}-option-#{index}"}
          role="option"
          tabindex="-1"
          aria-selected={to_string(value == @value)}
          data-value={value}
          data-label={label}
          class="group flex min-h-9 cursor-pointer items-center justify-between gap-4 rounded-md px-2 text-sm whitespace-nowrap outline-none select-none hover:bg-line focus:bg-line"
        >
          {label}
          <Lucideicons.check
            class="invisible size-4 shrink-0 group-aria-selected:visible"
            aria-hidden="true"
          />
        </div>
      </div>
    </div>
    """
  end

  defp normalize_options(options) do
    Enum.map(options, fn
      {label, value} -> {to_string(label), to_string(value)}
      value -> {to_string(value), to_string(value)}
    end)
  end

  @doc """
  Renders a date picker in the style of the shadcn basic date picker: a button
  showing the chosen date, which opens a calendar of one month.

  The date is sent as `YYYY-MM-DD` in a hidden input, so it works in any form.
  assets/js/date_picker.js draws the calendar, handles the keyboard and sends
  `input` and `change` events, so `phx-change` works too. Weeks start on Monday.

  ## Examples

      <.date_picker id="deadline" name="deadline" value={~D[2027-01-29]} />
  """
  attr :id, :string, required: true
  attr :name, :string, required: true
  attr :value, :any, default: nil, doc: "a Date, or a YYYY-MM-DD string"
  attr :placeholder, :string, default: nil, doc: "shown until a date is chosen"
  attr :invalid, :boolean, default: false
  attr :class, :any, default: nil, doc: "the button class to use over defaults"
  attr :rest, :global, include: ~w(disabled form)

  def date_picker(assigns) do
    date = parse_date(assigns.value)

    assigns =
      assign(assigns,
        value: if(date, do: Date.to_iso8601(date), else: ""),
        label: date && KairosWeb.Dates.long(date),
        placeholder: assigns.placeholder || gettext("Pick a date"),
        labels:
          Jason.encode!(%{
            months: KairosWeb.Dates.month_names(),
            weekdays: KairosWeb.Dates.weekday_names(),
            previous: gettext("Previous month"),
            next: gettext("Next month")
          })
      )

    ~H"""
    <div class="relative" data-date-picker data-labels={@labels}>
      <input
        type="hidden"
        name={@name}
        value={@value}
        form={@rest[:form]}
        disabled={@rest[:disabled]}
        data-date-picker-input
      />
      <button
        type="button"
        id={@id}
        aria-haspopup="dialog"
        aria-expanded="false"
        aria-controls={"#{@id}-calendar"}
        aria-invalid={@invalid && "true"}
        phx-mounted={JS.ignore_attributes(["aria-expanded"])}
        data-date-picker-trigger
        class={[
          @class ||
            "flex h-11 w-full items-center gap-2 rounded-lg border border-field-line bg-canvas px-3 text-left text-sm shadow-xs",
          "cursor-pointer outline-brand transition-colors focus-visible:outline-2 disabled:cursor-not-allowed disabled:opacity-50",
          @invalid && "border-danger"
        ]}
        {Map.drop(@rest, [:form])}
      >
        <Lucideicons.calendar class="size-4 shrink-0 text-muted" aria-hidden="true" />
        <span
          data-date-picker-value
          data-placeholder={@value == "" && @placeholder}
          class="min-w-0 flex-1 truncate data-placeholder:text-muted"
        >
          {@label || @placeholder}
        </span>
      </button>
      <%!-- Drawn by assets/js/date_picker.js when it opens --%>
      <div
        id={"#{@id}-calendar"}
        role="dialog"
        aria-label={gettext("Choose a date")}
        hidden
        phx-update="ignore"
        phx-mounted={JS.ignore_attributes(["hidden"])}
        data-date-picker-content
        class="absolute top-full left-0 z-50 mt-1 rounded-lg border border-line bg-surface p-3 text-ink shadow-md"
      >
      </div>
    </div>
    """
  end

  defp parse_date(%Date{} = date), do: date

  defp parse_date(value) when is_binary(value) do
    case Date.from_iso8601(value) do
      {:ok, date} -> date
      {:error, _reason} -> nil
    end
  end

  defp parse_date(_value), do: nil

  @doc """
  Renders the status of a project or a task with its icon, colour and label, as
  listed in the Interface section of context/project-overview.md.

  ## Examples

      <.status status={:in_progress} />
  """
  attr :status, :atom,
    required: true,
    values: [:planning, :to_do, :in_progress, :on_hold, :completed]

  attr :class, :any, default: nil
  attr :rest, :global

  def status(assigns) do
    ~H"""
    <span
      {@rest}
      class={[
        "inline-flex items-center gap-1.5 text-[0.8125rem] font-medium whitespace-nowrap",
        @status == :planning && "text-workspace-violet",
        @status == :to_do && "text-workspace-slate",
        @status == :in_progress && "text-workspace-blue",
        @status == :on_hold && "text-workspace-amber",
        @status == :completed && "text-workspace-green",
        @class
      ]}
    >
      <.status_icon status={@status} />
      {status_label(@status)}
    </span>
    """
  end

  @doc """
  Renders the icon of a status, without its colour or label.
  """
  attr :status, :atom, required: true
  attr :class, :any, default: "size-4"

  def status_icon(assigns) do
    ~H"""
    <Lucideicons.lightbulb :if={@status == :planning} class={@class} aria-hidden="true" />
    <Lucideicons.clipboard :if={@status == :to_do} class={@class} aria-hidden="true" />
    <Lucideicons.refresh_cw :if={@status == :in_progress} class={@class} aria-hidden="true" />
    <Lucideicons.circle_pause :if={@status == :on_hold} class={@class} aria-hidden="true" />
    <Lucideicons.circle_check :if={@status == :completed} class={@class} aria-hidden="true" />
    """
  end

  @doc """
  The name of a project or task status.
  """
  def status_label(:planning), do: gettext("Planning")
  def status_label(:to_do), do: gettext("To do")
  def status_label(:in_progress), do: gettext("In progress")
  def status_label(:on_hold), do: gettext("On hold")
  def status_label(:completed), do: gettext("Completed")

  @doc """
  Renders the priority of a task with its icon, colour and label.

  ## Examples

      <.priority priority={:high} />
  """
  attr :priority, :atom, required: true, values: [:high, :medium, :low]
  attr :class, :any, default: nil

  def priority(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center gap-1 text-xs font-medium whitespace-nowrap",
      priority_class(@priority),
      @class
    ]}>
      <.priority_icon priority={@priority} />
      {priority_label(@priority)}
    </span>
    """
  end

  @doc """
  Renders the coloured icon of a priority, without its label.
  """
  attr :priority, :atom, required: true
  attr :class, :any, default: "size-3.5 shrink-0"

  def priority_icon(assigns) do
    ~H"""
    <Lucideicons.chevrons_up
      :if={@priority == :high}
      class={[@class, priority_class(:high)]}
      aria-hidden="true"
    />
    <Lucideicons.minus
      :if={@priority == :medium}
      class={[@class, priority_class(:medium)]}
      aria-hidden="true"
    />
    <Lucideicons.chevrons_down
      :if={@priority == :low}
      class={[@class, priority_class(:low)]}
      aria-hidden="true"
    />
    """
  end

  defp priority_class(:high), do: "text-workspace-red"
  defp priority_class(:medium), do: "text-workspace-amber"
  defp priority_class(:low), do: "text-workspace-slate"

  @doc """
  The name of a task priority.
  """
  def priority_label(:high), do: gettext("High")
  def priority_label(:medium), do: gettext("Medium")
  def priority_label(:low), do: gettext("Low")

  @doc """
  Renders a round badge with the initials of a name, or a question mark without one.

  ## Examples

      <.avatar name="Alex Morgan" />
  """
  attr :name, :string, default: nil
  attr :class, :any, default: "size-7 text-[0.625rem]"
  attr :rest, :global

  def avatar(assigns) do
    ~H"""
    <span
      class={[
        "grid shrink-0 place-items-center rounded-full bg-green-soft font-bold text-green-ink",
        @class
      ]}
      title={@name}
      {@rest}
    >
      {if @name, do: initials(@name), else: "?"}
    </span>
    """
  end

  @doc """
  The first letters of the first two words of a name, in capitals.
  """
  def initials(name) do
    name |> String.split() |> Enum.take(2) |> Enum.map_join(&String.first/1) |> String.upcase()
  end

  defp reveal_button(assigns) do
    ~H"""
    <button
      id={"#{@input_id}-reveal"}
      type="button"
      aria-label={gettext("Show password")}
      aria-pressed="false"
      aria-controls={@input_id}
      phx-click={
        JS.toggle_attribute({"type", "text", "password"}, to: "##{@input_id}")
        |> JS.toggle_attribute({"aria-pressed", "true", "false"})
      }
      class="group absolute inset-y-0 right-0 grid w-11 cursor-pointer place-items-center rounded-lg text-muted hover:text-ink"
    >
      <Lucideicons.eye class="size-4 group-aria-pressed:hidden" aria-hidden="true" />
      <Lucideicons.eye_off class="hidden size-4 group-aria-pressed:block" aria-hidden="true" />
    </button>
    """
  end

  # Helper used by inputs to generate form errors
  defp error(assigns) do
    ~H"""
    <p class="mt-1.5 flex gap-2 items-center text-sm text-danger">
      <.icon name="hero-exclamation-circle" class="size-5" />
      {render_slot(@inner_block)}
    </p>
    """
  end

  @doc """
  Renders a header with title.
  """
  slot :inner_block, required: true
  slot :subtitle
  slot :actions

  def header(assigns) do
    ~H"""
    <header class={[@actions != [] && "flex items-center justify-between gap-6", "pb-4"]}>
      <div>
        <h1 class="text-lg font-semibold leading-8">
          {render_slot(@inner_block)}
        </h1>
        <p :if={@subtitle != []} class="text-sm text-base-content/70">
          {render_slot(@subtitle)}
        </p>
      </div>
      <div class="flex-none">{render_slot(@actions)}</div>
    </header>
    """
  end

  @doc """
  Renders a table with generic styling.

  ## Examples

      <.table id="users" rows={@users}>
        <:col :let={user} label="id">{user.id}</:col>
        <:col :let={user} label="username">{user.username}</:col>
      </.table>
  """
  attr :id, :string, required: true
  attr :rows, :list, required: true
  attr :row_id, :any, default: nil, doc: "the function for generating the row id"
  attr :row_click, :any, default: nil, doc: "the function for handling phx-click on each row"

  attr :row_item, :any,
    default: &Function.identity/1,
    doc: "the function for mapping each row before calling the :col and :action slots"

  slot :col, required: true do
    attr :label, :string
  end

  slot :action, doc: "the slot for showing user actions in the last table column"

  def table(assigns) do
    assigns =
      with %{rows: %Phoenix.LiveView.LiveStream{}} <- assigns do
        assign(assigns, row_id: assigns.row_id || fn {id, _item} -> id end)
      end

    ~H"""
    <table class="table table-zebra">
      <thead>
        <tr>
          <th :for={col <- @col}>{col[:label]}</th>
          <th :if={@action != []}>
            <span class="sr-only">{gettext("Actions")}</span>
          </th>
        </tr>
      </thead>
      <tbody id={@id} phx-update={is_struct(@rows, Phoenix.LiveView.LiveStream) && "stream"}>
        <tr :for={row <- @rows} id={@row_id && @row_id.(row)}>
          <td
            :for={col <- @col}
            phx-click={@row_click && @row_click.(row)}
            class={@row_click && "hover:cursor-pointer"}
          >
            {render_slot(col, @row_item.(row))}
          </td>
          <td :if={@action != []} class="w-0 font-semibold">
            <div class="flex gap-4">
              <%= for action <- @action do %>
                {render_slot(action, @row_item.(row))}
              <% end %>
            </div>
          </td>
        </tr>
      </tbody>
    </table>
    """
  end

  @doc """
  Renders a data list.

  ## Examples

      <.list>
        <:item title="Title">{@post.title}</:item>
        <:item title="Views">{@post.views}</:item>
      </.list>
  """
  slot :item, required: true do
    attr :title, :string, required: true
  end

  def list(assigns) do
    ~H"""
    <ul class="list">
      <li :for={item <- @item} class="list-row">
        <div class="list-col-grow">
          <div class="font-bold">{item.title}</div>
          <div>{render_slot(item)}</div>
        </div>
      </li>
    </ul>
    """
  end

  @doc """
  Renders a [Heroicon](https://heroicons.com).

  Heroicons come in three styles – outline, solid, and mini.
  By default, the outline style is used, but solid and mini may
  be applied by using the `-solid` and `-mini` suffix.

  You can customize the size and colors of the icons by setting
  width, height, and background color classes.

  Icons are extracted from the `deps/heroicons` directory and bundled within
  your compiled app.css by the plugin in `assets/vendor/heroicons.js`.

  ## Examples

      <.icon name="hero-x-mark" />
      <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
  """
  attr :name, :string, required: true
  attr :class, :string, default: "size-4"

  def icon(%{name: "hero-" <> _} = assigns) do
    ~H"""
    <span class={[@name, @class]} />
    """
  end

  ## JS Commands

  def show(js \\ %JS{}, selector) do
    JS.show(js,
      to: selector,
      time: 300,
      transition:
        {"transition-all ease-out duration-300",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95",
         "opacity-100 translate-y-0 sm:scale-100"}
    )
  end

  def hide(js \\ %JS{}, selector) do
    JS.hide(js,
      to: selector,
      time: 200,
      transition:
        {"transition-all ease-in duration-200", "opacity-100 translate-y-0 sm:scale-100",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"}
    )
  end

  @doc """
  Translates an error message using gettext.
  """
  def translate_error({msg, opts}) do
    # When using gettext, we typically pass the strings we want
    # to translate as a static argument:
    #
    #     # Translate the number of files with plural rules
    #     dngettext("errors", "1 file", "%{count} files", count)
    #
    # However the error messages in our forms and APIs are generated
    # dynamically, so we need to translate them by calling Gettext
    # with our gettext backend as first argument. Translations are
    # available in the errors.po file (as we use the "errors" domain).
    if count = opts[:count] do
      Gettext.dngettext(KairosWeb.Gettext, "errors", msg, msg, count, opts)
    else
      Gettext.dgettext(KairosWeb.Gettext, "errors", msg, opts)
    end
  end

  @doc """
  Translates the errors for a field from a keyword list of errors.
  """
  def translate_errors(errors, field) when is_list(errors) do
    for {^field, {msg, opts}} <- errors, do: translate_error({msg, opts})
  end
end
