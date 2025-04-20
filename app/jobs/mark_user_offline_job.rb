class MarkUserOfflineJob < ApplicationJob
  queue_as :default

  discard_on ActiveJob::DeserializationError # Don't retry if user deleted

  # Delay before checking/marking offline after initial disconnect signal
  CHECK_DELAY = 15.seconds # Allow ample time for navigation
  # Redis key TTL buffer - slightly longer than CHECK_DELAY
  REDIS_KEY_BUFFER = 10.seconds

  def perform(user_id)
    # Fetch user fresh in the job context
    user = User.find_by(id: user_id)
    unless user
      Rails.logger.warn "MarkUserOfflineJob: User ##{user_id} not found. Skipping."
      return
    end

    pending_job_key = PresenceService.offline_job_pending_key(user_id)

    # Check if the pending job key still exists. If not, it means the user
    # reconnected/pinged/logged_out before this job ran, and the key was cleared.
    pending_exists = AppRedis.connection { |conn| conn.exists?(pending_job_key) }

    unless pending_exists
      Rails.logger.info "MarkUserOfflineJob: Pending key for User ##{user_id} gone. Assuming handled elsewhere (reconnect/logout). Skipping."
      return
    end

    # If the key exists, delete it now as we are processing the job.
    AppRedis.del(pending_job_key)

    # Check the user's actual online status via the primary key.
    # No need to call fetch_user_status here, just check the source of truth.
    is_currently_online = AppRedis.connection { |conn| conn.exists?(PresenceService.online_key(user_id)) }

    if is_currently_online
      Rails.logger.info "MarkUserOfflineJob: User ##{user_id} is marked online in Redis. Skipping offline action."
      return
    end

    # If truly offline after delay, perform the actual cleanup & broadcast
    Rails.logger.info "MarkUserOfflineJob: User ##{user_id} appears offline after delay. Deleting online key and broadcasting."

    # Use the service to perform the final actions
    PresenceService.delete_online_key(user) # Just delete the key
    PresenceService.update_last_seen(user) # Update DB timestamp
    PresenceService.broadcast_update(user, status_override: :offline) # Broadcast offline state

  rescue Redis::BaseError => e
    Rails.logger.error "MarkUserOfflineJob: Redis error for User ##{user_id}: #{e.message}"
  rescue StandardError => e
    Rails.logger.error "MarkUserOfflineJob failed for User ##{user_id}: #{e.message} \n #{e.backtrace.join("\n")}"
  end
end
