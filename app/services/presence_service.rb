# Centralized logic for managing user presence state and broadcasts
class PresenceService
  include ActionView::Helpers::TagHelper # For dom_id usage if needed
  include ActionView::RecordIdentifier # For dom_id
  extend ActionView::RecordIdentifier  # Make dom_id available as class method

  STREAM_NAME = PresenceChannel::STREAM_NAME # Reuse from channel
  ONLINE_TTL = 15.minutes.to_i             # User "seen recently" TTL

  class << self
    # Sets/refreshes the :online key (source of truth) and current page
    def mark_online(user, path)
      return unless user&.id && path

      user_id = user.id
      AppRedis.connection do |conn|
        conn.pipelined do |pipe|
          pipe.setex(online_key(user_id), ONLINE_TTL, "1")
          pipe.setex(current_page_key(user_id), ONLINE_TTL, path) # Use same TTL
        end
      end
      # Update DB timestamp less aggressively
      if user.last_seen_at.nil? || user.last_seen_at < 1.minute.ago
        update_last_seen(user) # Use separate method for clarity
      end
      Rails.logger.debug { "PresenceService: Marked User ##{user_id} :online/:page at '#{path}'" }
    end

    # Marks user fully offline (e.g., on logout) - removes primary presence keys
    def mark_offline(user)
      return unless user&.id
      delete_online_key(user) # Deletes :online and :page keys
      update_last_seen(user)  # Update DB timestamp on explicit offline
      Rails.logger.info { "PresenceService: Marked User ##{user.id} fully offline (logout/explicit)" }
    end

    # Only deletes the redis keys, used by logout and the job
    def delete_online_key(user)
      return unless user&.id
      user_id = user.id
      AppRedis.connection do |conn|
        conn.pipelined do |pipe|
          pipe.del(online_key(user_id))
          pipe.del(current_page_key(user_id))
        end
      end
      Rails.logger.debug { "PresenceService: Deleted online/page keys for User ##{user_id}" }
    end

    # Updates the user's last_seen_at timestamp in the database
    def update_last_seen(user)
      return unless user&.id
      # Use update_column to skip callbacks/validations for performance
      user.update_column(:last_seen_at, Time.current)
      Rails.logger.debug { "PresenceService: Updated last_seen_at for User ##{user.id}" }
    end

    # Broadcasts the current user status via Turbo Streams
    def broadcast_update(user, status_override: nil)
      return unless user&.id

      status_data = fetch_user_status(user)
      # Override status if explicitly told (e.g., final broadcast on logout/job)
      status_data[:online] = false if status_override == :offline

      Turbo::StreamsChannel.broadcast_replace_to(
        STREAM_NAME,
        target: dom_id(user, :presence),
        partial: "users/presence_row",
        locals: { user: user, status: status_data }
      )
      Rails.logger.debug { "PresenceService: Broadcasted REPLACE stream for User ##{user.id}. Status: #{status_data[:online]}" }
    end

    # Fetches the user status based ONLY on the :online key
    def fetch_user_status(user)
      user_id = user&.id
      status = { online: false, page: nil, last_seen_at: user&.last_seen_at }
      return status unless user_id

      # :online key is the single source of truth for UI display
      online_val, page_val = AppRedis.mget(online_key(user_id), current_page_key(user_id))

      status[:online] = online_val.present?
      status[:page] = page_val if status[:online] # Only show page if online key exists
      status
    rescue Redis::BaseError => e
      Rails.logger.error("PresenceService: Redis error fetching status for user #{user_id}: #{e.message}")
      status[:online] = false # Default to offline on error
      status
    end

    def cancel_offline_job(user_id)
      deleted_count = AppRedis.del(offline_job_pending_key(user_id))
      Rails.logger.info { "PresenceService: Attempted to cancel offline job for User ##{user_id}. Key deleted: #{deleted_count > 0}" } if deleted_count > 0
    end

    # --- Redis Key Helpers ---
    def online_key(user_id) = "user:#{user_id}:online"
    def current_page_key(user_id) = "user:#{user_id}:current_page"
    def offline_job_pending_key(user_id) = "user:#{user_id}:offline_job_pending"

    # Helper needed for broadcast_update called from class methods
    def dom_id(record, prefix = nil) = ActionView::RecordIdentifier.dom_id(record, prefix)
  end
end
