import { Controller } from "@hotwired/stimulus"

// Reveals a target when a select's value matches data-select-reveal-value-value.
export default class extends Controller {
  static targets = ["select", "panel"]
  static values = {
    value: String
  }

  connect() {
    this.sync()
  }

  sync() {
    if (!this.hasSelectTarget || !this.hasPanelTarget) return

    const selected = this.selectTarget.value
    const show = selected === this.valueValue
    this.panelTarget.classList.toggle("d-none", !show)
    this.panelTarget.querySelectorAll("input, select, textarea").forEach((el) => {
      if (el.dataset.selectRevealKeepEnabled === "true") return
      el.disabled = !show
    })
  }
}
