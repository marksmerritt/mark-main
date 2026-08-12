require "test_helper"

class ApiConnectedTest < ActiveSupport::TestCase
  class Dummy
    def self.helper_method(*); end

    include ApiConnected

    def controller_name = "dummy"
    def action_name = "show"
  end

  class CapturingLogger < Logger
    attr_reader :errors

    def initialize
      @errors = []
      super(IO::NULL)
    end

    def error(message = nil, &block)
      @errors << (message || block&.call).to_s
    end
  end

  def setup
    @controller = Dummy.new
  end

  def capture_error_logs
    logger = CapturingLogger.new
    original = Rails.logger
    Rails.logger = logger
    yield
    logger.errors
  ensure
    Rails.logger = original
  end

  test "api_error? detects error payloads" do
    assert @controller.send(:api_error?, { "error" => "422" })
    assert @controller.send(:api_error?, { "errors" => [ "Symbol is required" ] })
    assert @controller.send(:api_error?, nil)
    assert_not @controller.send(:api_error?, { "success" => true })
    assert_not @controller.send(:api_error?, { "errors" => [] })
    assert_not @controller.send(:api_error?, [])
  end

  test "api_error_message prefers the most specific message" do
    assert_equal "Symbol is required, Side is required",
      @controller.send(:api_error_message, { "errors" => [ "Symbol is required", "Side is required" ] })
    assert_equal "Trading Journal is not reachable",
      @controller.send(:api_error_message, { "error" => "connection_failed", "message" => "Trading Journal is not reachable" })
    assert_equal "The request could not be completed.", @controller.send(:api_error_message, {})
    assert_equal "Nope", @controller.send(:api_error_message, "unexpected", "Nope")
  end

  test "api_fetch logs the failure and returns the default" do
    logged = capture_error_logs do
      assert_equal [], @controller.send(:api_fetch, []) { raise ArgumentError, "boom" }
    end

    assert_equal 1, logged.size
    assert_includes logged.first, "dummy#show"
    assert_includes logged.first, "ArgumentError: boom"
  end

  test "api_thread returns a thread yielding the default on failure" do
    thread = @controller.send(:api_thread, {}, label: "test") { raise "boom" }

    assert_equal({}, thread.value)
  end

  test "api_thread yields the block value on success" do
    thread = @controller.send(:api_thread, {}, label: "test") { { "ok" => true } }

    assert_equal({ "ok" => true }, thread.value)
  end
end
