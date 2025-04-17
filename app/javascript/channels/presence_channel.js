import consumer from "channels/consumer"
import { timeAgoInWords } from "utils/time_helpers"

let presenceChannel = null;
let locationUpdater = null;

function createPresenceSubscription() {
  console.log("Creating PresenceChannel subscription...");

  return consumer.subscriptions.create("PresenceChannel", {
    connected() {
      console.log("PresenceChannel: Connected.");
      this.updateLocation();

      if (locationUpdater) clearInterval(locationUpdater);
      locationUpdater = setInterval(() => this.updateLocation(), 3 * 60 * 1000); // Every 3 minutes
    },

    disconnected() {
      console.log("PresenceChannel: Disconnected.");
      if (locationUpdater) {
        clearInterval(locationUpdater);
        locationUpdater = null;
      }
    },

    received(data) {
      console.log("PresenceChannel: Received data:", data);
      updateUserStatus(data);
    },

    // Custom action to send data to the backend channel
    updateLocation() {
      const path = window.location.pathname;
      console.log("PresenceChannel: Calling updateLocation for:", path);

      // Check for the reauth token meta tag (only present immediately after login)
      const reauthMeta = document.querySelector('meta[name="action-cable-reauth-token"]');
      const authToken = reauthMeta ? reauthMeta.content : null;

      const payload = { path: path };
      if (authToken) {
        console.log("PresenceChannel: Found reauth token, including in payload.");
        payload.reauth_token = authToken;
        // IMPORTANT: Remove the meta tag immediately after reading it
        // to ensure it's only sent once with the first updateLocation call post-login.
        reauthMeta.remove();
      }

      this.perform('update_location', payload);
    }
  });
}

function setupPresenceChannel() {
  const needsTokenCheck = !!document.querySelector('meta[name="action-cable-reauth-token"]');

  // Establish connection/subscription if needed
  if (!presenceChannel || !presenceChannel.consumer.connection.isOpen()) {
    console.log("PresenceChannel: No active subscription/connection, creating one.");

    // Clean up any previous state just in case
    if (presenceChannel) { try { presenceChannel.unsubscribe(); } catch(e) {} }
    if (locationUpdater) {
      clearInterval(locationUpdater);
      locationUpdater = null;
    }

    // Create the subscription
    presenceChannel = createPresenceSubscription(); // `connected` callback will call updateLocation

  } else {
    console.log('PresenceChannel: Already connected.');
    const currentUserMeta = document.querySelector('meta[name="current-user-id"]');
    if (currentUserMeta?.content) {
      presenceChannel.updateLocation();
    }
  }
}

// Use turbo:load for initial load and navigations
document.addEventListener("turbo:load", () => {
  console.log("turbo:load event triggered for presence channel setup.");

  const sessionEndedMeta = document.querySelector('meta[name="action-cable-session-ended"]');

  if (sessionEndedMeta?.content === "true") {
    console.log("Logout detected, forcing WebSocket reconnection.");
    sessionEndedMeta.remove();

    if (locationUpdater) {
      clearInterval(locationUpdater);
      locationUpdater = null;
    }

    if (presenceChannel) {
      try {
        presenceChannel.unsubscribe();
      } catch (e) {
        console.warn("Error during pre-disconnect unsubscribe:", e);
      }
      presenceChannel = null;
    }

    if (consumer.connection.isOpen()) {
      console.log("Disconnecting main Action Cable consumer connection.");
      consumer.disconnect();
    }
    // Use a timeout to ensure disconnect completes before reconnect attempt
    setTimeout(() => {
      console.log("Re-establishing PresenceChannel subscription after logout disconnect.");
      setupPresenceChannel();
    }, 100); // Adjust delay if needed
  } else {
    setupPresenceChannel();
  }
});

// Clean up interval before Turbo caches the page
document.addEventListener("turbo:before-cache", () => {
  console.log("turbo:before-cache: Clearing presence location updater interval.");
  if (locationUpdater) {
    clearInterval(locationUpdater);
    locationUpdater = null; // Prevent interval running on cached preview
  }
});

function updateUserStatus(data) {
  let userRow = document.getElementById(`user-${data.user_id}`);
  let shouldAppendUserRow = false;

  // A new user has logged in; build up their user row. It will be appended at
  // the end of the function.
  if (!userRow) {
    shouldAppendUserRow = true;

    userRow = document.createElement('li');
    userRow.setAttribute('id', `user-${data.user_id}`);
    userRow.setAttribute('data-user-id', `${data.user_id}`);
    userRow.setAttribute('class', 'flex items-top px-4 py-4 font-medium text-gray-900 dark:text-white');

    const detailsContainer = document.createElement('div');
    const detailsText = document.createElement('div');
    const statusContainer = document.createElement('div');
    const statusIndicator = document.createElement('div');

    detailsContainer.setAttribute('class', 'js-details-container ml-2');
    detailsText.setAttribute('class', 'js-details-text');
    statusContainer.setAttribute('class', 'js-status-container');
    statusIndicator.setAttribute('class', 'StatusIndicator');

    detailsContainer.append(
      `${data.username}`,
      detailsText,
    );

    statusContainer.appendChild(statusIndicator);

    userRow.append(
      statusContainer,
      detailsContainer,
    );
  }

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
      const timeAgo = timeAgoInWords(timestamp);
      lastSeenHtml = `<span class="last-seen" data-timestamp="${timestamp}">${timeAgo ? timeAgo + ' ago' : 'recently'}</span>`;
    } else {
      lastSeenHtml = `<span class="last-seen">Never</span>`; // Added span for consistency
    }
    // Add the surrounding text structure
    detailsTextElement.innerHTML = `<span class="text-xs text-gray-500">Last seen: ${lastSeenHtml}</span>`;
  }

  if (shouldAppendUserRow) {
    const userPresenceList = document.querySelector('#user_presence_list');
    const liElements = Array.from(userPresenceList.querySelectorAll('li'));

    // Find position in list ordered alphabetically by username in which to
    // insert the new user row
    for (let i=0; i<liElements.length; i++) {
      const el = liElements[i];
      console.log(el);
      if (data.username < el.dataset.username) {
        userPresenceList.insertBefore(userRow, el);
        console.log(
          'inserting userRow before',
          el.dataset.username,
        );
        break;
      } else if (i === liElements.length - 1){
        userPresenceList.appendChild(userRow);
      }
    }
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
