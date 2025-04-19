# frozen_string_literal: true

class PresenceTableComponent < ViewComponent::Base
  include ActionView::Helpers::TagHelper
  include ActionView::RecordIdentifier

  attr_reader :users, :initial_statuses

  def initialize
    @users = User.order(:username).load
    @initial_statuses = fetch_initial_statuses(@users)
  end

  private

  def fetch_initial_statuses(users)
    statuses = {}
    # Use Redis if available and configured
    if AppRedis
      begin
        user_ids = users.map(&:id)
        online_keys = user_ids.map { |id| online_key(id) }
        page_keys = user_ids.map { |id| current_page_key(id) }

        # Use pipelined or mget for efficiency
        online_results, page_results = AppRedis.connection do |conn|
          conn.pipelined do |pipe|
            pipe.mget(*online_keys) unless online_keys.empty?
            pipe.mget(*page_keys) unless page_keys.empty?
          end
        end
        online_results ||= []
        page_results ||= []

        users.each_with_index do |user, index|
          is_online_via_redis = online_results[index].present?
          current_page = page_results[index]
          statuses[user.id] = {
            online: is_online_via_redis,
            page: current_page,
            last_seen_at: user.last_seen_at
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
      statuses[user.id] = {
        online: user.last_seen_at && user.last_seen_at > 5.minutes.ago,
        page: nil,
        last_seen_at: user.last_seen_at,
      }
    end
    statuses
  end

  def online_key(user_id)
    "user:#{user_id}:online"
  end

  def current_page_key(user_id)
    "user:#{user_id}:current_page"
  end
end
