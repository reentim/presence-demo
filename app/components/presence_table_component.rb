# frozen_string_literal: true

class PresenceTableComponent < ViewComponent::Base
  # include ApplicationHelper # Or specific helper modules

  def initialize
    # Fetch data needed for rendering within the component
    @users = fetch_users
    @initial_statuses = fetch_statuses(@users)
  end

  # Make data accessible to the template
  attr_reader :users, :initial_statuses

  private

  def fetch_users
    # No memoization needed here as initialize runs once per render
    User.order(:username).load
  end

  def fetch_statuses(users)
    statuses = {}
    # Use Redis if available and configured
    if defined?(Redis) && ActionCable.server.pubsub.respond_to?(:redis_connection_for_subscriptions)
      begin
        user_ids = users.map(&:id)
        online_keys = user_ids.map { |id| online_key(id) }
        page_keys = user_ids.map { |id| current_page_key(id) }

        # Use pipelined or mget for efficiency
        online_results, page_results = redis.pipelined do |pipe|
          pipe.mget(*online_keys) unless online_keys.empty?
          pipe.mget(*page_keys) unless page_keys.empty?
        end
        online_results ||= []
        page_results ||= []

        users.each_with_index do |user, index|
          is_online_via_redis = online_results[index].present?
          current_page = page_results[index]
          statuses[user.id] = {
            online: is_online_via_redis,
            page: current_page
          }
        end
      rescue Redis::CannotConnectError => e
        Rails.logger.error("PresenceController: Could not connect to Redis for status fetch - #{e.message}")
        statuses = fetch_statuses_from_db(users) # Fallback
      end
    else
      statuses = fetch_statuses_from_db(users) # Fallback
    end
    statuses
  end

  def fetch_statuses_from_db(users)
    statuses = {}
    users.each do |user|
      is_online_via_db = user.last_seen_at && user.last_seen_at > 5.minutes.ago
      statuses[user.id] = { online: is_online_via_db, page: nil }
    end
    statuses
  end

  def redis_connection
    # Centralize getting the connection if needed frequently
    ActionCable.server.pubsub.redis_connection_for_subscriptions
  rescue Redis::CannotConnectError => e
    Rails.logger.error("PresenceTableComponent: Could not connect to Redis - #{e.message}")
    nil # Handle nil connection gracefully in fetch_statuses
  end

  def redis
    @_redis_connection ||= redis_connection
  end

  def online_key(user_id)
    "user:#{user_id}:online"
  end

  def current_page_key(user_id)
    "user:#{user_id}:current_page"
  end
end
