import { Controller } from "@hotwired/stimulus"

// Shows a banner + team show link when the maintainer select value is a Team_*.
export default class extends Controller {
  static targets = ["select", "banner", "link", "name"]
  static values = {
    teams: Object
  }

  connect() {
    this.sync()
  }

  sync() {
    if (!this.hasSelectTarget || !this.hasBannerTarget) return

    const key = this.selectTarget.value
    const team = this.teamsValue?.[key]
    if (!team) {
      this.bannerTarget.classList.add("d-none")
      return
    }

    this.bannerTarget.classList.remove("d-none")
    if (this.hasNameTarget) this.nameTarget.textContent = team.name
    if (this.hasLinkTarget) {
      this.linkTarget.href = team.url
      this.linkTarget.textContent = team.name
    }
  }
}
