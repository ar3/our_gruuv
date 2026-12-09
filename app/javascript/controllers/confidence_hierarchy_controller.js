import { Controller } from "@hotwired/stimulus"

// Toggles child-tree collapse and chevron direction without opening the row detail.
// Expand All / Collapse All also open or close every goal's details panel.
export default class extends Controller {
  toggleChildren(event) {
    event.preventDefault()
    event.stopPropagation()

    const button = event.currentTarget
    const targetSelector = button.getAttribute("data-bs-target")
    const target = targetSelector && this.element.querySelector(targetSelector)
    if (!target) return

    const willShow = !target.classList.contains("show")

    if (window.bootstrap?.Collapse) {
      window.bootstrap.Collapse.getOrCreateInstance(target, { toggle: false }).toggle()
    } else {
      target.classList.toggle("show", willShow)
    }

    this.syncTwisty(button, willShow)
  }

  expandAll(event) {
    event.preventDefault()
    this.setAllExpanded(true)
  }

  collapseAll(event) {
    event.preventDefault()
    this.setAllExpanded(false)
  }

  setAllExpanded(expanded) {
    this.childCollapses().forEach((target) => this.setChildrenVisible(target, expanded))
    this.goalDetails().forEach((details) => {
      details.open = expanded
    })
  }

  childCollapses() {
    return this.element.querySelectorAll("[id^='confidence-children-'], [id^='paned-quick-view-children-']")
  }

  goalDetails() {
    return this.element.querySelectorAll("details.confidence-hierarchy-details")
  }

  setChildrenVisible(target, show) {
    target.classList.toggle("show", show)

    const button = this.element.querySelector(`[data-bs-target="#${CSS.escape(target.id)}"]`)
    this.syncTwisty(button, show)
  }

  syncTwisty(button, show) {
    if (!button) return

    const icon = button.querySelector(".toggle-icon")
    if (icon) {
      icon.classList.toggle("bi-chevron-down", !show)
      icon.classList.toggle("bi-chevron-up", show)
    }

    button.setAttribute("aria-expanded", show ? "true" : "false")
  }
}
