require "net/http"

# Shared HTTP plumbing for the JSON API clients.
#
# Subclasses declare a BASE_URL and a SERVICE_NAME and get the request
# builders, keep-alive connection pooling and response parsing from here.
class ApiClientBase
  def initialize(token)
    @token = token
  end

  class << self
    def base_url
      self::BASE_URL
    end

    def service_name
      self::SERVICE_NAME
    end

    def connection_key
      @connection_key ||= :"#{name.underscore.delete_suffix("_client")}_http"
    end

    def connection
      Thread.current[connection_key] ||= begin
        uri = URI(base_url)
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
      Thread.current[connection_key] = nil
    end

    def execute(request)
      parse_response(connection.request(request))
    rescue IOError, Errno::EPIPE
      reset_connection
      raise
    rescue Errno::ECONNREFUSED, Net::OpenTimeout, Net::ReadTimeout
      reset_connection
      { "error" => "connection_failed", "message" => "#{service_name} is not reachable" }
    end

    def execute_raw(request)
      connection.request(request).body
    rescue IOError, Errno::EPIPE
      reset_connection
      raise
    rescue Errno::ECONNREFUSED, Net::OpenTimeout, Net::ReadTimeout
      reset_connection
      nil
    end

    def parse_response(response)
      case response
      when Net::HTTPNoContent
        { "success" => true }
      when Net::HTTPSuccess
        JSON.parse(response.body)
      else
        body = begin JSON.parse(response.body) rescue response.body end
        { "error" => response.code, "message" => body }
      end
    end

    def authenticate(login:, password:)
      uri = URI("#{base_url}/api/v1/auth/token")
      request = Net::HTTP::Post.new(uri)
      request["Content-Type"] = "application/json"
      request.body = { login: login, password: password }.to_json
      execute(request)
    end
  end

  private

  def get(path, params = {})
    request = build(Net::HTTP::Get, path, params: params)
    request["Accept"] = "application/json"
    perform(request)
  end

  def get_raw(path, params = {})
    perform_raw(build(Net::HTTP::Get, path, params: params))
  end

  def post(path, body)
    perform(build_json(Net::HTTP::Post, path, body))
  end

  def patch(path, body)
    perform(build_json(Net::HTTP::Patch, path, body))
  end

  def delete(path)
    perform(build(Net::HTTP::Delete, path))
  end

  def delete_with_body(path, body)
    perform(build_json(Net::HTTP::Delete, path, body))
  end

  def post_raw(path, body, content_type)
    request = build(Net::HTTP::Post, path)
    request["Content-Type"] = content_type
    request.body = body
    perform(request)
  end

  def build(request_class, path, params: {})
    uri = URI("#{self.class.base_url}#{path}")
    uri.query = URI.encode_www_form(params) if params.any?
    request = request_class.new(uri)
    request["Authorization"] = "Bearer #{@token}"
    request
  end

  def build_json(request_class, path, body)
    request = build(request_class, path)
    request["Content-Type"] = "application/json"
    request.body = body.to_json
    request
  end

  def perform(request)
    self.class.execute(request)
  rescue IOError, Errno::EPIPE
    self.class.execute(request) # retry once with a fresh connection
  end

  def perform_raw(request)
    self.class.execute_raw(request)
  rescue IOError, Errno::EPIPE
    self.class.execute_raw(request)
  end
end
