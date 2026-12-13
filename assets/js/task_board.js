// Drag and drop on the task board of KairosWeb.ProjectLive.Show: dropping a card
// ([data-task]) on another column ([data-column]) sends "move-task" with the
// task's uuid and the column's status. The server redraws the board. Each card's
// handle also opens a menu that moves it, for the keyboard and touch screens.
export const TaskBoard = {
  mounted() {
    this.el.addEventListener("dragstart", event => {
      const card = event.target.closest?.("[data-task]")
      if (!card) return

      this.dragged = card
      event.dataTransfer.effectAllowed = "move"
      event.dataTransfer.setData("text/plain", card.dataset.task)
      requestAnimationFrame(() => card.classList.add("opacity-50"))
    })

    this.el.addEventListener("dragend", () => {
      this.dragged?.classList.remove("opacity-50")
      this.dragged = null
      this.highlight(null)
    })

    this.el.addEventListener("dragover", event => {
      const column = this.target(event)
      if (!column) return

      event.preventDefault()
      event.dataTransfer.dropEffect = "move"
      this.highlight(column)
    })

    this.el.addEventListener("dragleave", event => {
      const column = event.target.closest?.("[data-column]")
      if (column && !column.contains(event.relatedTarget)) this.highlight(null)
    })

    this.el.addEventListener("drop", event => {
      const column = this.target(event)
      if (!column) return

      event.preventDefault()
      this.highlight(null)
      this.pushEvent("move-task", {id: this.dragged.dataset.task, status: column.dataset.column})
    })
  },

  // The column under the pointer, if the dragged card can move there.
  target(event) {
    const column = event.target.closest?.("[data-column]")
    return this.dragged && column && column.dataset.column !== this.dragged.dataset.status ? column : null
  },

  highlight(column) {
    this.el.querySelectorAll("[data-drop-target]").forEach(other => other !== column && other.removeAttribute("data-drop-target"))
    column?.setAttribute("data-drop-target", "")
  },
}
