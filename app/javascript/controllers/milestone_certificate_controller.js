import { Controller } from "@hotwired/stimulus"

const STYLE_STORAGE_KEY = "milestone-certificate-style"

// Milestone certificate page: copy public URL, device share sheet, make-public confirmation,
// and confetti on this browser's first view of the certificate.
export default class extends Controller {
  static targets = ["confetti", "nativeShare", "confirmThen", "confirmSubmit", "copyLabel", "card", "styleButton"]
  static values = {
    url: String,
    shareTitle: String,
    shareText: String,
    seenKey: String
  }

  connect() {
    if (typeof navigator.share === "function") {
      this.nativeShareTargets.forEach((el) => el.classList.remove("d-none"))
    }
    this.playConfettiOnFirstView()
    this.restoreStyle()
  }

  selectStyle(event) {
    event.preventDefault()
    const style = event.currentTarget.dataset.styleKey
    if (!this.applyStyle(style)) return

    try {
      window.localStorage.setItem(STYLE_STORAGE_KEY, style)
    } catch (_err) {
      // Private browsing can block storage; the style still applies for this view.
    }
  }

  restoreStyle() {
    let style = null
    try {
      style = window.localStorage.getItem(STYLE_STORAGE_KEY)
    } catch (_err) {
      return
    }
    if (style) this.applyStyle(style)
  }

  // Only styles with an enabled switcher button apply (photo is unavailable on public pages).
  applyStyle(style) {
    if (!this.hasCardTarget) return false
    const button = this.styleButtonTargets.find((b) => b.dataset.styleKey === style)
    if (!button) return false

    this.cardTarget.dataset.certificateStyle = style
    this.styleButtonTargets.forEach((b) => {
      const selected = b === button
      b.setAttribute("aria-pressed", selected ? "true" : "false")
      b.classList.toggle("btn-primary", selected)
      b.classList.toggle("btn-outline-primary", !selected)
    })
    return true
  }

  disconnect() {
    window.clearTimeout(this._copyTimer)
  }

  async copy(event) {
    event.preventDefault()
    if (!this.urlValue) return

    try {
      await navigator.clipboard.writeText(this.urlValue)
    } catch (_err) {
      this.fallbackCopy(this.urlValue)
    }
    this.showCopied()
  }

  async share(event) {
    event.preventDefault()
    if (typeof navigator.share !== "function" || !this.urlValue) return

    try {
      await navigator.share({ title: this.shareTitleValue, text: this.shareTextValue, url: this.urlValue })
    } catch (_err) {
      // Dismissing the share sheet rejects; nothing to recover.
    }
  }

  prepareConfirm(event) {
    const trigger = event.relatedTarget
    if (!trigger) return

    if (this.hasConfirmThenTarget) this.confirmThenTarget.value = trigger.dataset.then || ""
    if (this.hasConfirmSubmitTarget && trigger.dataset.confirmLabel) {
      this.confirmSubmitTarget.textContent = trigger.dataset.confirmLabel
    }
  }

  playConfettiOnFirstView() {
    if (!this.hasConfettiTarget || !this.seenKeyValue) return

    try {
      if (window.localStorage.getItem(this.seenKeyValue)) return
      window.localStorage.setItem(this.seenKeyValue, "1")
    } catch (_err) {
      return
    }
    this.confettiTarget.classList.remove("d-none")
  }

  fallbackCopy(text) {
    const textArea = document.createElement("textarea")
    textArea.value = text
    textArea.setAttribute("readonly", "")
    textArea.style.position = "absolute"
    textArea.style.left = "-9999px"
    document.body.appendChild(textArea)
    textArea.select()
    try {
      document.execCommand("copy")
    } finally {
      document.body.removeChild(textArea)
    }
  }

  showCopied() {
    this.copyLabelTargets.forEach((label) => {
      label.dataset.idleLabel ||= label.textContent
      label.textContent = "Copied!"
    })
    window.clearTimeout(this._copyTimer)
    this._copyTimer = window.setTimeout(() => {
      this.copyLabelTargets.forEach((label) => {
        label.textContent = label.dataset.idleLabel
      })
    }, 2000)
  }
}
