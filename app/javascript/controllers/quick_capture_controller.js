import { Controller } from "@hotwired/stimulus"
import { submitForm } from "lib/json_request"

export default class extends Controller {
  static targets = ["modal", "title", "content"]

  open() {
    this.modalTarget.classList.remove("hidden")
    requestAnimationFrame(() => this.titleTarget.focus())
  }

  close() {
    this.modalTarget.classList.add("hidden")
    this.titleTarget.value = ""
    this.contentTarget.value = ""
  }

  submit(event) {
    event.preventDefault()
    submitForm(event.target, { reload: true, onSuccess: () => this.close() })
  }
}
