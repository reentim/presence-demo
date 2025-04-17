class PresenceChannel < ApplicationCable::Channel
  def subscribed
    # All users stream from the same channel
    stream_from "presence_channel"
    logger.info "PresenceChannel: Client subscribed. Connection User: #{connection.current_user&.id || 'Guest'}"
  end

  def unsubscribed
    return unless current_user

    mark_offline(current_user)
    broadcast_status(current_user, 'offline')
    logger.info "PresenceChannel: Client unsubscribed. User: #{current_user.id}"
  end

  # Handles location updates and potential post-login re-authentication
  def update_location(data)
    path = data['path']
    reauth_token = data['reauth_token']
    user = connection.current_user # User currently identified with the connection

    # --- Re-authentication Logic ---
    # Attempt re-auth ONLY if a token is provided AND the connection is currently anonymous
    if reauth_token.present? && user.nil?
      logger.info "PresenceChannel: Received reauth token: #{reauth_token}"
      redis_key = "action_cable_reauth:#{reauth_token}"

      # Atomically get the user_id and delete the key to ensure single use
      user_id = AppRedis.getdel(redis_key)

      if user_id
        logger.info "PresenceChannel: Reauth token valid, found user_id: #{user_id}."
        verified_user = User.find_by(id: user_id)
        if verified_user
          # *** CRITICAL STEP: Update the connection's identity ***
          connection.current_user = verified_user
          user = verified_user # Update local variable for the rest of this method execution
          logger.info "PresenceChannel: Connection re-authenticated successfully for User ##{user.id}"
        else
          logger.warn "PresenceChannel: Reauth token valid, but User ##{user} not found in DB."
          # Token was consumed but user doesn't exist? Rare edge case.
        end
      else
        logger.warn "PresenceChannel: Received invalid or expired reauth token."
        # No user found for token, connection remains anonymous for this request
      end
    elsif reauth_token.present? && user.present?
      # Token received, but connection already authenticated. Log this, it's unexpected.
      logger.warn "PresenceChannel: Received reauth token but connection already has User ##{user.id}. Ignoring token."
      # Consume the token anyway if it's found in Redis to prevent reuse:
      AppRedis.del("action_cable_reauth:#{reauth_token}")
    end
    # --- End Re-authentication Logic ---

    # --- Standard Presence Update ---
    # Proceed *only if* we now have a valid user associated with the connection
    # (either initially identified or just re-authenticated) AND a path was provided.
    unless user && path
      logger.debug "PresenceChannel: Skipping presence update (No user or no path. User: #{user&.id.inspect}, Path: #{path})"
      return
    end

    logger.debug "PresenceChannel: Updating presence for User ##{user.id} at path: #{path}"
    mark_online(user)
    AppRedis.setex(current_page_key(user), 5.minutes, path)
    broadcast_status(user, 'online', path)
  end

  private

  def mark_online(user)
    # Set a key indicating the user is online with a TTL (Time To Live)
    # The TTL acts as a safety net if disconnect isn't clean.
    # The TTL should be longer than the frequency of update_location calls.
    AppRedis.setex(online_key(user), 5.minutes, "1")
    user.update_column(:last_seen_at, Time.current)
  end

  def mark_offline(user)
    AppRedis.connection do |conn|
      conn.pipelined do |pipe|
        pipe.del(online_key(user))
        pipe.del(current_page_key(user))
      end
    end
    # Update last_seen_at one last time on graceful disconnect
    user.update_column(:last_seen_at, Time.current)
  end

  def broadcast_status(user, status, path = nil)
    payload = {
      user_id: user.id,
      username: user.username,
      status: status,
      last_seen_at: user.last_seen_at&.iso8601 # Use ISO8601 for JS compatibility
    }
    payload[:current_page] = path if status == 'online' && path.present?

    ActionCable.server.broadcast("presence_channel", payload)
    logger.debug "PresenceChannel: Broadcasted status for User ##{user.id}: #{payload.inspect}"
  end

  def online_key(user)
    "user:#{user.id}:online"
  end

  def current_page_key(user)
    "user:#{user.id}:current_page"
  end
end
