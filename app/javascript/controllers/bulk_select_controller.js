import { Controller } from "@hotwired/stimulus"

// Select-all checkboxes with a single bulk submit whose confirm text includes the count.
export default class extends Controller {
  static targets = ["all", "item", "submit", "form"]
  static values = { confirmTemplate: String }

  connect() {
    this.update()
  }

  toggleAll() {
    this.itemTargets.forEach((item) => { item.checked = this.allTarget.checked })
    this.update()
  }

  update() {
    const count = this.itemTargets.filter((item) => item.checked).length
    const total = this.itemTargets.length

    if (this.hasAllTarget) {
      this.allTarget.checked = total > 0 && count === total
      this.allTarget.indeterminate = count > 0 && count < total
    }
    if (this.hasSubmitTarget) this.submitTarget.disabled = count === 0
    if (this.hasFormTarget && this.confirmTemplateValue) {
      this.formTarget.dataset.turboConfirm = this.confirmTemplateValue.replace("{count}", count)
    }
  }
}
