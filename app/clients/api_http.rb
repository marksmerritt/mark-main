require "net/http"

# Connection handling and error normalization shared by the JSON API clients.
#
# JSON requests never raise for network or upstream failures: they return a hash
# with an "error" key so callers can render partial pages. Every failure is
# logged so it is not silently lost. Raw requests raise ApiError because their
# payload (CSV, markdown, ...) cannot carry an error.
module ApiHttp
  NETWORK_ERRORS = [
    Errno::ECONNREFUSED,
    Errno::ECONNRESET,
    Errno::EHOSTUNREACH,
    Errno::ENETUNREACH,
    Errno::ETIMEDOUT,
    SocketError,
    Net::OpenTimeout,
    Net::ReadTimeout,
    Net::WriteTimeout
  ].freeze

  IDEMPOTENT_METHODS = %w[GET HEAD OPTIONS].freeze

  def self.included(base)
    base.extend(ClassMethods)
  end

  module ClassMethods
    def api_service(name:, thread_key:)
      @api_service_name = name
      @api_thread_key = thread_key
    end

    def api_service_name
      @api_service_name
    end

    def api_thread_key
      @api_thread_key
    end

    def connection
      Thread.current[api_thread_key] ||= begin
        uri = URI(self::BASE_URL)
        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = uri.scheme == "https"
        http.open_timeout = 5
        http.read_timeout = 10
        http.keep_alive_timeout = 30
        http.start
        http
      end
    end

    def reset_connection
      Thread.current[api_thread_key] = nil
    end

    def execute(uri, request)
      parse_response(connection.request(request), uri, request)
    rescue IOError, Errno::EPIPE
      reset_connection
      raise
    rescue *NETWORK_ERRORS => e
      reset_connection
      log_failure(uri, request, e)
      { "error" => "connection_failed", "message" => "#{api_service_name} is not reachable" }
    end

    def execute_raw(uri, request)
      response = connection.request(request)
      return response.body.to_s if response.is_a?(Net::HTTPSuccess)

      log_failure(uri, request, "responded #{response.code}")
      raise ApiError.new(
        "#{api_service_name} returned #{response.code}",
        service: api_service_name,
        status: response.code,
        body: response.body
      )
    rescue IOError, Errno::EPIPE
      reset_connection
      raise
    rescue *NETWORK_ERRORS => e
      reset_connection
      log_failure(uri, request, e)
      raise ApiError.new("#{api_service_name} is not reachable", service: api_service_name)
    end

    def parse_response(response, uri = nil, request = nil)
      case response
      when Net::HTTPNoContent
        { "success" => true }
      when Net::HTTPSuccess
        body = response.body.to_s
        body.strip.empty? ? { "success" => true } : JSON.parse(body)
      else
        log_failure(uri, request, "responded #{response.code}")
        { "error" => response.code, "message" => parse_error_body(response) }
      end
    rescue JSON::ParserError => e
      log_failure(uri, request, e)
      { "error" => "invalid_response", "message" => "#{api_service_name} returned a malformed response" }
    end

    def parse_error_body(response)
      JSON.parse(response.body.to_s)
    rescue JSON::ParserError
      response.body
    end

    def log_failure(uri, request, error)
      target = [ request&.method, uri ].compact.join(" ").presence || "request"
      detail = error.is_a?(Exception) ? "#{error.class}: #{error.message}" : error
      Rails.logger.error("[#{api_service_name}] #{target} #{detail}")
    end
  end

  private

  # A dropped keep-alive connection may have delivered the request already, so
  # only idempotent methods are safe to replay.
  def replayable?(request)
    IDEMPOTENT_METHODS.include?(request.method)
  end

  def perform(uri, request)
    self.class.execute(uri, request)
  rescue IOError, Errno::EPIPE => e
    return self.class.execute(uri, request) if replayable?(request)

    self.class.log_failure(uri, request, e)
    { "error" => "connection_failed", "message" => "#{self.class.api_service_name} closed the connection; the request may not have completed" }
  end

  def perform_raw(uri, request)
    self.class.execute_raw(uri, request)
  rescue IOError, Errno::EPIPE => e
    raise ApiError.new("#{self.class.api_service_name} closed the connection", service: self.class.api_service_name) unless replayable?(request)

    self.class.log_failure(uri, request, e)
    self.class.execute_raw(uri, request)
  end
end
