import { Controller } from "@hotwired/stimulus"

// Warn when the selected Who-can-view choice does not include the current person.
export default class extends Controller {
  static targets = ["select", "warning"]

  connect() {
    this.sync()
  }

  sync() {
    if (!this.hasSelectTarget || !this.hasWarningTarget) return

    const option = this.selectTarget.selectedOptions[0]
    const includesYou = option?.dataset?.includesYou !== "false"
    this.warningTarget.classList.toggle("d-none", includesYou)
  }
}
