import { Controller } from "@hotwired/stimulus"

// Aufstellung: Sofortsuche und Schnellfilter. Der Filter steckt als Wert am Element,
// die Zeilen werden über CSS ausgeblendet (siehe application.css), das übersteht Turbo-Updates.
export default class extends Controller {
  static targets = ["query", "row", "empty"]
  static values = { filter: { type: String, default: "all" } }

  filter({ params: { name } }) {
    this.filterValue = name
  }

  filterValueChanged() {
    this.refresh()
  }

  search() {
    const words = this.queryTarget.value.toLowerCase().split(/\s+/).filter(Boolean)
    this.rowTargets.forEach((row) => {
      row.hidden = !words.every((word) => row.dataset.search.includes(word))
    })
    this.refresh()
  }

  refresh() {
    if (!this.hasEmptyTarget) return
    const visible = this.rowTargets.some((row) => row.getClientRects().length > 0)
    this.emptyTarget.hidden = visible
  }
}
