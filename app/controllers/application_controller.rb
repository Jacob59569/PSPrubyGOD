class ApplicationController < ActionController::Base
  private

  def authenticate_admin!
    user, password = admin_credentials
    authenticate_or_request_with_http_basic("Admin") do |given_user, given_password|
      ActiveSupport::SecurityUtils.secure_compare(given_user, user) &
        ActiveSupport::SecurityUtils.secure_compare(given_password, password)
    end
  end

  def admin_credentials
    return [ENV.fetch("ADMIN_USER"), ENV.fetch("ADMIN_PASSWORD")] if Rails.env.production?

    [ENV.fetch("ADMIN_USER", "admin"), ENV.fetch("ADMIN_PASSWORD", "admin")]
  end
end
