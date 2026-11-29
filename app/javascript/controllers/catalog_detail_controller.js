import { Controller } from "@hotwired/stimulus"

// The detail dialog of a catalog card (catalog/_card), used only by a lot without a page of
// its own. A click on the backdrop closes it.
export default class extends Controller {
  static targets = ["dialog"]

  open() {
    this.dialogTarget.showModal()
  }

  close() {
    this.dialogTarget.close()
  }

  dismiss(event) {
    if (event.target === this.dialogTarget) this.close()
  }
}
