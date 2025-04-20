class PresenceChannel < ApplicationCable::Channel
  include ActionView::Helpers::TagHelper # For dom_id
  include ActionView::RecordIdentifier # For dom_id

  STREAM_NAME = "user_presence"

  def subscribed
    # All users stream from the same channel
    stream_from STREAM_NAME
    logger.info "PresenceChannel: Client subscribed. Streaming from #{STREAM_NAME}. User: #{connection.current_user&.id || 'Guest'}"
  end

  def unsubscribed
    return unless current_user

    user_id = current_user.id # Capture ID in case current_user becomes nil

    # Don't mark offline immediately during normal unsubscribe (could be navigation).
    # Schedule a job to check after a delay.
    delay = MarkUserOfflineJob::CHECK_DELAY
    ttl = delay + MarkUserOfflineJob::REDIS_KEY_BUFFER
    pending_job_key = PresenceService.offline_job_pending_key(user_id)

    # Set the pending key - if it's already set, this resets the TTL
    AppRedis.setex(pending_job_key, ttl, "1")

    # Schedule the job
    MarkUserOfflineJob.set(wait: delay).perform_later(user_id)

    logger.info "PresenceChannel: Client potentially unsubscribed for User ##{user_id}. Scheduled offline check job. Pending key set: #{pending_job_key}"
  end

  # Handles location updates and potential post-login re-authentication
  def update_location(data)
    path = data['path']
    reauth_token = data['reauth_token']
    user = connection.current_user # User currently identified with the connection

    process_reauthentication(user, data['reauth_token'])

    # --- Standard Presence Update ---
    # Proceed *only if* we now have a valid user associated with the connection
    # (either initially identified or just re-authenticated) AND a path was provided.
    unless user && path
      logger.debug "PresenceChannel: Skipping presence update (No user or no path. User: #{user&.id.inspect}, Path: #{path})"
      return
    end

    # --- Attempt to Cancel Pending Offline Job ---
    # If user pings/reconnects quickly, delete the pending offline job key.
    PresenceService.cancel_offline_job(user.id)

    logger.debug "PresenceChannel: Updating presence for User ##{user.id} at path: #{path}"
    PresenceService.mark_online(user, path) # Refreshes :online TTL and sets page

    # No broadcast usually needed on ping, unless page itself changed significantly for others.
    # TODO: really?
    PresenceService.broadcast_update(user)
  end

  private

  def process_reauthentication(user, reauth_token)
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
  end
end
