require "test_helper"

class BudgetHelperTest < ActionView::TestCase
  test "budget_progress_class maps spend percentage to a severity class" do
    assert_equal "progress-safe", budget_progress_class(0)
    assert_equal "progress-safe", budget_progress_class(49.9)
    assert_equal "progress-warning", budget_progress_class(65)
    assert_equal "progress-caution", budget_progress_class(95)
    assert_equal "progress-over", budget_progress_class(120)
    assert_equal "progress-over", budget_progress_class(-1)
  end

  test "budget_month_name formats month and year" do
    assert_equal "March 2024", budget_month_name(3, 2024)
  end

  test "budget_month_name defaults to the current year" do
    assert_equal "January #{Date.current.year}", budget_month_name(1)
  end

  test "debt_type_label uses the known label or titleizes the raw type" do
    assert_equal "Credit Card", debt_type_label("credit_card")
    assert_equal "Mortgage", debt_type_label("mortgage")
    assert_equal "Home Equity", debt_type_label("home_equity")
    assert_nil debt_type_label(nil)
  end

  test "frequency_label uses the known label or titleizes the raw frequency" do
    assert_equal "Bi-weekly", frequency_label("biweekly")
    assert_equal "Annually", frequency_label("annually")
    assert_equal "Every Other Day", frequency_label("every_other_day")
    assert_nil frequency_label(nil)
  end

  test "calendar_bills_for_date ignores items without a parseable due date" do
    items = [
      { "id" => 1, "next_due" => nil, "frequency" => "monthly" },
      { "id" => 2, "next_due" => "", "frequency" => "monthly" },
      { "id" => 3, "next_due" => "not-a-date", "frequency" => "monthly" }
    ]

    assert_empty calendar_bills_for_date(items, Date.new(2024, 5, 10))
  end

  test "calendar_bills_for_date matches weekly bills on the same weekday" do
    item = { "next_due" => "2024-05-06", "frequency" => "weekly" } # Monday

    assert_equal [ item ], calendar_bills_for_date([ item ], Date.new(2024, 5, 20))
    assert_empty calendar_bills_for_date([ item ], Date.new(2024, 5, 21))
  end

  test "calendar_bills_for_date matches biweekly bills every fourteen days" do
    item = { "next_due" => "2024-05-06", "frequency" => "biweekly" }

    assert_equal [ item ], calendar_bills_for_date([ item ], Date.new(2024, 5, 20))
    assert_empty calendar_bills_for_date([ item ], Date.new(2024, 5, 13))
  end

  test "calendar_bills_for_date matches monthly bills on the same day of month" do
    item = { "next_due" => "2024-05-15", "frequency" => "monthly" }

    assert_equal [ item ], calendar_bills_for_date([ item ], Date.new(2024, 8, 15))
    assert_empty calendar_bills_for_date([ item ], Date.new(2024, 8, 16))
  end

  test "calendar_bills_for_date matches quarterly bills every third month" do
    item = { "next_due" => "2024-01-10", "frequency" => "quarterly" }

    assert_equal [ item ], calendar_bills_for_date([ item ], Date.new(2024, 4, 10))
    assert_empty calendar_bills_for_date([ item ], Date.new(2024, 5, 10))
  end

  test "calendar_bills_for_date matches annual bills on the same month and day" do
    item = { "next_due" => "2024-02-29", "frequency" => "annually" }

    assert_equal [ item ], calendar_bills_for_date([ item ], Date.new(2028, 2, 29))
    assert_empty calendar_bills_for_date([ item ], Date.new(2028, 3, 29))
  end

  test "calendar_bills_for_date falls back to an exact date match" do
    item = { "next_due" => "2024-05-15", "frequency" => "one_time" }

    assert_equal [ item ], calendar_bills_for_date([ item ], Date.new(2024, 5, 15))
    assert_empty calendar_bills_for_date([ item ], Date.new(2024, 6, 15))
  end

  test "zero_based_indicator reports a balanced budget" do
    assert_equal "<span class=\"badge badge-success\">Zero-Based</span>",
      zero_based_indicator({ "remaining" => 0.005 })
  end

  test "zero_based_indicator reports unassigned and overspent amounts" do
    assert_equal "<span class=\"badge badge-warning\">$250.00 unassigned</span>",
      zero_based_indicator({ "remaining" => 250 })
    assert_equal "<span class=\"badge badge-danger\">$75.50 over</span>",
      zero_based_indicator({ "remaining" => -75.5 })
  end

  test "financial_health_score only credits the debt-free band without any signal" do
    assert_equal 25, financial_health_score(overview: nil, budget: nil, debt: nil, net_worth: nil, recurring: nil)
  end

  test "financial_health_score awards a perfect score for healthy finances" do
    score = financial_health_score(
      overview: { "savings_rate" => 25, "budget_income" => 10_000, "total_spent" => 5_000 },
      budget: {},
      debt: { "total_minimum_payments" => 0 },
      net_worth: { "assets" => 60_000, "liabilities" => 0 },
      recurring: { "total_monthly" => 5_000 }
    )

    assert_equal 100, score
  end

  test "financial_health_score penalises overspending and debt load" do
    score = financial_health_score(
      overview: { "savings_rate" => 2, "budget_income" => 5_000, "total_spent" => 6_000 },
      budget: {},
      debt: { "total_minimum_payments" => 3_000 },
      net_worth: { "assets" => 6_000, "liabilities" => 0 },
      recurring: {}
    )

    # 5 (savings) + 5 (over budget) + 5 (dti > 50%) + 15 (1 month covered)
    assert_equal 30, score
  end

  test "financial_health_score scores emergency fund from recurring expenses when nothing is spent" do
    score = financial_health_score(
      overview: { "savings_rate" => 12, "budget_income" => 0, "total_spent" => 0 },
      budget: {},
      debt: { "total_minimum_payments" => 0 },
      net_worth: { "assets" => 12_000, "liabilities" => 2_000 },
      recurring: { "total_monthly" => 2_500 }
    )

    # 15 (savings) + 25 (no debt payments) + 20 (4 months covered)
    assert_equal 60, score
  end

  test "financial_health_score scores a thin emergency fund" do
    thin = financial_health_score(
      overview: { "savings_rate" => 0, "budget_income" => 5_000, "total_spent" => 5_000 },
      budget: {},
      debt: { "total_minimum_payments" => 0 },
      net_worth: { "assets" => 3_000, "liabilities" => 0 },
      recurring: {}
    )
    # 25 (within budget) + 25 (no debt payments) + 5 (0.6 months covered)
    assert_equal 55, thin

    underwater = financial_health_score(
      overview: { "savings_rate" => 0, "budget_income" => 5_000, "total_spent" => 5_000 },
      budget: {},
      debt: { "total_minimum_payments" => 0 },
      net_worth: { "assets" => 3_000, "liabilities" => 5_000 },
      recurring: {}
    )
    assert_equal 50, underwater
  end

  test "financial_health_score is bounded at one hundred" do
    score = financial_health_score(
      overview: { "savings_rate" => 90, "budget_income" => 10_000, "total_spent" => 1_000 },
      budget: {},
      debt: { "total_minimum_payments" => 0 },
      net_worth: { "assets" => 1_000_000, "liabilities" => 0 },
      recurring: {}
    )

    assert_equal 100, score
  end

  test "health_score_label and color describe each score band" do
    assert_equal "Excellent", health_score_label(95)
    assert_equal "Good", health_score_label(70)
    assert_equal "Fair", health_score_label(55)
    assert_equal "Needs Work", health_score_label(30)
    assert_equal "Critical", health_score_label(10)

    assert_equal "var(--positive)", health_score_color(100)
    assert_equal "var(--success, #22c55e)", health_score_color(89)
    assert_equal "var(--warning, #f59e0b)", health_score_color(69)
    assert_equal "#f97316", health_score_color(49)
    assert_equal "var(--negative)", health_score_color(0)
  end
end
