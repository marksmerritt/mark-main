class ApplicationController < ActionController::Base
  include ApiConnected

  allow_browser versions: :modern

  rescue_from ApiError, with: :handle_api_error

  private

  def handle_api_error(error)
    Rails.logger.error("[#{error.service || "API"}] #{error.message} (status: #{error.status || "n/a"})")

    if request.format.json?
      render json: { error: error.message }, status: :bad_gateway
    else
      redirect_back fallback_location: root_path, alert: error.message
    end
  end
end
