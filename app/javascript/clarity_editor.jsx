import React, { useEffect, useMemo, useState } from "react"
import { createRoot } from "react-dom/client"
import {
  BlockNoteSchema,
  defaultBlockSpecs,
  filterSuggestionItems
} from "@blocknote/core"
import { BlockNoteView } from "@blocknote/mantine"
import {
  createReactBlockSpec,
  getDefaultReactSlashMenuItems,
  SuggestionMenuController,
  useCreateBlockNote
} from "@blocknote/react"
import "@blocknote/mantine/style.css"

function csrfToken() {
  return document.querySelector("meta[name='csrf-token']")?.getAttribute("content")
}

async function uploadClarityImage(uploadUrl, file) {
  if (!uploadUrl) {
    throw new Error("Upload URL is not configured")
  }

  const body = new FormData()
  body.append("file", file)

  const response = await fetch(uploadUrl, {
    method: "POST",
    headers: {
      "X-CSRF-Token": csrfToken() || "",
      Accept: "application/json"
    },
    credentials: "same-origin",
    body
  })

  const payload = await response.json().catch(() => ({}))
  if (!response.ok || !payload.url) {
    throw new Error(payload.error || "Image upload failed")
  }
  return payload.url
}

function IframePreview({ url, height }) {
  return (
    <iframe
      src={url}
      title="Embedded content"
      loading="lazy"
      referrerPolicy="no-referrer-when-downgrade"
      className="clarity-iframe-frame"
      style={{
        width: "100%",
        height: `${height}px`,
        border: "1px solid #dee2e6",
        borderRadius: "0.375rem",
        background: "#fff"
      }}
    />
  )
}

// BlockNote's blocksToFullHTML serializes the live React render (not toExternalHTML).
// Mark editor-only chrome so we can strip it before saving rendered_html.
// Toggle frames use dead <button>s after serialize; convert to <details>/<summary>
// (BlockNote external-HTML practice) so the static reader can expand/collapse.
function convertToggleWrappersToDetails(root) {
  const wrappers = Array.from(root.querySelectorAll("div.bn-toggle-wrapper")).reverse()
  wrappers.forEach((wrapper) => {
    const slot = wrapper.querySelector(":scope > .bn-toggle-slot") || wrapper
    const content = slot.querySelector(":scope > .bn-block-content")
    if (!content) return

    const children = slot.querySelector(":scope > .bn-block-group")
    const details = document.createElement("details")
    details.className = "clarity-bn-toggle"
    const summary = document.createElement("summary")
    summary.className = "clarity-bn-toggle__summary"
    summary.appendChild(content)
    details.appendChild(summary)
    if (children) details.appendChild(children)
    wrapper.replaceWith(details)
  })

  // Collapsed on each visit — do not persist open state in published HTML.
  root.querySelectorAll("details").forEach((details) => {
    details.removeAttribute("open")
    if (!details.classList.contains("clarity-bn-toggle")) {
      details.classList.add("clarity-bn-toggle")
    }
    const summary = details.querySelector(":scope > summary")
    if (summary && !summary.classList.contains("clarity-bn-toggle__summary")) {
      summary.classList.add("clarity-bn-toggle__summary")
    }
  })
}

function stripClarityEditorChrome(html) {
  if (!html || typeof DOMParser === "undefined") return html
  try {
    const doc = new DOMParser().parseFromString(html, "text/html")
    doc.querySelectorAll("[data-clarity-editor-chrome]").forEach((el) => el.remove())
    doc.querySelectorAll("button").forEach((el) => el.remove())
    const root = doc.body.querySelector(":scope > .bn-block-group") || doc.body.firstElementChild
    if (root) convertToggleWrappersToDetails(root)
    return root ? root.outerHTML : doc.body.innerHTML
  } catch (_error) {
    return html
  }
}

function IframeBlockView(props) {
  const url = props.block.props.url || ""
  const height = Number(props.block.props.height) || 480
  const embedSearchUrl = props.editor.clarityEmbedSearchUrl
  const editable = props.editor.isEditable !== false
  const [draftUrl, setDraftUrl] = useState(url)
  const [editing, setEditing] = useState(!url)
  const [query, setQuery] = useState("")
  const [results, setResults] = useState([])
  const [searching, setSearching] = useState(false)
  const [error, setError] = useState(null)

  useEffect(() => {
    setDraftUrl(url)
    if (!url) setEditing(true)
  }, [url])

  // AJAX OG search only — never preload the catalog. Debounced + abortable.
  useEffect(() => {
    if (!editing || !embedSearchUrl || query.trim().length < 2) {
      setResults([])
      setSearching(false)
      return undefined
    }

    const controller = new AbortController()
    const handle = window.setTimeout(async () => {
      setSearching(true)
      setError(null)
      try {
        const response = await fetch(
          `${embedSearchUrl}?q=${encodeURIComponent(query.trim())}`,
          {
            headers: { Accept: "application/json" },
            credentials: "same-origin",
            signal: controller.signal
          }
        )
        const payload = await response.json().catch(() => ({ results: [] }))
        if (!response.ok) {
          throw new Error(payload.error || "Search failed")
        }
        setResults(Array.isArray(payload.results) ? payload.results : [])
      } catch (err) {
        if (err.name === "AbortError") return
        setError(err.message || "Search failed")
        setResults([])
      } finally {
        setSearching(false)
      }
    }, 300)

    return () => {
      window.clearTimeout(handle)
      controller.abort()
    }
  }, [query, embedSearchUrl, editing])

  const applyUrl = (nextUrl) => {
    const trimmed = nextUrl.trim()
    props.editor.updateBlock(props.block, {
      type: "iframe",
      props: { url: trimmed, height }
    })
    setDraftUrl(trimmed)
    if (trimmed) setEditing(false)
  }

  const grouped = useMemo(() => {
    const map = new Map()
    results.forEach((row) => {
      const key = row.type_label || row.type || "Other"
      if (!map.has(key)) map.set(key, [])
      map.get(key).push(row)
    })
    return Array.from(map.entries())
  }, [results])

  // Applied state: iframe only in exported HTML; Edit control is editor chrome.
  if (url && !editing) {
    return (
      <div className="clarity-iframe-block">
        {editable ? (
          <div
            className="d-flex justify-content-end mb-2"
            data-clarity-editor-chrome="true"
            contentEditable={false}
          >
            <button
              type="button"
              className="btn btn-sm btn-outline-secondary"
              onClick={() => setEditing(true)}
            >
              Edit embed
            </button>
          </div>
        ) : null}
        <IframePreview url={url} height={height} />
      </div>
    )
  }

  return (
    <div className="clarity-iframe-block">
      <div
        className="border rounded p-3 bg-light mb-2"
        data-clarity-editor-chrome="true"
        contentEditable={false}
      >
        <div className="fw-semibold mb-2">Embed (iframe)</div>
        <div className="row g-2 align-items-end mb-2">
          <div className="col">
            <label className="form-label small mb-1">URL</label>
            {/* type=text: OG picker paths are relative and fail native type=url validation,
                which silently blocked the parent Save Document submit. */}
            <input
              className="form-control form-control-sm"
              type="text"
              inputMode="url"
              autoComplete="off"
              value={draftUrl}
              placeholder="https://… or /organizations/…?embed=1"
              onChange={(event) => setDraftUrl(event.target.value)}
              onKeyDown={(event) => {
                if (event.key === "Enter") {
                  event.preventDefault()
                  applyUrl(draftUrl)
                }
              }}
            />
          </div>
          <div className="col-auto">
            <button
              type="button"
              className="btn btn-sm btn-outline-primary"
              onClick={() => applyUrl(draftUrl)}
            >
              Apply URL
            </button>
          </div>
        </div>

        {embedSearchUrl ? (
          <div className="mb-2">
            <label className="form-label small mb-1">Pick OG asset</label>
            <input
              className="form-control form-control-sm"
              type="search"
              value={query}
              placeholder="Type 2+ characters to search…"
              onChange={(event) => setQuery(event.target.value)}
            />
            {query.trim().length > 0 && query.trim().length < 2 ? (
              <div className="small text-muted mt-1">Keep typing to search…</div>
            ) : null}
            {searching ? <div className="small text-muted mt-1">Searching…</div> : null}
            {error ? <div className="small text-danger mt-1">{error}</div> : null}
            {!searching && query.trim().length >= 2 && grouped.length === 0 ? (
              <div className="small text-muted mt-1">No matches.</div>
            ) : null}
            {grouped.length > 0 ? (
              <div className="clarity-iframe-picker border rounded bg-white mt-2 p-2" style={{ maxHeight: "14rem", overflow: "auto" }}>
                {grouped.map(([label, rows]) => (
                  <div key={label} className="mb-2">
                    <div className="small text-muted text-uppercase mb-1">{label}</div>
                    <div className="list-group list-group-flush">
                      {rows.map((row) => (
                        <button
                          key={`${row.type}-${row.id}`}
                          type="button"
                          className="list-group-item list-group-item-action py-1 px-2"
                          onClick={() => {
                            applyUrl(row.url)
                            setQuery("")
                            setResults([])
                          }}
                        >
                          {row.label}
                        </button>
                      ))}
                    </div>
                  </div>
                ))}
              </div>
            ) : null}
          </div>
        ) : null}

        {!url ? (
          <div className="small text-muted">Paste a URL or search for an OG asset to embed.</div>
        ) : null}
      </div>

      {url ? <IframePreview url={url} height={height} /> : null}
    </div>
  )
}

const createIframeBlock = createReactBlockSpec(
  {
    type: "iframe",
    propSchema: {
      url: { default: "" },
      height: { default: 480 }
    },
    content: "none"
  },
  {
    render: (props) => <IframeBlockView {...props} />,
    toExternalHTML: (props) => {
      const url = props.block.props.url
      const height = Number(props.block.props.height) || 480
      if (!url) return <div />
      return (
        <iframe
          className="clarity-iframe-frame"
          src={url}
          title="Embedded content"
          loading="lazy"
          referrerPolicy="no-referrer-when-downgrade"
          style={{
            width: "100%",
            height: `${height}px`,
            border: "1px solid #dee2e6",
            borderRadius: "0.375rem"
          }}
        />
      )
    }
  }
)

const claritySchema = BlockNoteSchema.create({
  blockSpecs: {
    ...defaultBlockSpecs,
    iframe: createIframeBlock()
  }
})

function insertIframeItem(editor) {
  return {
    title: "Embed / iframe",
    subtext: "Paste a URL or pick an OG asset",
    aliases: ["iframe", "embed", "og"],
    group: "Embed",
    onItemClick: () => {
      editor.insertBlocks(
        [{ type: "iframe", props: { url: "", height: 480 } }],
        editor.getTextCursorPosition().block,
        "after"
      )
    }
  }
}

function slashMenuItemsWithEmbed(editor) {
  const items = getDefaultReactSlashMenuItems(editor)
  const embedItem = insertIframeItem(editor)
  const lastHeadingIndex = items.findLastIndex((item) => item.group === "Headings")
  if (lastHeadingIndex >= 0) {
    items.splice(lastHeadingIndex + 1, 0, embedItem)
    return items
  }
  return [embedItem, ...items]
}

function setAutosaveStatus(form, message, isError = false) {
  const status = form?.querySelector("[data-clarity-autosave-status]")
  if (!status) return
  status.textContent = message
  status.classList.toggle("text-danger", !!isError)
  status.classList.toggle("text-muted", !isError)
}

async function autosaveDraft(form) {
  const url = form?.dataset?.clarityAutosaveUrl
  if (!url || form.dataset.clarityAutosaveInFlight === "true") return

  form.dataset.clarityAutosaveInFlight = "true"
  setAutosaveStatus(form, "Saving draft…")

  try {
    const body = new FormData(form)
    // Rails expects PATCH authenticity
    body.set("_method", "patch")
    const response = await fetch(url, {
      method: "POST",
      headers: {
        "X-CSRF-Token": csrfToken() || "",
        Accept: "application/json"
      },
      credentials: "same-origin",
      body
    })
    const payload = await response.json().catch(() => ({}))
    if (!response.ok || !payload.ok) {
      throw new Error(payload.error || "Draft autosave failed")
    }
    setAutosaveStatus(
      form,
      payload.conflict
        ? "Draft saved — published version changed while you were editing."
        : "Draft saved privately — readers still see the last published version."
    )
    syncDraftActionButtons(form, !!payload.dirty)
  } catch (error) {
    console.warn("Clarity draft autosave failed", error)
    setAutosaveStatus(form, error.message || "Draft autosave failed", true)
  } finally {
    delete form.dataset.clarityAutosaveInFlight
  }
}

function syncDraftActionButtons(form, dirty) {
  form.dataset.clarityDraftDirty = dirty ? "true" : "false"
  const reviewDisabled = form.querySelector("[data-clarity-review-disabled]")
  const reviewEnabled = form.querySelector("[data-clarity-review-enabled]")
  const discardDisabled = form.querySelector("[data-clarity-discard-disabled]")
  const discardEnabled = form.querySelector("[data-clarity-discard-enabled]")

  if (reviewDisabled && reviewEnabled) {
    reviewDisabled.classList.toggle("d-none", dirty)
    reviewEnabled.classList.toggle("d-none", !dirty)
  }
  if (discardDisabled && discardEnabled) {
    discardDisabled.classList.toggle("d-none", dirty)
    discardEnabled.classList.toggle("d-none", !dirty)
  }
}

function ClarityBlockNoteEditor({
  initialContent,
  blocksInputName,
  htmlInputName,
  form,
  uploadUrl,
  embedSearchUrl,
  enableAutosave
}) {
  const editor = useCreateBlockNote({
    schema: claritySchema,
    initialContent: initialContent?.length ? initialContent : undefined,
    uploadFile: uploadUrl
      ? async (file) => uploadClarityImage(uploadUrl, file)
      : undefined
  })

  editor.clarityEmbedSearchUrl = embedSearchUrl

  const blocksInput = useMemo(() => {
    return document.querySelector(`input[name="${blocksInputName}"]`)
  }, [blocksInputName])

  const htmlInput = useMemo(() => {
    return document.querySelector(`input[name="${htmlInputName}"]`)
  }, [htmlInputName])

  const syncHiddenFields = () => {
    if (blocksInput) {
      blocksInput.value = JSON.stringify(editor.document)
    }
    if (htmlInput) {
      try {
        // Full HTML uses the live React render; strip editor-only chrome (e.g. Edit embed).
        htmlInput.value = stripClarityEditorChrome(editor.blocksToFullHTML(editor.document))
      } catch (error) {
        console.warn("BlockNote HTML export failed", error)
      }
    }
  }

  React.useEffect(() => {
    syncHiddenFields()
    if (!form) return undefined

    const onSubmit = (event) => {
      if (enableAutosave) {
        // Edit page: fields autosave; publish happens on the review page.
        event.preventDefault()
        syncHiddenFields()
        return
      }
      syncHiddenFields()
    }
    form.addEventListener("submit", onSubmit)

    let autosaveTimer = null
    const queueAutosave = () => {
      if (!enableAutosave) return
      window.clearTimeout(autosaveTimer)
      autosaveTimer = window.setTimeout(() => {
        syncHiddenFields()
        autosaveDraft(form)
      }, 800)
    }

    const onFieldInput = (event) => {
      if (!event.target.closest("[data-clarity-autosave-field], #document_kind_picker, .clarity-kind-picker")) {
        // still allow title/owner marked fields + kind radios
      }
      if (
        event.target.matches("[data-clarity-autosave-field], [name='document[kind]'], [name='document[title]'], [name='document[owner_key]'], [name='document[viewer_key]']") ||
        event.target.closest("[data-clarity-autosave-field]")
      ) {
        queueAutosave()
      }
    }

    if (enableAutosave) {
      form.addEventListener("input", onFieldInput)
      form.addEventListener("change", onFieldInput)
    }

    return () => {
      form.removeEventListener("submit", onSubmit)
      form.removeEventListener("input", onFieldInput)
      form.removeEventListener("change", onFieldInput)
      window.clearTimeout(autosaveTimer)
    }
  }, [editor, blocksInput, htmlInput, form, enableAutosave])

  return (
    <div className="clarity-blocknote border rounded bg-white p-2" style={{ minHeight: "16rem" }}>
      <BlockNoteView
        editor={editor}
        theme="light"
        slashMenu={false}
        onChange={() => {
          syncHiddenFields()
          if (enableAutosave && form) {
            if (form._clarityAutosaveTimer) window.clearTimeout(form._clarityAutosaveTimer)
            form._clarityAutosaveTimer = window.setTimeout(() => autosaveDraft(form), 800)
          }
        }}
      >
        <SuggestionMenuController
          triggerCharacter="/"
          getItems={async (query) =>
            filterSuggestionItems(slashMenuItemsWithEmbed(editor), query)
          }
        />
      </BlockNoteView>
    </div>
  )
}

function parseInitialContent(raw) {
  if (!raw) return undefined
  try {
    const parsed = JSON.parse(raw)
    return Array.isArray(parsed) && parsed.length > 0 ? parsed : undefined
  } catch (_error) {
    return undefined
  }
}

export function mountClarityEditors(root = document) {
  root.querySelectorAll("[data-clarity-editor]").forEach((el) => {
    if (el.dataset.clarityEditorMounted === "true") return

    const blocksInputName = el.dataset.inputName || "document[blocks_json]"
    const htmlInputName = el.dataset.htmlInputName || "document[rendered_html]"
    const initialContent = parseInitialContent(el.dataset.initialContent)
    const uploadUrl = el.dataset.uploadUrl
    const embedSearchUrl = el.dataset.embedSearchUrl
    const enableAutosave = el.dataset.autosave === "true"
    const form = el.closest("form")
    el.dataset.clarityEditorMounted = "true"
    el.hidden = false

    try {
      const reactRoot = createRoot(el)
      reactRoot.render(
        <ClarityBlockNoteEditor
          initialContent={initialContent}
          blocksInputName={blocksInputName}
          htmlInputName={htmlInputName}
          form={form}
          uploadUrl={uploadUrl}
          embedSearchUrl={embedSearchUrl}
          enableAutosave={enableAutosave}
        />
      )
      el._clarityEditorRoot = reactRoot
    } catch (error) {
      delete el.dataset.clarityEditorMounted
      console.error("Clarity BlockNote mount failed", error)
    }
  })
}

export function unmountClarityEditors(root = document) {
  root.querySelectorAll("[data-clarity-editor]").forEach((el) => {
    if (el._clarityEditorRoot) {
      el._clarityEditorRoot.unmount()
      delete el._clarityEditorRoot
      delete el.dataset.clarityEditorMounted
    }
  })
}
