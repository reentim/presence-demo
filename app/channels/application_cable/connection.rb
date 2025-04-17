module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      set_current_user
      logger.info "ActionCable connection established. User: #{current_user&.id || 'Guest'}"
    end

    private

    def set_current_user
      session_id = cookies.signed[:session_id]
      if session_id && (session_record = Session.find_by(id: session_id))
        self.current_user = session_record.user
      else
        self.current_user = nil # Explicitly nil for guests
      end
    rescue StandardError => e
      logger.error "ActionCable: Error setting current_user during connection: #{e.message}"
      self.current_user = nil # Ensure user is nil on error
    end
  end
end
