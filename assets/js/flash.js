// Closes a flash message of core_components.ex after 10 seconds by running its own
// phx-click, so the server forgets it as on a manual close. A new message in the
// same flash starts the 10 seconds again.
export const AutoCloseFlash = {
  mounted() { this.schedule() },
  updated() { this.schedule() },
  destroyed() { clearTimeout(this.timer) },
  schedule() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.js().exec(this.el.getAttribute("phx-click")), 10000)
  },
}
