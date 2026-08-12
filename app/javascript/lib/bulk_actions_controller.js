import { Controller } from "@hotwired/stimulus"
import { postJsonAndReload } from "lib/json_request"

// Checkbox selection with a floating action bar, plus bulk endpoint calls.
export default class BulkActionsController extends Controller {
  static targets = ["checkbox", "bar", "count"]
  static values = { csrfToken: String }

  toggle() {
    this.updateBar()
  }

  toggleAll(event) {
    const checked = event.target.checked
    this.checkboxTargets.forEach(cb => cb.checked = checked)
    this.updateBar()
  }

  clear() {
    this.checkboxTargets.forEach(cb => cb.checked = false)
    this.updateBar()
  }

  updateBar() {
    const count = this.selectedIds().length
    this.countTarget.textContent = count
    this.barTarget.classList.toggle("hidden", count === 0)
  }

  selectedIds() {
    return this.checkboxTargets.filter(cb => cb.checked).map(cb => cb.value)
  }

  // POST a bulk action and reload when the server reports success.
  bulkRequest(url, body, { successKey, errorMessage }) {
    return postJsonAndReload(url, body, {
      successKey: successKey,
      errorMessage: errorMessage,
      token: this.csrfTokenValue
    })
  }
}
