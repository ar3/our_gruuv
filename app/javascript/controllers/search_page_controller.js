import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "results", "ask", "layout", "askButton", "idle"]
  static values = {
    resultsUrl: String,
    panelUrl: String
  }

  connect() {
    this.timer = null
    this.requestId = 0
    this.syncAskButton()
    this.restoreAskWidth()
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  toggleAskWidth(event) {
    event?.preventDefault()
    this.setAskWidened(!this.layoutTarget.classList.contains("is-ask-widened"))
  }

  setAskWidened(widened) {
    this.layoutTarget.classList.toggle("is-ask-widened", widened)
    try {
      sessionStorage.setItem("search-page-ask-widened", widened ? "1" : "0")
    } catch (e) {
      // Preference is optional when storage is unavailable.
    }
    this.syncWidenControl()
  }

  restoreAskWidth() {
    let widened = false
    try {
      widened = sessionStorage.getItem("search-page-ask-widened") === "1"
    } catch (e) {
      widened = false
    }
    if (widened) {
      this.layoutTarget.classList.add("is-ask-widened")
    }
    this.syncWidenControl()
  }

  syncWidenControl() {
    const button = this.element.querySelector("[data-search-ask-widen]")
    if (!button) return
    const widened = this.layoutTarget.classList.contains("is-ask-widened")
    button.setAttribute("aria-pressed", widened ? "true" : "false")
    button.setAttribute("aria-label", widened ? "Restore the narrower Ask OG column" : "Widen Ask OG")
    button.title = widened ? "Restore Ask OG width" : "Widen Ask OG"
    const icon = button.querySelector("i")
    const iconClass = widened ? "bi bi-chevron-right" : "bi bi-chevron-left"
    if (icon && icon.className !== iconClass) icon.className = iconClass
  }

  typed() {
    this.syncAskButton()
    clearTimeout(this.timer)
    const query = this.inputTarget.value.trim()
    if (query.length > 0 && query.length < 3) return
    this.timer = setTimeout(() => this.refresh(query), 275)
  }

  async refresh(query) {
    const requestId = ++this.requestId
    this.resultsTarget.classList.add("is-loading")
    try {
      const url = new URL(this.resultsUrlValue, window.location.origin)
      url.searchParams.set("q", query)
      const response = await fetch(url, { headers: { Accept: "text/html" } })
      if (requestId !== this.requestId) return
      if (!response.ok) return
      const html = await response.text()
      if (requestId !== this.requestId) return
      if (this.inputTarget.value.trim() !== query) return
      this.resultsTarget.innerHTML = html
    } finally {
      if (requestId === this.requestId) this.resultsTarget.classList.remove("is-loading")
    }
  }

  syncAskButton() {
    if (!this.hasAskButtonTarget) return
    this.askButtonTarget.disabled = this.inputTarget.value.trim().length === 0
  }

  async startAskOg(event) {
    event?.preventDefault()
    const query = this.inputTarget.value.trim()
    if (!query) return

    const url = new URL(this.panelUrlValue, window.location.origin)
    url.searchParams.set("q", query)
    this.askTarget.innerHTML = `<div class="text-muted small"><span class="spinner-border spinner-border-sm me-2" role="status"></span>Loading Ask OG…</div>`
    try {
      const response = await fetch(url, { headers: { Accept: "text/html" } })
      if (!response.ok) {
        this.askTarget.innerHTML = `<div class="alert alert-warning mb-0">Could not load Ask OG.</div>`
        return
      }
      this.askTarget.innerHTML = await response.text()
      this.layoutTarget.classList.add("is-conversation")
      this.restoreAskWidth()
    } catch (e) {
      this.askTarget.innerHTML = `<div class="alert alert-warning mb-0">Could not load Ask OG.</div>`
    }
  }
}
