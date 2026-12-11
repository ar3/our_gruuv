import { Controller } from "@hotwired/stimulus"

// Shows the Required Activity/Output caption when that type is selected.
export default class extends Controller {
  static targets = ["select", "caption"]

  connect() {
    this.sync()
  }

  sync() {
    if (!this.hasSelectTarget || !this.hasCaptionTarget) return

    const show = this.selectTarget.value === "activity_or_output"
    this.captionTarget.classList.toggle("d-none", !show)
  }
}
