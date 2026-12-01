import { Controller } from "@hotwired/stimulus"

// Sendet das Formular, sobald ein Feld geändert wurde (z. B. die Startnummer).
export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }
}
