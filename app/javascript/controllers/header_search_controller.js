import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "dropdown", "placeholder"]
  static values = {
    suggestionsUrl: String,
    searchUrl: String,
    recentsUrl: String,
    removeUrl: String,
    clearUrl: String,
    hidden: Boolean
  }

  connect() {
    this.activeIndex = -1
    this.items = []
    this.timer = null
    this.requestId = 0
    this.recents = null
    this.onKey = (event) => this.shortcut(event)
    this.onPointer = (event) => this.dismiss(event)
    document.addEventListener("keydown", this.onKey)
    document.addEventListener("click", this.onPointer)
    this.syncPlaceholder()
  }

  disconnect() {
    document.removeEventListener("keydown", this.onKey)
    document.removeEventListener("click", this.onPointer)
    clearTimeout(this.timer)
  }

  shortcut(event) {
    if (!(event.metaKey || event.ctrlKey) || event.key.toLowerCase() !== "k") return
    event.preventDefault()
    if (this.hiddenValue) {
      const pageField = document.getElementById("search-page-query")
      pageField?.focus()
      pageField?.select()
      return
    }
    if (this.hasInputTarget) {
      this.inputTarget.focus()
      this.inputTarget.select()
    }
  }

  syncPlaceholder() {
    if (!this.hasPlaceholderTarget || !this.hasInputTarget) return
    this.placeholderTarget.classList.toggle("is-hidden", this.inputTarget.value.length > 0)
  }

  focused() {
    this.syncPlaceholder()
    const query = this.inputTarget.value.trim()
    if (query.length < 3) {
      this.showRecents()
      return
    }
    this.typed()
  }

  typed() {
    this.syncPlaceholder()
    clearTimeout(this.timer)
    const query = this.inputTarget.value.trim()
    if (query.length < 3) {
      this.showRecents()
      return
    }
    this.timer = setTimeout(() => this.fetchHits(query), 200)
  }

  async showRecents() {
    if (!this.hasRecentsUrlValue) return
    const query = this.inputTarget.value.trim()
    const requestId = ++this.requestId
    if (!this.recents) {
      const url = new URL(this.recentsUrlValue, window.location.origin)
      url.searchParams.set("current", window.location.pathname + window.location.search)
      const response = await fetch(url, { headers: { Accept: "application/json" } })
      if (!response.ok || requestId !== this.requestId) return
      this.recents = await response.json()
    }
    if (this.inputTarget.value.trim() !== query) return
    this.renderRecents(this.recents, query)
  }

  renderRecents(data, query) {
    this.dropdownTarget.innerHTML = ""
    this.items = []
    this.activeIndex = -1
    const needle = query.toLowerCase()
    const matches = (text) => !needle || text.toString().toLowerCase().includes(needle)

    const searches = (data.recent_searches || []).filter((item) => matches(item.query))
    const pages = (data.recent_pages || []).filter((item) => matches(item.title))
    const asks = (data.recent_ask_ogs || []).filter((item) => matches(item.title))

    if (searches.length) {
      this.addRecentHeading("Recent searches", true)
      searches.forEach((item) => {
        const row = document.createElement("div")
        row.className = "header-search-recent-row"
        const link = document.createElement("a")
        link.href = item.url
        link.className = "header-search-hit"
        link.setAttribute("role", "option")
        const title = document.createElement("span")
        title.className = "header-search-hit-title"
        title.textContent = item.query
        link.appendChild(title)
        const remove = document.createElement("button")
        remove.type = "button"
        remove.className = "header-search-recent-remove"
        remove.setAttribute("aria-label", `Remove recent search ${item.query}`)
        remove.textContent = "Remove"
        remove.addEventListener("click", (event) => {
          event.preventDefault()
          event.stopPropagation()
          this.removeRecent(item.query)
        })
        row.appendChild(link)
        row.appendChild(remove)
        this.dropdownTarget.appendChild(row)
        this.items.push(link)
      })
    }

    if (pages.length) {
      this.addRecentHeading("Recently visited")
      pages.forEach((item) => this.addRecentLink(item.url, item.title, "Page"))
    }

    if (asks.length) {
      this.addRecentHeading("Recent Ask OG")
      asks.forEach((item) => this.addRecentLink(item.url, item.title, "Ask OG"))
    }

    if (this.items.length === 0) {
      this.close()
      return
    }

    this.dropdownTarget.classList.remove("d-none")
  }

  addRecentHeading(label, withClear = false) {
    const heading = document.createElement("div")
    heading.className = "header-search-recent-heading"
    const text = document.createElement("span")
    text.textContent = label
    heading.appendChild(text)
    if (withClear) {
      const clear = document.createElement("button")
      clear.type = "button"
      clear.className = "header-search-recent-clear"
      clear.textContent = "Clear"
      clear.addEventListener("click", (event) => {
        event.preventDefault()
        this.clearRecents()
      })
      heading.appendChild(clear)
    }
    this.dropdownTarget.appendChild(heading)
  }

  addRecentLink(url, title, type) {
    const link = document.createElement("a")
    link.href = url
    link.className = "header-search-hit"
    link.setAttribute("role", "option")
    const titleNode = document.createElement("span")
    titleNode.className = "header-search-hit-title"
    titleNode.textContent = title
    const typeNode = document.createElement("span")
    typeNode.className = "header-search-hit-type"
    typeNode.textContent = type
    link.appendChild(titleNode)
    link.appendChild(typeNode)
    this.dropdownTarget.appendChild(link)
    this.items.push(link)
  }

  csrfToken() {
    return document.querySelector("meta[name='csrf-token']")?.content
  }

  async removeRecent(query) {
    const url = new URL(this.removeUrlValue, window.location.origin)
    url.searchParams.set("query", query)
    await fetch(url, {
      method: "DELETE",
      headers: { Accept: "application/json", "X-CSRF-Token": this.csrfToken() }
    })
    this.recents = null
    this.showRecents()
  }

  async clearRecents() {
    await fetch(this.clearUrlValue, {
      method: "DELETE",
      headers: { Accept: "application/json", "X-CSRF-Token": this.csrfToken() }
    })
    this.recents = null
    this.showRecents()
  }

  async fetchHits(query) {
    const requestId = ++this.requestId
    const url = new URL(this.suggestionsUrlValue, window.location.origin)
    url.searchParams.set("q", query)
    const response = await fetch(url, { headers: { Accept: "application/json" } })
    if (!response.ok || requestId !== this.requestId) return
    const data = await response.json()
    if (this.inputTarget.value.trim() !== query) return
    this.render(data)
  }

  render(data) {
    this.dropdownTarget.innerHTML = ""
    this.items = []
    this.activeIndex = -1

    if (!data.hits || data.hits.length === 0) {
      const empty = document.createElement("div")
      empty.className = "header-search-empty px-3 py-2 text-muted small"
      empty.textContent = "Nothing matched"
      this.dropdownTarget.appendChild(empty)
    } else {
      data.hits.forEach((hit) => {
        const link = document.createElement("a")
        link.href = hit.url
        link.className = "header-search-hit"
        link.setAttribute("role", "option")
        const title = document.createElement("span")
        title.className = "header-search-hit-title"
        if (hit.title_html) {
          title.innerHTML = hit.title_html
        } else {
          title.textContent = hit.title
        }
        const type = document.createElement("span")
        type.className = "header-search-hit-type"
        type.textContent = hit.type
        link.appendChild(title)
        link.appendChild(type)
        this.dropdownTarget.appendChild(link)
        this.items.push(link)
      })

      if (data.remaining_count > 0) {
        const more = document.createElement("a")
        more.href = data.search_url
        more.className = "header-search-action"
        more.setAttribute("role", "option")
        const noun = data.remaining_count === 1 ? "other hit" : "other hits"
        more.textContent = `or view the ${data.remaining_count} ${noun}`
        this.dropdownTarget.appendChild(more)
        this.items.push(more)
      }
    }

    const ask = document.createElement("a")
    ask.href = data.ask_og_url
    ask.className = "header-search-action"
    ask.setAttribute("role", "option")
    const icon = document.createElement("i")
    icon.className = "bi bi-stars me-1"
    icon.setAttribute("aria-hidden", "true")
    ask.appendChild(icon)
    ask.appendChild(document.createTextNode("or Ask OG"))
    this.dropdownTarget.appendChild(ask)
    this.items.push(ask)

    this.dropdownTarget.classList.remove("d-none")
  }

  keydown(event) {
    if (event.key === "Escape") {
      this.close()
      return
    }
    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      if (this.dropdownTarget.classList.contains("d-none") || this.items.length === 0) return
      event.preventDefault()
      const delta = event.key === "ArrowDown" ? 1 : -1
      this.activeIndex = (this.activeIndex + delta + this.items.length) % this.items.length
      this.items.forEach((item, index) => item.classList.toggle("is-active", index === this.activeIndex))
      this.items[this.activeIndex]?.scrollIntoView({ block: "nearest" })
      return
    }
    if (event.key === "Enter" && this.activeIndex >= 0 && this.items[this.activeIndex]) {
      event.preventDefault()
      this.items[this.activeIndex].click()
    }
  }

  submit(event) {
    if (this.activeIndex >= 0 && this.items[this.activeIndex]) {
      event.preventDefault()
      this.items[this.activeIndex].click()
    }
  }

  dismiss(event) {
    if (!this.element.contains(event.target)) this.close()
  }

  close() {
    if (!this.hasDropdownTarget) return
    this.dropdownTarget.classList.add("d-none")
    this.dropdownTarget.innerHTML = ""
    this.items = []
    this.activeIndex = -1
  }
}
