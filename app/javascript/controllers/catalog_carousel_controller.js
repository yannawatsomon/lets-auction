import { Controller } from "@hotwired/stimulus"

// The home page stage (catalog/_highlights): one slide per highlighted lot, each as wide as the
// track. The arrows and thumbnails scroll to a slide, and scrolling marks the thumbnail. The lot
// in view is kept in the current value, which the catalog refresh copies to the new stage.
export default class extends Controller {
  static targets = ["track", "controls", "slide", "thumb"]
  static values = { current: String }

  connect() {
    if (!this.hasTrackTarget) return
    this.controlsTarget.hidden = false
    if (this.hasCurrentValue) this.show(this.currentValue, "instant")
  }

  previous() { this.scroll(-1) }
  next() { this.scroll(1) }

  select(event) { this.show(event.currentTarget.dataset.lot, this.motion()) }

  scroll(direction) {
    this.trackTarget.scrollBy({
      left: direction * this.trackTarget.clientWidth,
      behavior: this.motion()
    })
  }

  // Scrolls to a lot's slide; a lot no longer on the stage leaves it where it is.
  show(lot, behavior) {
    const index = this.slideTargets.findIndex(slide => slide.dataset.lot === lot)
    if (index < 0) return
    this.trackTarget.scrollTo({ left: index * this.trackTarget.clientWidth, behavior })
    this.mark(lot)
  }

  sync() {
    const width = this.trackTarget.clientWidth
    if (!width) return
    const slide = this.slideTargets[Math.round(this.trackTarget.scrollLeft / width)]
    if (slide) this.mark(slide.dataset.lot)
  }

  mark(lot) {
    this.currentValue = lot
    this.thumbTargets.forEach(thumb => thumb.setAttribute("aria-pressed", String(thumb.dataset.lot === lot)))
  }

  motion() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches ? "instant" : "smooth"
  }
}
