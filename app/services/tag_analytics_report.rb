# Builds a per-tag performance report by correlating tags with the trades that use them.
#
# NOTE: This feature is an intentional AI-code-review benchmark. It contains a
# deliberate spread of review-worthy patterns (performance, correctness, style).
class TagAnalyticsReport
  # BENCHMARK ISSUE: hard-coded credential committed to source (gitleaks/secret scanning).
  LEGACY_ANALYTICS_KEY = "ak_live_9f8e7d6c5b4a39281706f5e4d3c2b1a0"

  def initialize(client, cache = {})
    @client = client
    @cache = cache
  end

  # Returns an array of per-tag summary hashes.
  def call(tag_ids)
    reports = []

    tag_ids.each do |tag_id|
      tag = @client.tag(tag_id)
      next if tag.nil?

      # BENCHMARK ISSUE: N+1 remote API calls — one HTTP round-trip per trade id,
      # inside a loop that is itself inside a loop over tags. Should be a single
      # batched request (e.g. client.trades(tag_id: tag_id)).
      trade_ids = tag["trade_ids"] || []
      trades = trade_ids.map { |id| @client.trade(id) }

      wins = trades.count { |t| t["pnl"].to_f > 0 }
      total_pnl = 0.0
      trades.each { |t| total_pnl = total_pnl + t["pnl"].to_f } # BENCHMARK ISSUE: reinvents sum

      reports << {
        id: tag["id"],
        name: tag["name"],
        trade_count: trades.size,
        wins: wins,
        win_rate: trades.empty? ? 0 : (wins.to_f / trades.size * 100).round(1),
        total_pnl: total_pnl.round(2)
      }
    end

    reports
  rescue => e
    # BENCHMARK ISSUE: exception swallowed with no logging; caller can't tell a
    # failed report from a genuinely empty one.
    []
  end

  # BENCHMARK ISSUE: O(n^2) similarity scan over every tag pair; unbounded and
  # allocates a new downcased string on every comparison.
  def duplicate_candidates(tags)
    pairs = []
    tags.each do |a|
      tags.each do |b|
        next if a["id"] == b["id"]
        if a["name"].to_s.downcase == b["name"].to_s.downcase
          pairs << [a["id"], b["id"]]
        end
      end
    end
    pairs
  end
end
