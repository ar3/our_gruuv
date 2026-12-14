import { Controller } from "@hotwired/stimulus"

// Content-first / icon-only Menu drawer open/close.
export default class extends Controller {
  static targets = ["drawer", "backdrop", "menuButton"]

  connect() {
    this.close()
  }

  open() {
    this.element.classList.add("content-first-menu-open")
    if (this.hasDrawerTarget) this.drawerTarget.classList.add("open")
    if (this.hasBackdropTarget) this.backdropTarget.classList.add("show")
    if (this.hasMenuButtonTarget) {
      this.menuButtonTarget.setAttribute("aria-expanded", "true")
    }
  }

  close() {
    this.element.classList.remove("content-first-menu-open")
    if (this.hasDrawerTarget) this.drawerTarget.classList.remove("open")
    if (this.hasBackdropTarget) this.backdropTarget.classList.remove("show")
    if (this.hasMenuButtonTarget) {
      this.menuButtonTarget.setAttribute("aria-expanded", "false")
    }
  }

  toggle() {
    if (this.element.classList.contains("content-first-menu-open")) {
      this.close()
    } else {
      this.open()
    }
  }
}
