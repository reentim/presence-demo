class SessionsController < ApplicationController
  before_action :set_username, only: :create
  allow_unauthenticated_access only: %i[ new create ]

  def new
    redirect_to root_path if authenticated?
  end

  def create
    if user = User.find_or_create_by!(username: @username)
      start_new_session_for user

      # Generate a secure, short-lived, single-use token
      reauth_token = SecureRandom.hex(16)

      # Store token -> user_id mapping in Redis with a short TTL (e.g., 60-120 seconds)
      # Ensures token is only valid shortly after login and before the first update_location call.
      redis_key = "action_cable_reauth:#{reauth_token}"
      AppRedis.setex(redis_key, 120, user.id)

      # Pass token via flash (cleared after next request)
      flash[:action_cable_reauth_token] = reauth_token
      logger.info "Generated ActionCable reauth token for user #{user.id}: #{redis_key}"

      redirect_to after_authentication_url
    else
      redirect_to new_session_path, alert: "Try another username."
    end
  end

  def destroy
    user = Current.user

    terminate_session

    broadcast_presence(user, 'offline')

    AppRedis.connection do |conn|
      conn.pipelined do |pipe|
        pipe.del(online_key(user))
        pipe.del(current_page_key(user))
      end
    end

    flash[:session_ended] = true

    redirect_to new_session_path
  end

  private

  def broadcast_presence(user, status)
    ActionCable.server.broadcast("presence_channel", {
      user_id: user.id,
      status: status,
      last_seen_at: Time.now.iso8601,
    })
  end

  def set_username
    @username = params[:username]
  end


  def online_key(user)
    "user:#{user.id}:online"
  end

  def current_page_key(user)
    "user:#{user.id}:current_page"
  end
end
