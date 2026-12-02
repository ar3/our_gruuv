// Tiny boot loader: show HTML preview immediately, then dynamically import the
// heavy BlockNote island. Keeps edit pages interactive while the editor loads.

let editorModulePromise = null
let listenersBound = false

function moduleUrlFromShell(shell) {
  return shell.dataset.clarityEditorModuleUrl
}

function setShellState(shell, { loading, ready, error }) {
  const status = shell.querySelector("[data-clarity-editor-status]")
  const preview = shell.querySelector("[data-clarity-editor-preview]")
  const root = shell.querySelector("[data-clarity-editor]")
  const label = status?.querySelector(".clarity-editor-status__label")
  const hint = status?.querySelector(".clarity-editor-status__hint")
  const spinner = status?.querySelector(".clarity-editor-status__spinner")

  shell.classList.toggle("clarity-editor-shell--loading", !!loading && !ready && !error)
  shell.classList.toggle("clarity-editor-shell--ready", !!ready)
  shell.classList.toggle("clarity-editor-shell--error", !!error)

  if (status) {
    if (error) {
      status.hidden = false
      status.classList.remove("clarity-editor-status--loading")
      status.classList.add("clarity-editor-status--error")
      if (label) label.textContent = error
      if (hint) hint.hidden = true
      if (spinner) spinner.hidden = true
    } else if (loading) {
      status.hidden = false
      status.classList.add("clarity-editor-status--loading")
      status.classList.remove("clarity-editor-status--error")
      if (label) label.textContent = "Loading the editor…"
      if (hint) {
        hint.hidden = false
        hint.textContent = "Preview below — editing unlocks when ready."
      }
      if (spinner) spinner.hidden = false
    } else {
      status.hidden = true
      status.classList.remove("clarity-editor-status--loading", "clarity-editor-status--error")
    }
  }

  if (preview) preview.hidden = !!ready
  if (root) root.hidden = !ready
}

function loadEditorModule(moduleUrl) {
  if (!editorModulePromise) {
    editorModulePromise = import(moduleUrl)
  }
  return editorModulePromise
}

async function bootShell(shell) {
  if (shell.dataset.clarityEditorBooting === "true" || shell.dataset.clarityEditorReady === "true") {
    return
  }

  const moduleUrl = moduleUrlFromShell(shell)
  if (!moduleUrl) {
    setShellState(shell, { loading: false, ready: false, error: "Editor module URL missing." })
    return
  }

  shell.dataset.clarityEditorBooting = "true"
  setShellState(shell, { loading: true, ready: false, error: null })

  try {
    const mod = await loadEditorModule(moduleUrl)
    if (typeof mod.mountClarityEditors !== "function") {
      throw new Error("Editor module did not export mountClarityEditors")
    }
    mod.mountClarityEditors(shell)
    shell.dataset.clarityEditorReady = "true"
    setShellState(shell, { loading: false, ready: true, error: null })
  } catch (error) {
    console.error("Clarity editor failed to load", error)
    setShellState(shell, {
      loading: false,
      ready: false,
      error: "Editor failed to load. Refresh the page to try again."
    })
    delete shell.dataset.clarityEditorBooting
  }
}

function unbootShells(root = document) {
  root.querySelectorAll("[data-clarity-editor-shell]").forEach((shell) => {
    delete shell.dataset.clarityEditorBooting
    delete shell.dataset.clarityEditorReady
    setShellState(shell, { loading: false, ready: false, error: null })
  })

  if (editorModulePromise) {
    editorModulePromise
      .then((mod) => {
        if (typeof mod.unmountClarityEditors === "function") {
          mod.unmountClarityEditors(root)
        }
      })
      .catch(() => {})
  }
}

function bootAllShells(root = document) {
  root.querySelectorAll("[data-clarity-editor-shell]").forEach((shell) => {
    bootShell(shell)
  })
}

function bindListeners() {
  if (listenersBound) return
  listenersBound = true

  document.addEventListener("turbo:load", () => bootAllShells())
  document.addEventListener("turbo:render", () => bootAllShells())
  document.addEventListener("DOMContentLoaded", () => bootAllShells())
  document.addEventListener("turbo:before-cache", () => unbootShells())
}

bindListeners()
bootAllShells()
