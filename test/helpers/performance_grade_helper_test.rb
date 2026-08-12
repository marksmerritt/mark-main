require "test_helper"

class PerformanceGradeHelperTest < ActionView::TestCase
  STRONG_STATS = {
    "total_trades" => 10,
    "total_pnl" => 2_000,
    "win_rate" => 65,
    "profit_factor" => 2.5,
    "avg_win" => 300,
    "avg_loss" => -100,
    "winning_trades" => 6
  }.freeze

  test "performance_grade needs a hash with at least five trades" do
    assert_nil performance_grade(nil)
    assert_nil performance_grade("stats")
    assert_nil performance_grade({ "total_trades" => 4 })
  end

  test "performance_grade scores each category and grades the overall result" do
    grade = performance_grade(STRONG_STATS, { "sharpe_like" => 1.5 })

    assert_equal(
      { profitability: 70, win_rate: 85, risk_management: 88, consistency: 90, discipline: 85 },
      grade[:categories]
    )
    assert_equal({ profitability: "B", win_rate: "A", risk_management: "A", consistency: "A+", discipline: "A" },
      grade[:letters])
    assert_equal 84, grade[:overall]
    assert_equal "A-", grade[:letter]
  end

  test "performance_grade averages the other categories when no risk data is given" do
    grade = performance_grade(STRONG_STATS)

    assert_equal 83, grade[:categories][:discipline]
    assert_equal 83, grade[:overall]
  end

  test "performance_grade floors profitability at zero for losses" do
    grade = performance_grade(STRONG_STATS.merge("total_pnl" => -50_000))

    assert_equal 0, grade[:categories][:profitability]
  end

  test "performance_grade scores win rate bands" do
    assert_equal 60, performance_grade(STRONG_STATS.merge("win_rate" => 50))[:categories][:win_rate]
    assert_equal 44, performance_grade(STRONG_STATS.merge("win_rate" => 42))[:categories][:win_rate]
    assert_equal 30, performance_grade(STRONG_STATS.merge("win_rate" => 30))[:categories][:win_rate]
  end

  test "performance_grade scores risk management bands" do
    assert_equal 70, performance_grade(STRONG_STATS.merge("profit_factor" => 1.5))[:categories][:risk_management]
    assert_equal 40, performance_grade(STRONG_STATS.merge("profit_factor" => 1))[:categories][:risk_management]
    assert_equal 20, performance_grade(STRONG_STATS.merge("profit_factor" => 0.5))[:categories][:risk_management]
  end

  test "performance_grade scores consistency from the payoff ratio" do
    assert_equal 70, performance_grade(STRONG_STATS.merge("avg_win" => 150))[:categories][:consistency]
    assert_equal 50, performance_grade(STRONG_STATS.merge("avg_win" => 100))[:categories][:consistency]
    assert_equal 25, performance_grade(STRONG_STATS.merge("avg_win" => 50))[:categories][:consistency]
  end

  test "performance_grade falls back to winning trades when there is no average loss" do
    no_loss = STRONG_STATS.merge("avg_loss" => 0)

    assert_equal 80, performance_grade(no_loss)[:categories][:consistency]
    assert_equal 50, performance_grade(no_loss.merge("winning_trades" => 0))[:categories][:consistency]
  end

  test "performance_grade scores discipline from the sharpe-like risk metric" do
    assert_equal 100, performance_grade(STRONG_STATS, { "sharpe_like" => 3 })[:categories][:discipline]
    assert_equal 60, performance_grade(STRONG_STATS, { "sharpe_like" => 0.5 })[:categories][:discipline]
    assert_equal 40, performance_grade(STRONG_STATS, { "sharpe_like" => 0 })[:categories][:discipline]
    assert_equal 0, performance_grade(STRONG_STATS, { "sharpe_like" => -2 })[:categories][:discipline]
  end

  test "score_to_letter covers every grade band" do
    assert_equal "A+", score_to_letter(100)
    assert_equal "A", score_to_letter(85)
    assert_equal "A-", score_to_letter(80)
    assert_equal "B+", score_to_letter(75)
    assert_equal "B", score_to_letter(70)
    assert_equal "B-", score_to_letter(65)
    assert_equal "C+", score_to_letter(60)
    assert_equal "C", score_to_letter(55)
    assert_equal "C-", score_to_letter(50)
    assert_equal "D", score_to_letter(45)
    assert_equal "F", score_to_letter(10)
  end

  test "grade_color_class maps a letter to its css class" do
    assert_equal "grade-a", grade_color_class("A-")
    assert_equal "grade-b", grade_color_class("B+")
    assert_equal "grade-c", grade_color_class("C")
    assert_equal "grade-d", grade_color_class("D")
    assert_equal "grade-f", grade_color_class("F")
  end
end
