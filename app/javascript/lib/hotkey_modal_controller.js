import { Controller } from "@hotwired/stimulus"
import { submitForm } from "lib/json_request"

// Modal opened by a single-key shortcut and submitted over fetch.
// Subclasses set `hotkey`, `focusSelector` and `reloadAfterSubmit`.
export default class HotkeyModalController extends Controller {
  static targets = ["modal"]

  hotkey = null
  focusSelector = "input"
  reloadAfterSubmit = false

  connect() {
    this.handleKey = this.handleKey.bind(this)
    document.addEventListener("keydown", this.handleKey)
  }

  disconnect() {
    document.removeEventListener("keydown", this.handleKey)
  }

  handleKey(event) {
    const tag = event.target.tagName.toLowerCase()
    if (tag === "input" || tag === "textarea" || tag === "select" || event.target.isContentEditable) return
    if (event.ctrlKey || event.metaKey || event.altKey) return

    if (event.key === this.hotkey) {
      event.preventDefault()
      this.open()
    }
  }

  open() {
    if (this.hasModalTarget && !this.modalTarget.classList.contains("hidden")) return
    this.modalTarget.classList.remove("hidden")
    this.modalTarget.querySelector(this.focusSelector)?.focus()
  }

  close() {
    this.modalTarget.classList.add("hidden")
  }

  submit(event) {
    event.preventDefault()
    const form = event.target
    submitForm(form, {
      reload: this.reloadAfterSubmit,
      onSuccess: () => {
        this.close()
        form.reset()
      }
    })
  }
}
