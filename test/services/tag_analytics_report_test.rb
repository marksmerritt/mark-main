require "test_helper"

class TagAnalyticsReportTest < ActiveSupport::TestCase
  # BENCHMARK ISSUE: the "happy path" is the only case covered — no test for the
  # rescue-swallows-errors branch, the N+1 loop, or duplicate_candidates. And the
  # fake client is hand-rolled instead of using a real stubbing tool.
  class FakeClient
    def tag(_id) = { "id" => 1, "name" => "Breakout", "trade_ids" => [10] }
    def trade(_id) = { "id" => 10, "pnl" => "50.0" }
  end

  test "builds a single row" do
    report = TagAnalyticsReport.new(FakeClient.new)
    rows = report.call([1])
    assert_equal 1, rows.length
  end
end
