import React, { useMemo } from "react"
import { createRoot } from "react-dom/client"
import { BlockNoteView } from "@blocknote/mantine"
import { useCreateBlockNote } from "@blocknote/react"
// App already loads Inter via Google Fonts; skip BlockNote's bundled .woff pack.
import "@blocknote/mantine/style.css"

function ClarityBlockNoteEditor({ initialContent, blocksInputName, htmlInputName, form }) {
  const editor = useCreateBlockNote({
    initialContent: initialContent?.length ? initialContent : undefined
  })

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
        htmlInput.value = editor.blocksToFullHTML(editor.document)
      } catch (error) {
        console.warn("BlockNote HTML export failed", error)
      }
    }
  }

  React.useEffect(() => {
    syncHiddenFields()
    if (!form) return undefined

    const onSubmit = () => {
      syncHiddenFields()
    }
    form.addEventListener("submit", onSubmit)
    return () => form.removeEventListener("submit", onSubmit)
  }, [editor, blocksInput, htmlInput, form])

  return (
    <div className="clarity-blocknote border rounded bg-white p-2" style={{ minHeight: "16rem" }}>
      <BlockNoteView
        editor={editor}
        theme="light"
        onChange={() => {
          syncHiddenFields()
        }}
      />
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

function mountClarityEditors(root = document) {
  root.querySelectorAll("[data-clarity-editor]").forEach((el) => {
    if (el.dataset.clarityEditorMounted === "true") return

    const blocksInputName = el.dataset.inputName || "document[blocks_json]"
    const htmlInputName = el.dataset.htmlInputName || "document[rendered_html]"
    const initialContent = parseInitialContent(el.dataset.initialContent)
    const form = el.closest("form")
    el.dataset.clarityEditorMounted = "true"

    const reactRoot = createRoot(el)
    reactRoot.render(
      <ClarityBlockNoteEditor
        initialContent={initialContent}
        blocksInputName={blocksInputName}
        htmlInputName={htmlInputName}
        form={form}
      />
    )
    el._clarityEditorRoot = reactRoot
  })
}

function unmountClarityEditors(root = document) {
  root.querySelectorAll("[data-clarity-editor]").forEach((el) => {
    if (el._clarityEditorRoot) {
      el._clarityEditorRoot.unmount()
      delete el._clarityEditorRoot
      delete el.dataset.clarityEditorMounted
    }
  })
}

document.addEventListener("turbo:load", () => mountClarityEditors())
document.addEventListener("DOMContentLoaded", () => mountClarityEditors())
document.addEventListener("turbo:before-cache", () => unmountClarityEditors())
