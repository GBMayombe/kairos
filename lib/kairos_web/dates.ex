defmodule KairosWeb.Dates do
  @moduledoc """
  Dates written out in the current language.

  `assets/js/date_picker.js` writes the chosen date with the names given by
  `month_names/0`, so it shows the same label as `long/1`.
  """
  use Gettext, backend: KairosWeb.Gettext

  @doc """
  "29 January 2027".
  """
  def long(%Date{} = date) do
    "#{date.day} #{Enum.at(month_names(), date.month - 1)} #{date.year}"
  end

  @doc """
  "29 Jan 2027", or "29 Jan" during the current year.
  """
  def short(%Date{} = date, today \\ Date.utc_today()) do
    day_month = "#{date.day} #{Enum.at(short_month_names(), date.month - 1)}"
    if date.year == today.year, do: day_month, else: "#{day_month} #{date.year}"
  end

  def month_names do
    [
      gettext("January"),
      gettext("February"),
      gettext("March"),
      gettext("April"),
      gettext("May"),
      gettext("June"),
      gettext("July"),
      gettext("August"),
      gettext("September"),
      gettext("October"),
      gettext("November"),
      gettext("December")
    ]
  end

  def short_month_names do
    [
      pgettext("month", "Jan"),
      pgettext("month", "Feb"),
      pgettext("month", "Mar"),
      pgettext("month", "Apr"),
      pgettext("month", "May"),
      pgettext("month", "Jun"),
      pgettext("month", "Jul"),
      pgettext("month", "Aug"),
      pgettext("month", "Sep"),
      pgettext("month", "Oct"),
      pgettext("month", "Nov"),
      pgettext("month", "Dec")
    ]
  end

  @doc """
  Two-letter names of the days, from Monday.
  """
  def weekday_names do
    [
      pgettext("weekday", "Mo"),
      pgettext("weekday", "Tu"),
      pgettext("weekday", "We"),
      pgettext("weekday", "Th"),
      pgettext("weekday", "Fr"),
      pgettext("weekday", "Sa"),
      pgettext("weekday", "Su")
    ]
  end
end
