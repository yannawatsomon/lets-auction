import { Controller } from "@hotwired/stimulus"

// Shows a catalog card's drawing when its photo is missing or fails to load (catalog/_card).
export default class extends Controller {
  static targets = ["image", "placeholder"]

  connect() {
    if (this.hasImageTarget && this.imageTarget.complete && this.imageTarget.naturalWidth === 0) {
      this.fallback()
    }
  }

  fallback() {
    if (this.hasImageTarget) this.imageTarget.hidden = true
    this.placeholderTarget.hidden = false
  }
}
