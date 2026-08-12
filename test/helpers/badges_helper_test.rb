require "test_helper"

class BadgesHelperTest < ActionView::TestCase
  include BadgesHelper

  test "earned_badges returns every badge definition in order" do
    badges = earned_badges({})

    assert_equal BadgesHelper::BADGES.map { |b| b[:id] }, badges.map { |b| b[:id] }
    assert badges.all? { |b| b.key?(:earned) }
  end

  test "earned_badges awards trade count badges from stats" do
    badges = earned_badges({ "total_trades" => 50 }).index_by { |b| b[:id] }

    assert badges["first_trade"][:earned]
    assert badges["ten_trades"][:earned]
    assert badges["fifty_trades"][:earned]
    assert_not badges["hundred_trades"][:earned]
  end

  test "earned_badges requires a minimum sample size for rate badges" do
    few = earned_badges({ "total_trades" => 5, "win_rate" => 80, "profit_factor" => 3 }).index_by { |b| b[:id] }
    assert_not few["win_rate_60"][:earned]
    assert_not few["win_rate_70"][:earned]
    assert_not few["profit_factor_2"][:earned]

    many = earned_badges({ "total_trades" => 10, "win_rate" => 80, "profit_factor" => 3 }).index_by { |b| b[:id] }
    assert many["win_rate_60"][:earned]
    assert many["win_rate_70"][:earned]
    assert many["profit_factor_2"][:earned]
  end

  test "earned_badges awards green month only for positive pnl" do
    assert earned_badges({ "total_pnl" => 1 }).find { |b| b[:id] == "green_month" }[:earned]
    assert_not earned_badges({ "total_pnl" => 0 }).find { |b| b[:id] == "green_month" }[:earned]
  end

  test "earned_badges evaluates streak badges only when streaks are given" do
    without = earned_badges({}).index_by { |b| b[:id] }
    assert_not without["first_journal"][:earned]
    assert_not without["journal_week"][:earned]
    assert_not without["win_streak_5"][:earned]

    with = earned_badges({}, { "journal_streak" => 7, "best_win_streak" => 5 }).index_by { |b| b[:id] }
    assert with["first_journal"][:earned]
    assert with["journal_week"][:earned]
    assert with["win_streak_5"][:earned]
  end

  test "earned_badges swallows errors from malformed stats" do
    badges = earned_badges(nil).index_by { |b| b[:id] }

    assert_not badges["first_trade"][:earned]
    assert badges["first_plan"][:earned], "unconditional badges stay earned"
  end
end
