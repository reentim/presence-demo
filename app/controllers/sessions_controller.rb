class SessionsController < ApplicationController
  before_action :set_username, only: :create
  allow_unauthenticated_access only: %i[ new create ]

  def new
    redirect_to root_path if authenticated?
  end

  def create
    if user = User.find_or_create_by!(username: @username)
      start_new_session_for user
      redirect_to after_authentication_url
    else
      redirect_to new_session_path, alert: "Try another username."
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path
  end

  private

  def set_username
    @username = params[:username]
  end
end
