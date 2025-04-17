export function timeAgoInWords(isoTimestamp) {
  if (!isoTimestamp) return null;

  const date = new Date(isoTimestamp);
  const seconds = Math.floor((new Date() - date) / 1000);

  let interval = Math.floor(seconds / 31536000);
  if (interval > 1) return interval + " years";
  interval = Math.floor(seconds / 2592000);
  if (interval > 1) return interval + " months";
  interval = Math.floor(seconds / 86400);
  if (interval > 1) return interval + " days";
  interval = Math.floor(seconds / 3600);
  if (interval > 1) return interval + " hours";
  interval = Math.floor(seconds / 60);
  if (interval > 1) return interval + " minutes";

  // Handle cases less than a minute or very recent
  if (seconds < 60) return "less than a minute";

  return Math.floor(seconds) + " seconds"; // Fallback, though covered above
}
