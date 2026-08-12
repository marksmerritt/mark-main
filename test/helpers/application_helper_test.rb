require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "pnl_class treats zero and positive values as positive" do
    assert_equal "positive", pnl_class(0)
    assert_equal "positive", pnl_class(12.5)
    assert_equal "positive", pnl_class("3.10")
  end

  test "pnl_class treats negative values as negative" do
    assert_equal "negative", pnl_class(-0.01)
    assert_equal "negative", pnl_class("-250")
  end

  test "pnl_display renders an em dash for nil" do
    assert_equal "<span>—</span>", pnl_display(nil)
  end

  test "pnl_display renders currency with the sign class" do
    assert_equal "<span class=\"positive\">$1,250.00</span>", pnl_display(1250)
    assert_equal "<span class=\"negative\">-$40.50</span>", pnl_display(-40.5)
  end

  test "time_ago_short returns empty string for nil" do
    assert_equal "", time_ago_short(nil)
  end

  test "time_ago_short picks the largest fitting unit" do
    freeze_time do
      now = Time.current
      assert_equal "0s", time_ago_short(now)
      assert_equal "45s", time_ago_short(now - 45.seconds)
      assert_equal "5m", time_ago_short(now - 5.minutes)
      assert_equal "3h", time_ago_short(now - 3.hours)
      assert_equal "2d", time_ago_short(now - 2.days)
      assert_equal "2w", time_ago_short(now - 15.days)
      assert_equal "2mo", time_ago_short(now - 65.days)
    end
  end

  test "time_ago_short parses string timestamps" do
    freeze_time do
      assert_equal "1h", time_ago_short(1.hour.ago.iso8601)
    end
  end

  test "badge_for returns empty string when status is blank" do
    assert_equal "", badge_for(nil)
    assert_equal "", badge_for("")
  end

  test "badge_for capitalizes the status and namespaces the css class" do
    assert_equal "<span class=\"badge badge-open\">Open</span>", badge_for("open")
  end

  test "mood_badge returns empty string when mood is blank" do
    assert_equal "", mood_badge(nil)
    assert_equal "", mood_badge("  ")
  end

  test "mood_badge keeps the mood text verbatim" do
    assert_equal "<span class=\"badge badge-mood\">calm</span>", mood_badge("calm")
  end

  test "icon merges extra classes and drops nil ones" do
    assert_equal "<span class=\"material-icons-outlined\">flag</span>", icon("flag")
    assert_equal "<span class=\"material-icons-outlined lg\">flag</span>", icon("flag", class: "lg")
  end

  test "outcome_badge returns empty string for nil pnl" do
    assert_equal "", outcome_badge(nil)
  end

  test "outcome_badge distinguishes wins, losses and breakeven" do
    assert_includes outcome_badge(10), "outcome-win"
    assert_includes outcome_badge(10), ">W<"
    assert_includes outcome_badge("-3.5"), "outcome-loss"
    assert_includes outcome_badge(0), "outcome-breakeven"
    assert_includes outcome_badge(0), ">BE<"
  end

  test "normalize_val scales a value into 0-100 within the array range" do
    arr = [ 10, 20, 30 ]
    assert_equal 0.0, normalize_val(10, arr)
    assert_equal 50.0, normalize_val(20, arr)
    assert_equal 100.0, normalize_val(30, arr)
    assert_equal 25.0, normalize_val("15", arr)
  end

  test "normalize_val returns the midpoint when the range is flat" do
    assert_equal 50, normalize_val(7, [ 7, 7 ])
  end
end
