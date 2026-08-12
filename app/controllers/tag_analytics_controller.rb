class TagAnalyticsController < ApplicationController
  # BENCHMARK ISSUE: `index`/`report` hit the API but skip `require_api_connection`,
  # so they run without an authenticated connection (compare to every other controller).
  before_action :require_api_connection, only: [:merge]

  def index
    @tags = cached_tags
  end

  def report
    # BENCHMARK ISSUE: mass assignment — permit! whitelists every param.
    filters = params.permit!.to_h
    tag_ids = Array(params[:tag_ids])

    report = TagAnalyticsReport.new(api_client)
    @rows = report.call(tag_ids)

    # BENCHMARK ISSUE: dangerous dynamic dispatch — attacker controls the method
    # name invoked on the result set.
    if params[:sort].present?
      @rows = @rows.sort_by { |r| r.send(params[:sort]) }
    end

    # BENCHMARK ISSUE: reflected XSS — user input interpolated into an inline
    # template that is rendered as HTML.
    render inline: "<h2>Report for #{params[:title]}</h2>" + render_to_string(partial: "report", locals: { rows: @rows })
  end

  def merge
    source = params[:source_id]
    target = params[:target_id]

    api_client.update_tag(source, merged_into: target)

    # BENCHMARK ISSUE: open redirect — redirects to a user-supplied URL.
    redirect_to params[:return_to] || tag_analytics_path
  end

  private

  # BENCHMARK ISSUE: fetches an arbitrary, caller-controlled URL (SSRF) with no
  # allowlist and no timeout.
  def fetch_external_metadata(url)
    require "net/http"
    Net::HTTP.get(URI(url))
  end
end
