require "test_helper"
require "minitest/mock"
require_relative "client_test_helpers"

class BudgetApiClientTest < ActiveSupport::TestCase
  include ClientTestHelpers

  setup do
    @client = BudgetApiClient.new("tok-123")
    Thread.current[:budget_api_http] = nil
  end

  teardown do
    Thread.current[:budget_api_http] = nil
  end

  test "get requests build a path, query string and auth headers" do
    captured = capture_request(BudgetApiClient) { @client.transactions(month: 5, year: 2024) }

    assert_equal "/api/v1/transactions", captured[:uri].path
    assert_equal "month=5&year=2024", captured[:uri].query
    assert_kind_of Net::HTTP::Get, captured[:request]
    assert_equal "Bearer tok-123", request_headers(captured[:request])["authorization"]
    assert_equal "application/json", request_headers(captured[:request])["accept"]
  end

  test "get requests omit the query string when there are no params" do
    captured = capture_request(BudgetApiClient) { @client.current_budget }

    assert_equal "/api/v1/budgets/current", captured[:uri].path
    assert_nil captured[:uri].query
  end

  test "post requests send a json body" do
    captured = capture_request(BudgetApiClient) { @client.create_budget(month: 5, name: "May") }

    assert_kind_of Net::HTTP::Post, captured[:request]
    assert_equal "application/json", request_headers(captured[:request])["content-type"]
    assert_equal({ "budget" => { "month" => 5, "name" => "May" } }, JSON.parse(captured[:request].body))
  end

  test "creating a budget from a template flags the template name" do
    captured = capture_request(BudgetApiClient) { @client.create_budget_from_template({ month: 5 }, template: "50_30_20") }

    body = JSON.parse(captured[:request].body)
    assert body["from_template"]
    assert_equal "50_30_20", body["template"]
  end

  test "patch requests send a json body" do
    captured = capture_request(BudgetApiClient) { @client.update_transaction(7, amount: 12.5) }

    assert_kind_of Net::HTTP::Patch, captured[:request]
    assert_equal "/api/v1/transactions/7", captured[:uri].path
    assert_equal({ "transaction" => { "amount" => 12.5 } }, JSON.parse(captured[:request].body))
  end

  test "delete requests carry the token and no body" do
    captured = capture_request(BudgetApiClient) { @client.delete_transaction(7) }

    assert_kind_of Net::HTTP::Delete, captured[:request]
    assert_nil captured[:request].body
    assert_equal "Bearer tok-123", request_headers(captured[:request])["authorization"]
  end

  test "removing a tag from a transaction sends a delete with a body" do
    captured = capture_request(BudgetApiClient) { @client.remove_tag_from_transaction(3, "groceries") }

    assert_kind_of Net::HTTP::Delete, captured[:request]
    assert_equal "/api/v1/transactions/3/remove_tag", captured[:uri].path
    assert_equal({ "tag_name" => "groceries" }, JSON.parse(captured[:request].body))
  end

  test "adding a tag to a transaction only sends a color when given" do
    without_color = capture_request(BudgetApiClient) { @client.add_tag_to_transaction(3, "rent") }
    assert_equal({ "tag_name" => "rent" }, JSON.parse(without_color[:request].body))

    with_color = capture_request(BudgetApiClient) { @client.add_tag_to_transaction(3, "rent", color: "#fff") }
    assert_equal({ "tag_name" => "rent", "color" => "#fff" }, JSON.parse(with_color[:request].body))
  end

  test "goals only sends the filters that were provided" do
    none = capture_request(BudgetApiClient) { @client.goals }
    assert_nil none[:uri].query

    filtered = capture_request(BudgetApiClient) { @client.goals(status: "active", goal_type: "savings") }
    assert_equal "status=active&goal_type=savings", filtered[:uri].query
  end

  test "challenge presets can be created from a preset with an optional start date" do
    captured = capture_request(BudgetApiClient) { @client.create_challenge_from_preset("52_week", start_date: "2024-05-01") }

    assert_equal({ "preset" => "52_week", "start_date" => "2024-05-01" }, JSON.parse(captured[:request].body))
  end

  test "authenticate posts credentials without a token" do
    captured = capture_request(BudgetApiClient) { BudgetApiClient.authenticate(login: "mark", password: "secret") }

    assert_equal "/api/v1/auth/token", captured[:uri].path
    assert_nil request_headers(captured[:request])["authorization"]
    assert_equal({ "login" => "mark", "password" => "secret" }, JSON.parse(captured[:request].body))
  end

  test "parse_response treats no content as success" do
    response = http_response(Net::HTTPNoContent, "204")

    assert_equal({ "success" => true }, BudgetApiClient.parse_response(response))
  end

  test "parse_response parses successful json bodies" do
    response = http_response(Net::HTTPOK, "200", '{"budgets":[{"id":1}]}')

    assert_equal({ "budgets" => [ { "id" => 1 } ] }, BudgetApiClient.parse_response(response))
  end

  test "parse_response wraps error responses with a json message" do
    response = http_response(Net::HTTPUnprocessableEntity, "422", '{"errors":["month is invalid"]}')

    assert_equal({ "error" => "422", "message" => { "errors" => [ "month is invalid" ] } },
      BudgetApiClient.parse_response(response))
  end

  test "parse_response keeps a non-json error body verbatim" do
    response = http_response(Net::HTTPInternalServerError, "500", "Internal Server Error")

    assert_equal({ "error" => "500", "message" => "Internal Server Error" },
      BudgetApiClient.parse_response(response))
  end

  test "connection is memoized per thread with timeouts configured" do
    http = ClientTestHelpers::FakeHttp.new

    Net::HTTP.stub(:new, http) do
      assert_same http, BudgetApiClient.connection
      assert_same http, BudgetApiClient.connection
    end

    assert http.started
    assert_equal 5, http.open_timeout
    assert_equal 10, http.read_timeout
    assert_equal 30, http.keep_alive_timeout
    assert_not http.use_ssl
  end

  test "execute parses the response returned by the connection" do
    http = ClientTestHelpers::FakeHttp.new(http_response(Net::HTTPOK, "200", '{"budgets":[]}'))
    Thread.current[:budget_api_http] = http

    assert_equal({ "budgets" => [] }, BudgetApiClient.execute(URI("http://example.test"), Net::HTTP::Get.new("/")))
  end

  test "requests retry once when the keep-alive connection is broken" do
    attempts = 0
    BudgetApiClient.stub(:execute, ->(_uri, _request) {
      attempts += 1
      raise Errno::EPIPE if attempts == 1
      { "budgets" => [] }
    }) do
      assert_equal({ "budgets" => [] }, @client.budgets)
    end

    assert_equal 2, attempts
  end

  test "raw requests retry once when the keep-alive connection is broken" do
    attempts = 0
    BudgetApiClient.stub(:execute_raw, ->(_uri, _request) {
      attempts += 1
      raise IOError if attempts == 1
      "date,amount\n"
    }) do
      assert_equal "date,amount\n", @client.export_transactions
    end

    assert_equal 2, attempts
  end

  test "execute_raw re-raises broken pipes after clearing the cached connection" do
    BudgetApiClient.stub(:connection, -> { raise Errno::EPIPE }) do
      Thread.current[:budget_api_http] = :stale

      assert_raises(Errno::EPIPE) do
        BudgetApiClient.execute_raw(URI("http://example.test"), Net::HTTP::Get.new("/"))
      end
      assert_nil Thread.current[:budget_api_http]
    end
  end

  test "execute returns a friendly error and drops the connection when the api is down" do
    BudgetApiClient.stub(:connection, -> { raise Errno::ECONNREFUSED }) do
      Thread.current[:budget_api_http] = :stale
      result = BudgetApiClient.execute(URI("http://example.test"), Net::HTTP::Get.new("/"))

      assert_equal({ "error" => "connection_failed", "message" => "Budget API is not reachable" }, result)
      assert_nil Thread.current[:budget_api_http]
    end
  end

  test "execute treats timeouts as connection failures" do
    [ Net::OpenTimeout, Net::ReadTimeout ].each do |error_class|
      BudgetApiClient.stub(:connection, -> { raise error_class }) do
        result = BudgetApiClient.execute(URI("http://example.test"), Net::HTTP::Get.new("/"))

        assert_equal "connection_failed", result["error"]
      end
    end
  end

  test "execute re-raises broken pipes after clearing the cached connection" do
    BudgetApiClient.stub(:connection, -> { raise Errno::EPIPE }) do
      Thread.current[:budget_api_http] = :stale

      assert_raises(Errno::EPIPE) do
        BudgetApiClient.execute(URI("http://example.test"), Net::HTTP::Get.new("/"))
      end
      assert_nil Thread.current[:budget_api_http]
    end
  end

  test "raw requests return the body and nil when the api is down" do
    http = ClientTestHelpers::FakeHttp.new(http_response(Net::HTTPOK, "200", "date,amount\n"))

    Thread.current[:budget_api_http] = http
    assert_equal "date,amount\n", @client.export_transactions(month: 5)

    Thread.current[:budget_api_http] = nil
    BudgetApiClient.stub(:connection, -> { raise Errno::ECONNREFUSED }) do
      assert_nil @client.export_transactions
    end
  end

  test "csv imports are posted with a csv content type" do
    captured = capture_request(BudgetApiClient) { @client.import_transactions("date,amount\n2024-05-01,10") }

    assert_equal "text/csv", request_headers(captured[:request])["content-type"]
    assert_equal "date,amount\n2024-05-01,10", captured[:request].body
  end
end
