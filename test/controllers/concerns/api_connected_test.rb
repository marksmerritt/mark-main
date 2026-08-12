require "test_helper"
require "minitest/mock"

class ApiConnectedTest < ActiveSupport::TestCase
  setup do
    @controller = ApplicationController.new
  end

  test "tokens come from the environment" do
    with_env("TRADING_JOURNAL_TOKEN" => "tj", "NOTES_API_TOKEN" => "notes", "BUDGET_API_TOKEN" => "budget") do
      assert_equal "tj", @controller.send(:api_token)
      assert_equal "notes", @controller.send(:notes_api_token)
      assert_equal "budget", @controller.send(:budget_api_token)
    end
  end

  test "each client is built once per request" do
    assert_same @controller.send(:api_client), @controller.send(:api_client)
    assert_same @controller.send(:notes_client), @controller.send(:notes_client)
    assert_same @controller.send(:budget_client), @controller.send(:budget_client)

    assert_kind_of TradingJournalClient, @controller.send(:api_client)
    assert_kind_of NotesApiClient, @controller.send(:notes_client)
    assert_kind_of BudgetApiClient, @controller.send(:budget_client)
  end

  test "cached tags are fetched once from each api" do
    calls = 0
    client = Struct.new(:on_tags) do
      def tags
        on_tags.call
      end
    end.new(-> { calls += 1; [ { "id" => 1 } ] })

    @controller.stub(:api_client, client) do
      assert_equal [ { "id" => 1 } ], @controller.send(:cached_tags)
      @controller.send(:cached_tags)
    end
    @controller.stub(:notes_client, client) do
      @controller.send(:cached_notes_tags)
      @controller.send(:cached_notes_tags)
    end

    assert_equal 2, calls
  end

  test "unread_alerts_count is zero without a budget token" do
    with_env("BUDGET_API_TOKEN" => nil) do
      assert_equal 0, @controller.send(:unread_alerts_count)
    end
  end

  test "unread_alerts_count reads the alerts key of the api response" do
    with_env("BUDGET_API_TOKEN" => "budget") do
      @controller.stub(:budget_client, alerts_client({ "alerts" => [ {}, {}, {} ] })) do
        assert_equal 3, @controller.send(:unread_alerts_count)
      end
    end
  end

  test "unread_alerts_count accepts a bare array response" do
    with_env("BUDGET_API_TOKEN" => "budget") do
      @controller.stub(:budget_client, alerts_client([ {}, {} ])) do
        assert_equal 2, @controller.send(:unread_alerts_count)
      end
    end
  end

  test "unread_alerts_count is memoized" do
    with_env("BUDGET_API_TOKEN" => "budget") do
      client = alerts_client({ "alerts" => [ {} ] })

      @controller.stub(:budget_client, client) do
        @controller.send(:unread_alerts_count)
        assert_equal 1, @controller.send(:unread_alerts_count)
      end

      assert_equal 1, client.calls
    end
  end

  test "unread_alerts_count falls back to zero when the api raises" do
    with_env("BUDGET_API_TOKEN" => "budget") do
      failing = Object.new
      failing.define_singleton_method(:alerts) { |_params| raise "boom" }

      @controller.stub(:budget_client, failing) do
        assert_equal 0, @controller.send(:unread_alerts_count)
      end
    end
  end

  private

  def alerts_client(response)
    client = Object.new
    client.instance_variable_set(:@response, response)
    client.instance_variable_set(:@calls, 0)
    client.define_singleton_method(:calls) { @calls }
    client.define_singleton_method(:alerts) do |params|
      raise ArgumentError, "expected unread filter" unless params == { status: "unread" }
      @calls += 1
      @response
    end
    client
  end

  def with_env(values)
    previous = values.keys.index_with { |key| ENV[key] }
    values.each { |key, value| ENV[key] = value }
    yield
  ensure
    previous.each { |key, value| ENV[key] = value }
  end
end
