require "test_helper"
require "minitest/mock"
require_relative "client_test_helpers"

class TradingJournalClientTest < ActiveSupport::TestCase
  include ClientTestHelpers

  setup do
    @client = TradingJournalClient.new("tj-tok")
    Thread.current[:trading_journal_http] = nil
  end

  teardown do
    Thread.current[:trading_journal_http] = nil
  end

  test "get requests build a path, query string and auth headers" do
    captured = capture_request(TradingJournalClient) { @client.trades(symbol: "AAPL", page: 2) }

    assert_equal "/api/v1/trades", captured[:uri].path
    assert_equal "symbol=AAPL&page=2", captured[:uri].query
    assert_equal "Bearer tj-tok", request_headers(captured[:request])["authorization"]
    assert_equal "application/json", request_headers(captured[:request])["accept"]
  end

  test "report endpoints map to their reports path" do
    assert_equal "/api/v1/reports/overview", capture_request(TradingJournalClient) { @client.overview }[:uri].path
    assert_equal "/api/v1/reports/streaks", capture_request(TradingJournalClient) { @client.streaks }[:uri].path
    assert_equal "/api/v1/reports/monte_carlo", capture_request(TradingJournalClient) { @client.monte_carlo }[:uri].path
    assert_equal "/api/v1/reports/mood_analytics",
      capture_request(TradingJournalClient) { @client.mood_analytics }[:uri].path
  end

  test "comparison serialises the trade ids into the query string" do
    captured = capture_request(TradingJournalClient) { @client.compare_trades([ 1, 2 ]) }

    assert_equal "/api/v1/comparison", captured[:uri].path
    assert_equal "trade_ids=1&trade_ids=2", captured[:uri].query
  end

  test "post requests wrap attributes in the resource key" do
    captured = capture_request(TradingJournalClient) { @client.create_trade(symbol: "AAPL", entry: 100) }

    assert_kind_of Net::HTTP::Post, captured[:request]
    assert_equal({ "trade" => { "symbol" => "AAPL", "entry" => 100 } }, JSON.parse(captured[:request].body))
  end

  test "patch requests target the resource and wrap attributes" do
    captured = capture_request(TradingJournalClient) { @client.update_journal_entry(3, notes: "calm") }

    assert_kind_of Net::HTTP::Patch, captured[:request]
    assert_equal "/api/v1/journal_entries/3", captured[:uri].path
    assert_equal({ "journal_entry" => { "notes" => "calm" } }, JSON.parse(captured[:request].body))
  end

  test "bulk trade operations post the trade ids" do
    updated = capture_request(TradingJournalClient) { @client.bulk_update_trades([ 1, 2 ], status: "closed") }
    assert_equal({ "trade_ids" => [ 1, 2 ], "trade" => { "status" => "closed" } }, JSON.parse(updated[:request].body))

    deleted = capture_request(TradingJournalClient) { @client.bulk_delete_trades([ 3 ]) }
    assert_equal "/api/v1/trades/bulk_delete", deleted[:uri].path
    assert_equal({ "trade_ids" => [ 3 ] }, JSON.parse(deleted[:request].body))
  end

  test "screenshots are nested under their trade" do
    listed = capture_request(TradingJournalClient) { @client.trade_screenshots(8) }
    assert_equal "/api/v1/trades/8/trade_screenshots", listed[:uri].path

    deleted = capture_request(TradingJournalClient) { @client.delete_screenshot(8, 2) }
    assert_kind_of Net::HTTP::Delete, deleted[:request]
    assert_equal "/api/v1/trades/8/trade_screenshots/2", deleted[:uri].path
  end

  test "authenticate posts credentials without a token" do
    captured = capture_request(TradingJournalClient) { TradingJournalClient.authenticate(login: "mark", password: "s3cret") }

    assert_equal "/api/v1/auth/token", captured[:uri].path
    assert_nil request_headers(captured[:request])["authorization"]
    assert_equal({ "login" => "mark", "password" => "s3cret" }, JSON.parse(captured[:request].body))
  end

  test "csv imports are sent as multipart form data" do
    captured = capture_request(TradingJournalClient) { @client.import_trades("symbol,pnl\nAAPL,10") }

    content_type = request_headers(captured[:request])["content-type"]
    assert_match %r{\Amultipart/form-data; boundary=----FormBoundary[0-9a-f]{16}\z}, content_type

    boundary = content_type[/boundary=(.+)\z/, 1]
    assert captured[:request].body.start_with?("--#{boundary}\r\n")
    assert captured[:request].body.end_with?("\r\n--#{boundary}--\r\n")
    assert_includes captured[:request].body, "filename=\"import.csv\""
    assert_includes captured[:request].body, "symbol,pnl\nAAPL,10"
  end

  test "exports return the raw response body" do
    http = ClientTestHelpers::FakeHttp.new(http_response(Net::HTTPOK, "200", "symbol,pnl\n"))
    Thread.current[:trading_journal_http] = http

    assert_equal "symbol,pnl\n", @client.export_trades(month: 5)
    assert_equal "/api/v1/trades/export?month=5", http.requests.first.path
  end

  test "parse_response handles no content, success and error bodies" do
    assert_equal({ "success" => true },
      TradingJournalClient.parse_response(http_response(Net::HTTPNoContent, "204")))
    assert_equal({ "trades" => [] },
      TradingJournalClient.parse_response(http_response(Net::HTTPOK, "200", '{"trades":[]}')))
    assert_equal({ "error" => "401", "message" => { "error" => "unauthorized" } },
      TradingJournalClient.parse_response(http_response(Net::HTTPUnauthorized, "401", '{"error":"unauthorized"}')))
    assert_equal({ "error" => "502", "message" => "Bad Gateway" },
      TradingJournalClient.parse_response(http_response(Net::HTTPBadGateway, "502", "Bad Gateway")))
  end

  test "connection is memoized per thread with timeouts configured" do
    http = ClientTestHelpers::FakeHttp.new

    Net::HTTP.stub(:new, http) do
      assert_same http, TradingJournalClient.connection
      assert_same http, TradingJournalClient.connection
    end

    assert http.started
    assert_equal 5, http.open_timeout
    assert_equal 10, http.read_timeout
    assert_equal 30, http.keep_alive_timeout
  end

  test "execute parses the response returned by the connection" do
    http = ClientTestHelpers::FakeHttp.new(http_response(Net::HTTPOK, "200", '{"trades":[]}'))
    Thread.current[:trading_journal_http] = http

    assert_equal({ "trades" => [] },
      TradingJournalClient.execute(URI("http://example.test"), Net::HTTP::Get.new("/")))
  end

  test "execute re-raises broken pipes after clearing the cached connection" do
    TradingJournalClient.stub(:connection, -> { raise Errno::EPIPE }) do
      Thread.current[:trading_journal_http] = :stale

      assert_raises(Errno::EPIPE) do
        TradingJournalClient.execute(URI("http://example.test"), Net::HTTP::Get.new("/"))
      end
      assert_nil Thread.current[:trading_journal_http]
    end
  end

  test "execute reports an unreachable api instead of raising" do
    TradingJournalClient.stub(:connection, -> { raise Net::ReadTimeout }) do
      Thread.current[:trading_journal_http] = :stale
      result = TradingJournalClient.execute(URI("http://example.test"), Net::HTTP::Get.new("/"))

      assert_equal({ "error" => "connection_failed", "message" => "Trading Journal is not reachable" }, result)
      assert_nil Thread.current[:trading_journal_http]
    end
  end

  test "requests retry once when the keep-alive connection is broken" do
    attempts = 0
    TradingJournalClient.stub(:execute, ->(_uri, _request) {
      attempts += 1
      raise IOError if attempts == 1
      { "trades" => [] }
    }) do
      assert_equal({ "trades" => [] }, @client.trades)
    end

    assert_equal 2, attempts
  end
end
