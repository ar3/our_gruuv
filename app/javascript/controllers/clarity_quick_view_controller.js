import { Controller } from "@hotwired/stimulus"

// Keeps the selected Quick View document on the library index URL
// so refresh restores the same reader pane. Shows a loading state in
// the right panel as soon as a document is clicked.
export default class extends Controller {
  connect() {
    this.showLoading = this.showLoading.bind(this)
    this.element.addEventListener("turbo:before-fetch-request", this.showLoading)
  }

  disconnect() {
    this.element.removeEventListener("turbo:before-fetch-request", this.showLoading)
  }

  select(event) {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    const url = event.params.indexUrl
    if (url) history.pushState({}, "", url)
    this.renderLoading()
  }

  showLoading(event) {
    const frame = event.target
    if (!(frame instanceof Element)) return
    if (frame.id !== "clarity_quick_view") return

    this.renderLoading()
  }

  renderLoading() {
    const frame = document.getElementById("clarity_quick_view")
    const template = document.getElementById("clarity-quick-view-loading")
    if (!frame || !template) return

    const loadingFrame = template.content.querySelector("#clarity_quick_view")
    frame.setAttribute("aria-busy", "true")
    frame.innerHTML = loadingFrame ? loadingFrame.innerHTML : template.innerHTML
  }
}
