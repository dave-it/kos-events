import { Controller } from "@hotwired/stimulus"

// Zeile mit mehreren Feldern in verschiedenen Zellen: Die Felder gehören über das form-Attribut
// zu einem Formular. Sobald eines geändert wird, geht das Formular ab.
export default class extends Controller {
  static values = { form: String }

  submit() {
    document.getElementById(this.formValue)?.requestSubmit()
  }
}
