import { Controller } from "@hotwired/stimulus"

// Keeps the selected Quick View document on the library index URL
// so refresh restores the same reader pane.
export default class extends Controller {
  select(event) {
    const url = event.params.indexUrl
    if (url) history.pushState({}, "", url)
  }
}
