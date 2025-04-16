import consumer from "channels/consumer"
import { timeAgoInWords } from "utils/time_helpers"

let presenceChannel = null;

function connectToPresenceChannel() {
  // Disconnect if already connected
  if (presenceChannel) {
    consumer.subscriptions.remove(presenceChannel);
    presenceChannel = null;
  }

  presenceChannel = consumer.subscriptions.create("PresenceChannel", {
    connected() {
      // Called when the subscription is ready for use on the server
      console.log("Connected to PresenceChannel");
      // Initial location update
      this.updateLocation();
      // Periodically update location to keep Redis TTL alive
      this.locationUpdater = setInterval(() => this.updateLocation(), 3 * 60 * 1000); // Every 3 minutes
    },

    disconnected() {
      // Called when the subscription has been terminated by the server
      console.log("Disconnected from PresenceChannel");
      if (this.locationUpdater) {
        clearInterval(this.locationUpdater);
        this.locationUpdater = null;
      }
    },

    received(data) {
      // Called when there's incoming data on the websocket for this channel
      console.log("Received data:", data);
      updateUserStatus(data);
    },

    // Custom action to send data to the backend channel
    updateLocation() {
      this.perform('update_location', { path: window.location.pathname });
    }
  });
}

function updateUserStatus(data) {
  const userRow = document.getElementById(`user-${data.user_id}`);
  if (!userRow) return;

  // Find the specific spans within the row
  const statusIndicatorElement = userRow.querySelector('.StatusIndicator');
  const detailsTextElement = userRow.querySelector('.js-details-text');

  if (!statusIndicatorElement || !detailsTextElement) {
    console.warn("Could not find status/details elements for user:", data.user_id);
    return;
  }

  if (data.status === 'online') {
    // Update Status cell
    statusIndicatorElement.classList.add('StatusIndicator--online');
    statusIndicatorElement.classList.remove('StatusIndicator--offline');

    // Update Details cell
    if (data.current_page) {
      detailsTextElement.innerHTML = `<span class="text-xs text-gray-500 italic">On page: <code class="text-xs text-blue-700 dark:text-blue-400">${escapeHtml(data.current_page)}</code></span>`;
    } else {
      detailsTextElement.innerHTML = `<span class="text-xs text-gray-400 italic">Page unavailable</span>`;
    }
  } else { // Offline
    statusIndicatorElement.classList.remove('StatusIndicator--online');
    statusIndicatorElement.classList.add('StatusIndicator--offline');

    // Update Details cell
    let lastSeenHtml = 'Never';
    if (data.last_seen_at) {
      const timestamp = data.last_seen_at;
      const timeAgo = timeAgoInWords(timestamp); // Use your helper
      // Note: Ensure data-timestamp is updated if your timeAgoInWords function doesn't re-render it.
      // The timeAgoInWords helper itself might need adjustment if it expects a specific element structure.
      lastSeenHtml = `<span class="last-seen" data-timestamp="${timestamp}">${timeAgo ? timeAgo + ' ago' : 'recently'}</span>`;
    } else {
      lastSeenHtml = `<span class="last-seen">Never</span>`; // Added span for consistency
    }
    // Add the surrounding text structure
    detailsTextElement.innerHTML = `<span class="text-xs text-gray-500">Last seen: ${lastSeenHtml}</span>`;
  }
}

// Utility to prevent basic XSS if paths somehow contain HTML
function escapeHtml(unsafe) {
  if (!unsafe) return "";
  return unsafe
       .replace(/&/g, "&")
       .replace(/</g, "<")
       .replace(/>/g, ">")
       .replace(/"/g, '"')
       .replace(/'/g, "'");
}

// Connect when the DOM is ready, and potentially on Turbo Drive navigations
document.addEventListener("turbo:load", () => {
  // Connect only if we are on the presence page OR if we need to report presence globally
  // For this feature, every authenticated user needs to report their presence
  // So, we connect globally if a user is signed in.

  // TODO: this is where the issue is
  // Check if the user is signed in (e.g., by checking for a meta tag or a specific element)
  const userMeta = document.querySelector('meta[name="current-user-id"]');
  if (userMeta && userMeta.content) {
    connectToPresenceChannel();
  } else if (presenceChannel) {
    // If user logs out, disconnect
    consumer.subscriptions.remove(presenceChannel);
    presenceChannel = null;
  }

  // Update relative times on the presence page if it's currently loaded
  if (document.getElementById('user-list')) {
    updateAllRelativeTimes();
  }
});

// Simple interval to update 'time ago' display without page reload
setInterval(() => {
  if (document.getElementById('user-list')) {
    updateAllRelativeTimes();
  }
}, 60 * 1000); // Update every minute

function updateAllRelativeTimes() {
  document.querySelectorAll('.last-seen[data-timestamp]').forEach(el => {
    const timestamp = el.dataset.timestamp;
    if (timestamp) {
      const timeAgo = timeAgoInWords(timestamp) || 'unknown';
      el.textContent = `${timeAgo} ago`;
    }
  });
}
