require "active_support/security_utils"

# Gates the whole app behind HTTP Basic auth whenever APP_PASSWORD is set.
# Without it the app has no authentication at all, so any request that reaches
# the server can read and mutate every trade, note and budget.
module PasswordProtected
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_app_password
  end

  private

  def authenticate_app_password
    return if app_password.blank?

    authenticate_or_request_with_http_basic("Mark Main") do |username, password|
      secure_equals?(username, app_username) && secure_equals?(password, app_password)
    end
  end

  def app_username
    ENV.fetch("APP_USERNAME", "mark")
  end

  def app_password
    ENV["APP_PASSWORD"]
  end

  def secure_equals?(given, expected)
    ActiveSupport::SecurityUtils.secure_compare(given.to_s, expected.to_s)
  end
end
