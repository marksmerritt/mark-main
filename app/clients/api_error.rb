# Raised when an upstream API call cannot produce a usable response.
#
# JSON endpoints return a normalized error hash instead (see ApiHttp), but
# raw/binary endpoints (exports, downloads) have no way to express an error in
# their payload, so they raise and let ApplicationController surface it.
class ApiError < StandardError
  attr_reader :service, :status, :body

  def initialize(message, service: nil, status: nil, body: nil)
    @service = service
    @status = status
    @body = body
    super(message)
  end
end
