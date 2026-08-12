module ClientTestHelpers
  # Stands in for a started Net::HTTP connection.
  class FakeHttp
    attr_accessor :use_ssl, :open_timeout, :read_timeout, :keep_alive_timeout
    attr_reader :started, :requests

    def initialize(response = nil)
      @response = response
      @requests = []
    end

    def start
      @started = true
      self
    end

    def request(request)
      @requests << request
      @response
    end
  end

  # Builds a Net::HTTPResponse instance that behaves like a read response.
  def http_response(klass, code, body = nil)
    response = klass.new("1.1", code, klass.name.demodulize)
    response.instance_variable_set(:@body, body)
    response.instance_variable_set(:@read, true)
    response
  end

  # Captures the request an API method builds instead of sending it.
  def capture_request(client_class)
    captured = nil
    client_class.stub(:execute, ->(uri, request) { captured = { uri: uri, request: request }; { "ok" => true } }) do
      yield
    end
    captured
  end

  def request_headers(request)
    request.to_hash.transform_values(&:first)
  end
end
