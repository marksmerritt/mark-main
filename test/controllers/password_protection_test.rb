require "test_helper"

class PasswordProtectionTest < ActionDispatch::IntegrationTest
  test "requests are challenged when APP_PASSWORD is set" do
    with_app_password do
      get settings_path

      assert_response :unauthorized
    end
  end

  test "wrong credentials are rejected" do
    with_app_password do
      get settings_path, headers: { "HTTP_AUTHORIZATION" => basic_auth("mark", "nope") }

      assert_response :unauthorized
    end
  end

  private

  def with_app_password(username: "mark", password: "s3cret")
    ENV["APP_USERNAME"] = username
    ENV["APP_PASSWORD"] = password
    yield
  ensure
    ENV.delete("APP_USERNAME")
    ENV.delete("APP_PASSWORD")
  end

  def basic_auth(username, password)
    ActionController::HttpAuthentication::Basic.encode_credentials(username, password)
  end
end
