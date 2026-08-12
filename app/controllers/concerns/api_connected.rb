module ApiConnected
  extend ActiveSupport::Concern

  included do
    helper_method :api_token, :cached_tags, :notes_api_token, :cached_notes_tags, :budget_api_token, :unread_alerts_count
  end

  private

  # -- Error handling helpers --

  # The API clients return a hash with an "error" key instead of raising for
  # JSON endpoints, so mutations must check the response before reporting
  # success to the user.
  def api_error?(result)
    return true if result.nil?
    return false unless result.is_a?(Hash)

    result["error"].present? || result["errors"].present?
  end

  def api_error_message(result, fallback = "The request could not be completed.")
    return fallback unless result.is_a?(Hash)

    message = result["errors"].presence || result["message"].presence || result["error"].presence
    message = message.values.flatten.join(", ") if message.is_a?(Hash)
    message = message.join(", ") if message.is_a?(Array)
    message.to_s.presence || fallback
  end

  # Performs an API call, logging the failure and returning `default` so a
  # dashboard still renders with partial data rather than the error
  # disappearing without a trace.
  def api_fetch(default = nil, label: nil)
    yield
  rescue StandardError => e
    Rails.logger.error("[#{label || api_context}] API call failed: #{e.class}: #{e.message}")
    default
  end

  # Same as #api_fetch, in a background thread.
  def api_thread(default = nil, label: nil)
    context = label || api_context
    Thread.new { api_fetch(default, label: context) { yield } }
  end

  def api_context
    "#{controller_name}##{action_name}"
  end

  # -- Trading Journal API --

  def api_client
    @api_client ||= TradingJournalClient.new(api_token)
  end

  def api_token
    ENV["TRADING_JOURNAL_TOKEN"]
  end

  def require_api_connection
    redirect_to root_path, alert: "Trading Journal is not connected." unless api_token.present?
  end

  def cached_tags
    @cached_tags ||= begin
      result = api_client.tags
      result.is_a?(Array) ? result : []
    end
  end

  # -- Notes API --

  def notes_client
    @notes_client ||= NotesApiClient.new(notes_api_token)
  end

  def notes_api_token
    ENV["NOTES_API_TOKEN"]
  end

  def require_notes_connection
    redirect_to root_path, alert: "Notes API is not connected." unless notes_api_token.present?
  end

  def cached_notes_tags
    @cached_notes_tags ||= notes_client.tags
  end

  # -- Budget API --

  def budget_client
    @budget_client ||= BudgetApiClient.new(budget_api_token)
  end

  def budget_api_token
    ENV["BUDGET_API_TOKEN"]
  end

  def require_budget_connection
    redirect_to root_path, alert: "Budget API is not connected." unless budget_api_token.present?
  end

  def unread_alerts_count
    return @unread_alerts_count if defined?(@unread_alerts_count)
    @unread_alerts_count = if budget_api_token.present?
      result = budget_client.alerts(status: "unread")
      alerts = result.is_a?(Hash) ? (result["alerts"] || []) : Array(result)
      alerts.count
    else
      0
    end
  rescue StandardError => e
    Rails.logger.error("[unread_alerts_count] #{e.class}: #{e.message}")
    @unread_alerts_count = 0
  end
end
