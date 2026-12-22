import { Controller } from "@hotwired/stimulus"

// Milestone certificate page: copy public URL, device share sheet, make-public confirmation,
// confetti on this browser's first view, and the style switcher. The recipient's style clicks
// save to the server; everyone else only previews.
export default class extends Controller {
  static targets = ["confetti", "nativeShare", "confirmThen", "confirmSubmit", "copyLabel", "card", "styleButton", "styleGroup", "styleStatus"]
  static values = {
    url: String,
    shareTitle: String,
    shareText: String,
    seenKey: String,
    trackUrl: String,
    milestoneId: Number,
    organizationId: Number,
    anonymousView: Boolean
  }

  connect() {
    if (typeof navigator.share === "function") {
      this.nativeShareTargets.forEach((el) => el.classList.remove("d-none"))
    }
    this.playConfettiOnFirstView()
    if (this.anonymousViewValue) {
      this.capturePosthog("milestone_certificate_anonymous_viewed")
    }
  }

  selectStyle(event) {
    event.preventDefault()
    const style = event.currentTarget.dataset.styleKey
    if (!this.applyStyle(style)) return

    this.saveStyle(style, false)
  }

  saveDefaultStyle(event) {
    event.preventDefault()
    if (!this.hasCardTarget) return

    this.saveStyle(this.cardTarget.dataset.certificateStyle, true)
  }

  async saveStyle(style, asDefault) {
    const url = this.hasStyleGroupTarget ? this.styleGroupTarget.dataset.saveUrl : null
    if (!url || !style) return

    const body = new URLSearchParams({ style })
    if (asDefault) body.set("default", "1")

    try {
      const response = await fetch(url, {
        method: "PATCH",
        headers: {
          Accept: "application/json",
          "Content-Type": "application/x-www-form-urlencoded",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || ""
        },
        body
      })
      const data = await response.json().catch(() => ({}))
      this.showStyleStatus(response.ok ? data.message : "Couldn't save that style. Try again.", response.ok)
    } catch (_err) {
      this.showStyleStatus("Couldn't save that style. Try again.", false)
    }
  }

  showStyleStatus(message, ok) {
    if (!this.hasStyleStatusTarget || !message) return

    this.styleStatusTarget.textContent = message
    this.styleStatusTarget.classList.toggle("text-success", ok)
    this.styleStatusTarget.classList.toggle("text-danger", !ok)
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

    this.recordShare("copy_public_url")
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

    this.recordShare("device_share")
    try {
      await navigator.share({ title: this.shareTitleValue, text: this.shareTextValue, url: this.urlValue })
    } catch (_err) {
      // Dismissing the share sheet rejects; nothing to recover.
    }
  }

  trackShare(event) {
    const action = event.currentTarget?.dataset?.shareAction
    if (action) this.recordShare(action)
  }

  recordShare(action) {
    this.capturePosthog("milestone_certificate_shared", { share_action: action })
    if (!this.hasTrackUrlValue || !this.trackUrlValue) return

    const body = new URLSearchParams({ event_action: action })
    fetch(this.trackUrlValue, {
      method: "POST",
      keepalive: true,
      headers: {
        "Content-Type": "application/x-www-form-urlencoded",
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || ""
      },
      body
    }).catch(() => {})
  }

  capturePosthog(eventName, properties = {}) {
    if (typeof window.posthog?.capture !== "function") return

    window.posthog.capture(eventName, {
      milestone_id: this.hasMilestoneIdValue ? this.milestoneIdValue : undefined,
      organization_id: this.hasOrganizationIdValue ? this.organizationIdValue : undefined,
      ...properties
    })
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
