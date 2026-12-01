import { Controller } from "@hotwired/stimulus"

// Push-Benachrichtigungen für dieses Gerät an- und ausschalten (Seite "Benachrichtigungen").
// Zustände: loading, unavailable (Server ohne Schlüssel), unsupported, ios_install, denied, off, on.
export default class extends Controller {
  static targets = ["state", "message"]
  static values = { enabled: Boolean, key: String, url: String, testUrl: String }

  connect() {
    this.refresh()
  }

  async refresh() {
    this.show(await this.currentState())
  }

  async currentState() {
    if (!this.enabledValue) return "unavailable"

    const supported = "serviceWorker" in navigator && "PushManager" in window && "Notification" in window
    if (!supported) return /iphone|ipad|ipod/i.test(navigator.userAgent) ? "ios_install" : "unsupported"
    if (Notification.permission === "denied") return "denied"

    const subscription = await this.subscription()
    if (subscription && Notification.permission === "granted") {
      await this.register(subscription) // hält die Adresse des Geräts auf dem Server aktuell
      return "on"
    }
    return "off"
  }

  show(state) {
    this.stateTargets.forEach((el) => el.classList.toggle("hidden", el.dataset.state !== state))
  }

  async enable() {
    if ((await Notification.requestPermission()) !== "granted") return this.refresh()

    const registration = await navigator.serviceWorker.ready
    const subscription = await registration.pushManager.subscribe({
      userVisibleOnly: true,
      applicationServerKey: this.keyBytes()
    })
    await this.register(subscription)
    this.refresh()
  }

  async disable() {
    const subscription = await this.subscription()
    if (subscription) {
      await this.send("DELETE", this.urlValue, { endpoint: subscription.endpoint })
      await subscription.unsubscribe()
    }
    this.refresh()
  }

  async test() {
    const response = await this.send("POST", this.testUrlValue, {})
    this.messageTarget.textContent = response.ok ? this.messageTarget.dataset.sentText : this.messageTarget.dataset.failedText
  }

  async subscription() {
    const registration = await navigator.serviceWorker.ready
    return registration.pushManager.getSubscription()
  }

  register(subscription) {
    return this.send("POST", this.urlValue, subscription.toJSON())
  }

  send(method, url, body) {
    return fetch(url, {
      method,
      headers: {
        "Content-Type": "application/json",
        Accept: "application/json",
        "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content
      },
      body: JSON.stringify(body)
    })
  }

  // Der öffentliche Schlüssel kommt base64url-kodiert, der Browser will Bytes.
  keyBytes() {
    const padded = this.keyValue + "=".repeat((4 - (this.keyValue.length % 4)) % 4)
    const raw = atob(padded.replace(/-/g, "+").replace(/_/g, "/"))
    return Uint8Array.from(raw, (char) => char.charCodeAt(0))
  }
}
