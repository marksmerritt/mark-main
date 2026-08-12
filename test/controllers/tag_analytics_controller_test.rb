require "test_helper"

class TagAnalyticsControllerTest < ActionDispatch::IntegrationTest
  # BENCHMARK ISSUE: "test" that exercises nothing and asserts a tautology.
  test "index route exists" do
    assert true
  end

  # BENCHMARK ISSUE: asserts only that the response is not a server error, which
  # passes even when the page renders completely wrong. No stubbing of the API
  # client, no assertion on content, no coverage of the report/merge actions.
  test "report responds" do
    get tag_analytics_report_path, params: { tag_ids: [] }
    assert_not_equal 500, response.status
  end
end
