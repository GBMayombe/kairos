// Behaviour of the date picker in core_components.ex: a button that opens a
// calendar of one month. Listeners are on the document, so date pickers work on
// regular pages and LiveViews alike, including ones added later.

const parts = root => ({
  input: root.querySelector("[data-date-picker-input]"),
  trigger: root.querySelector("[data-date-picker-trigger]"),
  content: root.querySelector("[data-date-picker-content]"),
  value: root.querySelector("[data-date-picker-value]"),
})

// Month and day names, in the page's language, from KairosWeb.Dates.
const labels = root => JSON.parse(root.dataset.labels)

// French writes month and day names in lower case; the calendar starts them with a capital.
const capitalize = text => text.charAt(0).toLocaleUpperCase() + text.slice(1)

const pad = n => String(n).padStart(2, "0")
const toIso = date => `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`

function parseIso(value) {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value || "")
  return match ? new Date(+match[1], +match[2] - 1, +match[3]) : null
}

const addDays = (date, days) => new Date(date.getFullYear(), date.getMonth(), date.getDate() + days)

// The same day in another month, or that month's last day if it is shorter.
function addMonths(date, months) {
  const last = new Date(date.getFullYear(), date.getMonth() + months + 1, 0).getDate()
  return new Date(date.getFullYear(), date.getMonth() + months, Math.min(date.getDate(), last))
}

const escape = text =>
  text.replace(/[&<>"']/g, c => ({"&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;"})[c])

// Lucide chevron-left and chevron-right.
const chevron = path =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" class="size-4" aria-hidden="true"><path d="${path}"/></svg>`

const navClass =
  "grid size-8 cursor-pointer place-items-center rounded-md border border-line text-muted outline-brand transition-colors hover:bg-line hover:text-ink focus-visible:outline-2"

const dayClass = [
  "size-9 cursor-pointer rounded-md text-sm outline-brand transition-colors focus-visible:outline-2",
  "hover:bg-line",
  "aria-[current=date]:bg-line aria-[current=date]:font-semibold",
  "aria-selected:bg-brand aria-selected:font-semibold aria-selected:text-on-brand aria-selected:hover:bg-brand-hover",
  "data-outside:text-muted data-outside:opacity-60",
].join(" ")

// Draws the month of `focused`, and puts the keyboard focus on that day.
function draw(root, focused) {
  const {input, content} = parts(root)
  const {months, weekdays, previous, next} = labels(root)
  const selected = input.value
  const today = toIso(new Date())
  const first = new Date(focused.getFullYear(), focused.getMonth(), 1)
  // Weeks start on Monday.
  let day = addDays(first, -((first.getDay() + 6) % 7))

  let weeks = ""
  do {
    let cells = ""
    for (let i = 0; i < 7; i++, day = addDays(day, 1)) {
      const iso = toIso(day)
      cells += `<td class="p-0"><button type="button" class="${dayClass}" data-date="${iso}"
        tabindex="${iso === toIso(focused) ? 0 : -1}"
        aria-selected="${iso === selected}"
        ${iso === today ? 'aria-current="date"' : ""}
        ${day.getMonth() !== first.getMonth() ? "data-outside" : ""}
        aria-label="${escape(`${day.getDate()} ${months[day.getMonth()]} ${day.getFullYear()}`)}"
        >${day.getDate()}</button></td>`
    }
    weeks += `<tr>${cells}</tr>`
  } while (day.getMonth() === first.getMonth())

  const title = escape(`${capitalize(months[first.getMonth()])} ${first.getFullYear()}`)

  content.innerHTML = `
    <div class="mb-2 flex items-center justify-between gap-2">
      <button type="button" class="${navClass}" data-date-picker-nav="-1" aria-label="${escape(previous)}">${chevron("m15 18-6-6 6-6")}</button>
      <p class="text-sm font-semibold" aria-live="polite">${title}</p>
      <button type="button" class="${navClass}" data-date-picker-nav="1" aria-label="${escape(next)}">${chevron("m9 18 6-6-6-6")}</button>
    </div>
    <table role="grid" aria-label="${title}" class="border-collapse">
      <thead><tr>${weekdays.map(name => `<th scope="col" class="size-9 text-xs font-normal text-muted">${escape(capitalize(name))}</th>`).join("")}</tr></thead>
      <tbody>${weeks}</tbody>
    </table>`

  root.focused = focused
  content.querySelector(`[data-date="${toIso(focused)}"]`).focus()
}

const isOpen = root => !parts(root).content.hidden

function open(root) {
  const {input, trigger, content} = parts(root)
  if (trigger.disabled) return

  document.querySelectorAll("[data-date-picker]").forEach(other => other !== root && close(other))
  content.hidden = false
  trigger.setAttribute("aria-expanded", "true")
  draw(root, parseIso(input.value) || new Date())
}

function close(root, {returnFocus = false} = {}) {
  const {trigger, content} = parts(root)
  if (content.hidden) return

  content.hidden = true
  trigger.setAttribute("aria-expanded", "false")
  if (returnFocus) trigger.focus()
}

function choose(root, iso) {
  const {input, value} = parts(root)
  const {months} = labels(root)
  const date = parseIso(iso)
  const changed = input.value !== iso

  input.value = iso
  value.textContent = `${date.getDate()} ${months[date.getMonth()]} ${date.getFullYear()}`
  value.removeAttribute("data-placeholder")
  close(root, {returnFocus: true})

  if (!changed) return
  // Hidden inputs send no events of their own; phx-change listens for these.
  input.dispatchEvent(new Event("input", {bubbles: true}))
  input.dispatchEvent(new Event("change", {bubbles: true}))
}

document.addEventListener("click", event => {
  const root = event.target.closest("[data-date-picker]")

  document.querySelectorAll("[data-date-picker]").forEach(other => other !== root && close(other))
  if (!root) return

  const nav = event.target.closest("[data-date-picker-nav]")
  const day = event.target.closest("[data-date]")

  if (event.target.closest("[data-date-picker-trigger]")) {
    isOpen(root) ? close(root) : open(root)
  } else if (nav) {
    draw(root, addMonths(root.focused, Number(nav.dataset.datePickerNav)))
    // Drawing replaced the button; keep the focus on the same arrow.
    parts(root).content.querySelector(`[data-date-picker-nav="${nav.dataset.datePickerNav}"]`).focus()
  } else if (day) {
    choose(root, day.dataset.date)
  }
})

const moves = {
  ArrowLeft: date => addDays(date, -1),
  ArrowRight: date => addDays(date, 1),
  ArrowUp: date => addDays(date, -7),
  ArrowDown: date => addDays(date, 7),
  Home: date => addDays(date, -((date.getDay() + 6) % 7)),
  End: date => addDays(date, 6 - ((date.getDay() + 6) % 7)),
  PageUp: date => addMonths(date, -1),
  PageDown: date => addMonths(date, 1),
}

document.addEventListener("keydown", event => {
  const root = event.target.closest("[data-date-picker]")
  if (!root || !isOpen(root)) return

  if (event.key === "Escape") {
    event.preventDefault()
    close(root, {returnFocus: true})
  } else if (event.target.closest("[data-date]") && moves[event.key]) {
    event.preventDefault()
    draw(root, moves[event.key](parseIso(event.target.dataset.date)))
  }
})

// Closes the calendar when the keyboard focus leaves the date picker.
document.addEventListener("focusout", event => {
  const root = event.target.closest("[data-date-picker]")
  if (root && event.relatedTarget && !root.contains(event.relatedTarget)) close(root)
})
