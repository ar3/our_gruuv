import { Controller } from "@hotwired/stimulus"

// Accept/reject toggles on Clarity draft review (bulk + per-change).
export default class extends Controller {
  static targets = ["decision"]

  acceptAll(event) {
    event.preventDefault()
    this.setAll("accept")
  }

  rejectAll(event) {
    event.preventDefault()
    this.setAll("reject")
  }

  setAll(value) {
    this.decisionTargets.forEach((input) => {
      if (input.value === value) {
        input.checked = true
        input.dispatchEvent(new Event("change", { bubbles: true }))
      }
    })
  }
}
