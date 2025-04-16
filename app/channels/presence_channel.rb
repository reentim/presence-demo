class PresenceChannel < ApplicationCable::Channel
  def subscribed
    return reject unless current_user

    stream_from "presence_channel" # All users listen to the same stream

    mark_online(current_user)

    broadcast_status(current_user, 'online')
  end

  def unsubscribed
    return unless current_user

    mark_offline(current_user)

    broadcast_status(current_user, 'offline')
  end

  # Custom action called from the frontend JS
  def update_location(data)
    return unless current_user && data['path']

    # Store the current page path in Redis
    redis.setex(current_page_key(current_user), 5.minutes, data['path'])
    # Also update the 'online' key TTL to keep them marked online
    redis.expire(online_key(current_user), 5.minutes)

    # Broadcast the updated status (online + current page)
    broadcast_status(current_user, 'online', data['path'])
  end

  private

  def redis
    # Ensure you configure Redis connection properly for Action Cable & direct use
    # Using Rails.cache assuming it's configured for Redis is one option,
    # or a dedicated Redis instance.
    # For simplicity here, using the Action Cable connection's redis instance.
    ActionCable.server.pubsub.redis_connection_for_subscriptions
  end

  def mark_online(user)
    # Set a key indicating the user is online with a TTL (Time To Live)
    # The TTL acts as a safety net if disconnect isn't clean.
    # The TTL should be longer than the frequency of update_location calls.
    redis.setex(online_key(user), 5.minutes, "1")
    # Clear any stored page initially
    redis.del(current_page_key(user))
  end

  def mark_offline(user)
    redis.del(online_key(user))
    redis.del(current_page_key(user))
    # Update last_seen_at one last time on graceful disconnect
    user.update_column(:last_seen_at, Time.current)
  end

  def broadcast_status(user, status, path = nil)
    payload = {
      user_id: user.id,
      status: status,
      last_seen_at: user.last_seen_at&.iso8601 # Use ISO8601 for JS compatibility
    }
    payload[:current_page] = path if status == 'online' && path.present?

    ActionCable.server.broadcast("presence_channel", payload)
  end

  # --- Redis Key Helpers ---
  def online_key(user)
    "user:#{user.id}:online"
  end

  def current_page_key(user)
    "user:#{user.id}:current_page"
  end
end
