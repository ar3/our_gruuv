import { Controller } from "@hotwired/stimulus"

// Shared Quick View: keep selection on the index URL and show a loading
// state in the preview pane as soon as a rail item is clicked.
export default class extends Controller {
  static values = {
    frameId: String,
    loadingTemplateId: String
  }

  connect() {
    this.showLoading = this.showLoading.bind(this)
    this.element.addEventListener("turbo:before-fetch-request", this.showLoading)
  }

  disconnect() {
    this.element.removeEventListener("turbo:before-fetch-request", this.showLoading)
  }

  select(event) {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    // Title rows live inside <summary>; stop the details toggle when selecting.
    event.stopPropagation()

    const url = event.params.indexUrl
    if (url) history.pushState({}, "", url)
    this.renderLoading()
  }

  showLoading(event) {
    const frame = event.target
    if (!(frame instanceof Element)) return
    if (frame.id !== this.frameIdValue) return

    this.renderLoading()
  }

  renderLoading() {
    const frame = document.getElementById(this.frameIdValue)
    const template = document.getElementById(this.loadingTemplateIdValue)
    if (!frame || !template) return

    const loadingFrame = template.content.querySelector(`#${this.frameIdValue}`)
    frame.setAttribute("aria-busy", "true")
    frame.innerHTML = loadingFrame ? loadingFrame.innerHTML : template.innerHTML
  }
}
