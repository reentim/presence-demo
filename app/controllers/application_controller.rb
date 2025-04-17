class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern
  around_action :update_user_last_seen_at, if: :authenticated?

  private

  def update_user_last_seen_at
    yield
  ensure
    # Use update_column to skip validations and callbacks for performance
    Current.user&.update_column(:last_seen_at, Time.current)
  end
end
