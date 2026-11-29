import { Controller } from "@hotwired/stimulus"
import { CatalogRefreshLoop } from "catalog_refresh_loop"

// Keeps the catalog current (docs/decision/product-catalog.md): every 30 seconds it fetches the
// same URL and replaces each "results" region (the home page stage and the lists). It waits while
// the page is hidden, a dialog is open or focus is inside a region.
export default class extends Controller {
  static targets = ["results", "updatedAt", "error", "retry"]
  static values = { url: String, enabled: { type: Boolean, default: true } }

  connect() {
    if (!this.enabledValue) return
    this.loop = new CatalogRefreshLoop({
      canRefresh: () => this.canRefresh(),
      refresh: signal => this.load(signal),
      onFailure: () => this.showFailure()
    })
    this.visibilityHandler = () => {
      if (document.hidden) {
        this.loop.stop()
      } else {
        this.loop.start()
        void this.loop.run()
      }
    }
    document.addEventListener("visibilitychange", this.visibilityHandler)
    if (!document.hidden) this.loop.start()
  }

  disconnect() {
    this.loop?.stop()
    if (this.visibilityHandler) document.removeEventListener("visibilitychange", this.visibilityHandler)
  }

  canRefresh() {
    return this.element.isConnected && !document.hidden &&
      !this.element.querySelector("dialog[open]") &&
      !this.resultsTargets.some(target => target.contains(document.activeElement))
  }

  retry() {
    void this.loop?.run()
  }

  async load(signal) {
    const url = new URL(this.urlValue, window.location.href)
    if (url.origin !== window.location.origin) throw new Error("Invalid catalog refresh origin")
    const response = await fetch(url, {
      headers: { Accept: "text/html" }, credentials: "same-origin", cache: "no-store", signal
    })
    if (!response.ok) throw new Error(`Catalog refresh HTTP ${response.status}`)
    const html = await response.text()
    if (signal.aborted || !this.canRefresh()) return
    const page = new DOMParser().parseFromString(html, "text/html")
    const results = page.querySelectorAll("[data-catalog-refresh-target='results']")
    const updatedAt = page.querySelector("time[data-catalog-refresh-target='updatedAt']")
    const targets = [...this.resultsTargets]
    if (!results.length || results.length !== targets.length || !updatedAt) {
      throw new Error("Incomplete catalog refresh response")
    }
    const scroll = { left: window.scrollX, top: window.scrollY }
    targets.forEach((target, index) => {
      const next = document.importNode(results[index], true)
      this.keepChosenSlide(target, next)
      target.replaceWith(next)
    })
    this.updatedAtTarget.dateTime = updatedAt.dateTime
    this.updatedAtTarget.textContent = updatedAt.textContent
    this.errorTarget.hidden = true
    this.retryTarget.hidden = true
    // Results are now the first page, so a later reload must use the same state.
    history.replaceState(history.state, "", `${url.pathname}${url.search}${window.location.hash}`)
    window.scrollTo(scroll.left, scroll.top)
  }

  // The new stage starts at the lot the visitor had in view (catalog_carousel_controller.js).
  keepChosenSlide(from, to) {
    const name = "data-catalog-carousel-current-value"
    const chosen = from.querySelector(`[${name}]`)?.getAttribute(name)
    if (chosen) to.querySelector("[data-controller~='catalog-carousel']")?.setAttribute(name, chosen)
  }

  showFailure() {
    this.errorTarget.hidden = false
    this.retryTarget.hidden = false
  }
}
