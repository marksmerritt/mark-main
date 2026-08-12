require "test_helper"

class ApiHttpTest < ActiveSupport::TestCase
  class FakeConnection
    def initialize(&block)
      @block = block
    end

    def request(request)
      @block.call(request)
    end
  end

  def setup
    @uri = URI("#{TradingJournalClient::BASE_URL}/api/v1/trades")
    @request = Net::HTTP::Get.new(@uri)
  end

  def teardown
    Thread.current[:trading_journal_http] = nil
  end

  def stub_connection(&block)
    Thread.current[:trading_journal_http] = FakeConnection.new(&block)
  end

  # Pins the fake so it survives the reset that follows a dropped connection.
  def perform(request, &block)
    fake = FakeConnection.new(&block)
    TradingJournalClient.define_singleton_method(:connection) { fake }
    TradingJournalClient.new("token").send(:perform, @uri, request)
  ensure
    TradingJournalClient.singleton_class.remove_method(:connection)
  end

  def response(klass, code, body)
    res = klass.new("1.1", code, "")
    res.instance_variable_set(:@read, true)
    res.instance_variable_set(:@body, body)
    res
  end

  test "successful response is parsed" do
    stub_connection { response(Net::HTTPOK, "200", '{"trades":[]}') }

    assert_equal({ "trades" => [] }, TradingJournalClient.execute(@uri, @request))
  end

  test "empty success body is not a parse error" do
    stub_connection { response(Net::HTTPOK, "200", "") }

    assert_equal({ "success" => true }, TradingJournalClient.execute(@uri, @request))
  end

  test "malformed body is reported instead of raising" do
    stub_connection { response(Net::HTTPOK, "200", "<html>oops</html>") }

    result = TradingJournalClient.execute(@uri, @request)

    assert_equal "invalid_response", result["error"]
  end

  test "error response is normalized" do
    stub_connection { response(Net::HTTPUnprocessableEntity, "422", '{"errors":["Symbol is required"]}') }

    result = TradingJournalClient.execute(@uri, @request)

    assert_equal "422", result["error"]
    assert_equal({ "errors" => [ "Symbol is required" ] }, result["message"])
  end

  test "connection failure returns an error hash and drops the connection" do
    stub_connection { raise Errno::ECONNREFUSED }

    result = TradingJournalClient.execute(@uri, @request)

    assert_equal "connection_failed", result["error"]
    assert_nil Thread.current[:trading_journal_http]
  end

  test "raw request raises on an error response instead of returning the body" do
    stub_connection { response(Net::HTTPInternalServerError, "500", "upstream exploded") }

    error = assert_raises(ApiError) { TradingJournalClient.execute_raw(@uri, @request) }

    assert_equal "500", error.status
    assert_equal "Trading Journal", error.service
  end

  test "raw request raises when the service is unreachable" do
    stub_connection { raise Net::OpenTimeout }

    assert_raises(ApiError) { TradingJournalClient.execute_raw(@uri, @request) }
  end

  test "a dropped connection is replayed for GET requests" do
    attempts = 0
    result = perform(@request) do
      attempts += 1
      raise EOFError if attempts == 1

      response(Net::HTTPOK, "200", '{"trades":[]}')
    end

    assert_equal 2, attempts
    assert_equal({ "trades" => [] }, result)
  end

  test "a dropped connection is not replayed for mutations" do
    attempts = 0
    result = perform(Net::HTTP::Post.new(@uri)) do
      attempts += 1
      raise EOFError
    end

    assert_equal 1, attempts
    assert_equal "connection_failed", result["error"]
  end

  test "raw request returns the body on success" do
    stub_connection { response(Net::HTTPOK, "200", "symbol,pnl\n") }

    assert_equal "symbol,pnl\n", TradingJournalClient.execute_raw(@uri, @request)
  end
end
