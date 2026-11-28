import { Controller } from "@hotwired/stimulus"

// Keeps a team-name field in sync with a title field until the user edits the name.
export default class extends Controller {
  static targets = ["title", "name"]
  static values = {
    suffix: { type: String, default: " Library Doc Owners" },
    blankTitle: { type: String, default: "Untitled" }
  }

  connect() {
    this.manual = false
    this.syncFromTitle()
  }

  markManual() {
    this.manual = true
  }

  syncFromTitle() {
    if (!this.hasTitleTarget || !this.hasNameTarget) return
    if (this.manual) return
    if (this.nameTarget.disabled) return

    const title = this.titleTarget.value.trim() || this.blankTitleValue
    this.nameTarget.value = `${title}${this.suffixValue}`
  }
}
