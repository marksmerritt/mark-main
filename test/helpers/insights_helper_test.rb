require "test_helper"

class InsightsHelperTest < ActionView::TestCase
  include InsightsHelper

  test "trading_insights needs a hash with at least five trades" do
    assert_empty trading_insights(nil)
    assert_empty trading_insights("stats")
    assert_empty trading_insights({ "total_trades" => 4, "win_rate" => 80 })
  end

  test "trading_insights praises a win rate above target" do
    insights = trading_insights({ "total_trades" => 10, "win_rate" => 65 })

    assert_equal 1, insights.size
    assert_equal "positive", insights.first[:type]
    assert_includes insights.first[:text], "65.0% win rate"
  end

  test "trading_insights flags a mid and low win rate differently" do
    assert_equal "neutral", trading_insights({ "total_trades" => 10, "win_rate" => 55 }).first[:type]
    assert_equal "warning", trading_insights({ "total_trades" => 10, "win_rate" => 45 }).first[:type]
  end

  test "trading_insights reports profit factor extremes" do
    good = trading_insights({ "total_trades" => 10, "profit_factor" => 2.5 })
    assert_equal [ "positive" ], good.map { |i| i[:type] }

    bad = trading_insights({ "total_trades" => 10, "profit_factor" => 0.5 })
    assert_includes bad.first[:text], "Profit factor below 1.0"
  end

  test "trading_insights compares average win against average loss" do
    small_wins = trading_insights({ "total_trades" => 10, "avg_win" => 50, "avg_loss" => -200 })
    assert_includes small_wins.first[:text], "Let winners run longer"

    big_wins = trading_insights({ "total_trades" => 10, "avg_win" => 300, "avg_loss" => -100 })
    assert_includes big_wins.first[:text], "3.0:1"
  end

  test "trading_insights warns about losing streaks and missing journal entries" do
    insights = trading_insights(
      { "total_trades" => 10 },
      { "current_losing_day_streak" => 6, "journal_entry_streak" => 0 }
    )

    assert_includes insights.map { |i| i[:text] }.join, "6-day losing streak"
    assert_includes insights.map { |i| i[:text] }.join, "haven't journaled today"
  end

  test "trading_insights returns at most three insights" do
    insights = trading_insights(
      { "total_trades" => 20, "win_rate" => 65, "profit_factor" => 3, "avg_win" => 400, "avg_loss" => -100 },
      { "current_losing_day_streak" => 9, "journal_entry_streak" => 0 }
    )

    assert_equal 3, insights.size
  end

  test "earned_badges requires a stats hash" do
    assert_empty earned_badges(nil)
    assert_empty earned_badges([])
  end

  test "earned_badges returns trade and profit badges without streaks" do
    badges = earned_badges({ "total_trades" => 50, "win_rate" => 65, "profit_factor" => 2.5, "total_pnl" => 900 })

    assert_equal 7, badges.size
    earned = badges.select { |b| b[:earned] }.map { |b| b[:name] }
    assert_equal [ "First Trade", "10 Trades", "50 Club", "Profitable", "Sharp Shooter", "Risk Manager" ], earned
  end

  test "earned_badges adds streak badges when streaks are present" do
    badges = earned_badges(
      { "total_trades" => 1 },
      { "best_win_streak" => 5, "journal_entry_streak" => 30 }
    )

    assert_equal 10, badges.size
    assert badges.find { |b| b[:name] == "Hot Streak" }[:earned]
    assert badges.find { |b| b[:name] == "Journaler" }[:earned]
    assert badges.find { |b| b[:name] == "Iron Will" }[:earned]
  end

  test "financial_health_score returns nil when no component has data" do
    assert_nil financial_health_score(stats: nil, streaks: nil, budget: nil, notes_stats: nil)
    assert_nil financial_health_score(stats: { "total_trades" => 2 }, budget: { "income" => 0 })
  end

  test "financial_health_score weights every available component" do
    result = financial_health_score(
      stats: { "total_trades" => 10, "win_rate" => 70, "profit_factor" => 3, "total_pnl" => 1_000 },
      streaks: { "journal_entry_streak" => 7 },
      budget: { "income" => 1_000, "total_spent" => 500, "total_planned" => 600, "remaining" => 10 },
      notes_stats: { "total_notes" => 10, "recent_count" => 2 }
    )

    assert_equal({ trading: 100, journal: 76, budget: 100, notes: 55 }, result[:components])
    assert_equal({ trading: 35, journal: 15, budget: 35, notes: 15 }, result[:weights])
    assert_equal 90, result[:overall]
    assert_equal "A+", result[:grade]
  end

  test "financial_health_score reweights when only one component has data" do
    result = financial_health_score(streaks: { "journal_entry_streak" => 1 })

    assert_equal({ journal: 8 }, result[:components])
    assert_equal 8, result[:overall]
    assert_equal "F", result[:grade]
  end

  test "financial_health_score gives partial credit for a small budget overrun" do
    result = financial_health_score(
      budget: { "income" => 1_000, "total_spent" => 1_050, "total_planned" => 1_000, "remaining" => -50 }
    )

    # 50 baseline + 15 (within 10% of plan)
    assert_equal({ budget: 65 }, result[:components])
  end

  test "financial_health_score penalises losses and overspending" do
    result = financial_health_score(
      stats: { "total_trades" => 10, "win_rate" => 30, "profit_factor" => 0.4, "total_pnl" => -500 },
      budget: { "income" => 1_000, "total_spent" => 2_000, "total_planned" => 1_000, "remaining" => -1_000 }
    )

    assert_equal({ trading: 40, budget: 50 }, result[:components])
    assert_equal 45, result[:overall]
  end

  test "score_grade and score_color describe each band" do
    assert_equal "A+", score_grade(95)
    assert_equal "A", score_grade(85)
    assert_equal "B", score_grade(75)
    assert_equal "C", score_grade(65)
    assert_equal "D", score_grade(55)
    assert_equal "F", score_grade(20)

    assert_equal "var(--positive)", score_color(85)
    assert_equal "#ea8600", score_color(65)
    assert_equal "#f59e0b", score_color(45)
    assert_equal "var(--negative)", score_color(10)
  end

  test "deep_trade_analysis needs a hash with at least three trades" do
    assert_empty deep_trade_analysis(nil)
    assert_empty deep_trade_analysis({ "total_trades" => 2 })
  end

  test "deep_trade_analysis surfaces concentration, outliers and expectancy" do
    analysis = deep_trade_analysis(
      "total_trades" => 10,
      "win_rate" => 50,
      "profit_factor" => 1.2,
      "avg_win" => 100,
      "avg_loss" => -100,
      "total_pnl" => 500,
      "largest_win" => 400,
      "largest_loss" => -1_000
    )

    assert_equal [ "Profit Concentration Risk", "Loss Outlier Detected", "Trade Expectancy" ], analysis.map { |a| a[:title] }
    assert_includes analysis[0][:text], "80.0% of total profits"
    assert_includes analysis[1][:text], "10.0x your average loss"
    assert_equal "negative", analysis[2][:type]
  end

  test "deep_trade_analysis recognises a strong risk reward profile" do
    analysis = deep_trade_analysis(
      "total_trades" => 10,
      "win_rate" => 50,
      "profit_factor" => 3,
      "avg_win" => 300,
      "avg_loss" => -100,
      "total_pnl" => 1_000,
      "largest_win" => 200,
      "largest_loss" => -150
    )

    assert_equal [ "Trade Expectancy", "Strong Risk/Reward Profile" ], analysis.map { |a| a[:title] }
    assert_equal "positive", analysis.first[:type]
  end

  test "deep_trade_analysis warns when the edge needs improvement" do
    analysis = deep_trade_analysis(
      "total_trades" => 10,
      "win_rate" => 45,
      "profit_factor" => 0.8,
      "avg_win" => 80,
      "avg_loss" => -100,
      "total_pnl" => -200
    )

    assert_includes analysis.map { |a| a[:title] }, "Edge Needs Improvement"
  end

  test "deep_trade_analysis derives trade frequency from recent trades" do
    trades = (0..19).map { |i| { "entry_time" => (Date.new(2024, 5, 1) + (i % 5)).to_s } }
    stats = { "total_trades" => 20, "win_rate" => 50, "avg_win" => 100, "avg_loss" => -100, "total_pnl" => 100 }

    high = deep_trade_analysis(stats, trades)
    assert_includes high.map { |a| a[:title] }, "High Trade Frequency"

    sparse = [
      { "entry_time" => "2024-01-01" }, { "entry_time" => "2024-03-01" },
      { "entry_time" => "2024-05-01" }, { "entry_time" => "2024-07-01" },
      { "entry_time" => "2024-09-01" }
    ]
    assert_includes deep_trade_analysis(stats, sparse).map { |a| a[:title] }, "Low Trade Frequency"
  end

  test "deep_trade_analysis ignores unparseable entry times and returns at most four items" do
    trades = (0..19).map { |i| { "entry_time" => (Date.new(2024, 5, 1) + (i % 5)).to_s } } + [ { "entry_time" => "nope" } ]
    analysis = deep_trade_analysis(
      {
        "total_trades" => 20,
        "win_rate" => 50,
        "profit_factor" => 1.2,
        "avg_win" => 80,
        "avg_loss" => -100,
        "total_pnl" => 500,
        "largest_win" => 400,
        "largest_loss" => -1_000
      },
      trades
    )

    assert_equal 4, analysis.size
  end
end
