import { Controller } from "@hotwired/stimulus"
import consumer from "channels/consumer" // Import ActionCable consumer

export default class extends Controller {
  static values = {
    updateInterval: Number, // e.g., 180000 ms (3 minutes)
    reauthToken: String,    // Passed from flash via data attribute
    sessionEnded: String,   // Passed from flash via data attribute
    currentUserId: String,
  }

  connect() {
    console.log("Presence controller connected");
    this.reauthTokenSent = false; // Flag to ensure token is sent only once

    // Handle explicit session end signal (logout)
    if (this.sessionEndedValue === "true") {
      console.log("Logout detected, forcing WebSocket disconnect/reconnect.");
      this.disconnectSubscription();
      if (consumer.connection.isOpen()) {
        consumer.disconnect();
      }
      // Reconnect after a short delay to ensure clean state
      setTimeout(() => {
        console.log("Re-establishing presence subscription after logout.");
        this.startSubscriptionAndPinging();
      }, 250);
    } else {
      this.startSubscriptionAndPinging();
    }
  }

  disconnect() {
    console.log("Presence controller disconnected");
    this.stopPinging();
    this.disconnectSubscription();
  }

  startSubscriptionAndPinging() {
    if (this.currentUserIdValue) { // Only subscribe/ping if logged in
      this.subscribeToActionCable();
      this.startPinging();
    } else {
      console.log("No user logged in, skipping presence pinging.");
      this.subscribeToActionCable(); // Still subscribe to receive broadcasts for others
    }
  }

  subscribeToActionCable() {
    if (this.channel) {
      console.log("Already subscribed to PresenceChannel");
      return;
    }

    console.log("Subscribing to PresenceChannel...");
    // Create subscription directly without stimulus-actioncable for simplicity here
    this.channel = consumer.subscriptions.create("PresenceChannel", {
      connected: this._cableConnected.bind(this),
      disconnected: this._cableDisconnected.bind(this),
      received: this._cableReceived.bind(this), // Optional: if channel sends direct messages
    });
  }

  disconnectSubscription() {
    if (this.channel) {
      console.log("Unsubscribing from PresenceChannel");
      this.channel.unsubscribe();
      this.channel = null;
    }
  }

  startPinging() {
    if (this.currentUserIdValue && !this.timer) {
      console.log(`Starting presence ping every ${this.updateIntervalValue}ms`);
      // Immediately ping on connect, then start interval
      this.ping();
      this.timer = setInterval(() => {
        this.ping();
      }, this.updateIntervalValue);
    }
  }

  stopPinging() {
    if (this.timer) {
      console.log("Stopping presence ping");
      clearInterval(this.timer);
      this.timer = null;
    }
  }

  ping() {
    if (!this.channel || !this.currentUserIdValue) return; // Don't ping if not connected or logged out

    const path = window.location.pathname;
    const payload = { path: path };

    // Include re-auth token only on the *first* ping after it's available
    if (this.reauthTokenValue && !this.reauthTokenSent) {
      console.log("Presence: Including reauth token in ping.");
      payload.reauth_token = this.reauthTokenValue;
      this.reauthTokenSent = true;
    }

    console.log("Presence: Pinging update_location", payload);
    this.channel.perform('update_location', payload);
  }

  // --- ActionCable Callbacks ---
  _cableConnected() {
    console.log("PresenceChannel via Stimulus: Connected.");
    // Trigger initial ping now that channel is confirmed connected
    if (this.currentUserIdValue) {
      this.ping();
    }
  }

  _cableDisconnected() {
    console.log("PresenceChannel via Stimulus: Disconnected.");
  }

  _cableReceived(data) {
  }
}
