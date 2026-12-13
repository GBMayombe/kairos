// Behaviour of the select component in core_components.ex: a button that opens a
// list of options. Listeners are on the document, so selects work on regular
// pages and LiveViews alike, including ones added later.

const parts = root => ({
  input: root.querySelector("[data-select-input]"),
  trigger: root.querySelector("[data-select-trigger]"),
  content: root.querySelector("[data-select-content]"),
  value: root.querySelector("[data-select-value]"),
  options: [...root.querySelectorAll("[role=option]")],
})

const isOpen = root => !parts(root).content.hidden

function open(root, focus = "selected") {
  const {trigger, content, options} = parts(root)
  if (trigger.disabled) return

  document.querySelectorAll("[data-select]").forEach(other => other !== root && close(other))
  content.hidden = false
  trigger.setAttribute("aria-expanded", "true")

  const selected = options.find(option => option.getAttribute("aria-selected") === "true")
  const target = focus === "last" ? options.at(-1) : selected || options[0]
  target?.focus({preventScroll: false})
}

function close(root, {returnFocus = false} = {}) {
  const {trigger, content} = parts(root)
  if (content.hidden) return

  content.hidden = true
  trigger.setAttribute("aria-expanded", "false")
  if (returnFocus) trigger.focus()
}

function choose(root, option) {
  const {input, value, options} = parts(root)
  const changed = input.value !== option.dataset.value

  options.forEach(other => other.setAttribute("aria-selected", String(other === option)))
  input.value = option.dataset.value
  value.textContent = option.dataset.label
  value.toggleAttribute("data-placeholder", option.dataset.value === "" && options[0] === option)
  close(root, {returnFocus: true})

  if (!changed) return
  // Hidden inputs send no events of their own; phx-change listens for these.
  input.dispatchEvent(new Event("input", {bubbles: true}))
  input.dispatchEvent(new Event("change", {bubbles: true}))
  if (root.hasAttribute("data-submit-on-change")) input.form?.requestSubmit()
}

// Moves the focus to the next option whose label starts with the typed letters.
let typed = ""
let typedTimer
function typeahead(root, key) {
  clearTimeout(typedTimer)
  typed += key.toLowerCase()
  typedTimer = setTimeout(() => (typed = ""), 500)

  const {options} = parts(root)
  const start = options.indexOf(document.activeElement)
  const ordered = [...options.slice(start + 1), ...options.slice(0, start + 1)]
  ordered.find(option => option.dataset.label.toLowerCase().startsWith(typed))?.focus()
}

document.addEventListener("click", event => {
  const root = event.target.closest("[data-select]")

  document.querySelectorAll("[data-select]").forEach(other => other !== root && close(other))
  if (!root) return

  if (event.target.closest("[data-select-trigger]")) {
    isOpen(root) ? close(root) : open(root)
  } else {
    const option = event.target.closest("[role=option]")
    if (option) choose(root, option)
  }
})

document.addEventListener("keydown", event => {
  const root = event.target.closest("[data-select]")
  if (!root) return

  if (event.target.closest("[data-select-trigger]")) {
    if (["ArrowDown", "ArrowUp", "Enter", " "].includes(event.key)) {
      event.preventDefault()
      open(root, event.key === "ArrowUp" ? "last" : "selected")
    }
    return
  }

  const option = event.target.closest("[role=option]")
  if (!option) return

  const {options} = parts(root)
  const index = options.indexOf(option)
  const moves = {
    ArrowDown: options[Math.min(index + 1, options.length - 1)],
    ArrowUp: options[Math.max(index - 1, 0)],
    Home: options[0],
    End: options.at(-1),
  }

  if (moves[event.key]) {
    event.preventDefault()
    moves[event.key].focus()
  } else if (event.key === "Enter" || event.key === " ") {
    event.preventDefault()
    choose(root, option)
  } else if (event.key === "Escape") {
    event.preventDefault()
    event.stopPropagation()
    close(root, {returnFocus: true})
  } else if (event.key === "Tab") {
    close(root, {returnFocus: true})
  } else if (event.key.length === 1 && !event.ctrlKey && !event.metaKey && !event.altKey) {
    typeahead(root, event.key)
  }
})

// Closes the list when the focus leaves the select, for example on a tap elsewhere.
document.addEventListener("focusout", event => {
  const root = event.target.closest("[data-select]")
  if (root && !root.contains(event.relatedTarget)) close(root)
})
