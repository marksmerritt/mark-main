require "test_helper"
require "minitest/mock"
require_relative "client_test_helpers"

class NotesApiClientTest < ActiveSupport::TestCase
  include ClientTestHelpers

  setup do
    @client = NotesApiClient.new("notes-tok")
    Thread.current[:notes_api_http] = nil
  end

  teardown do
    Thread.current[:notes_api_http] = nil
  end

  test "get requests build a path, query string and auth headers" do
    captured = capture_request(NotesApiClient) { @client.notes(notebook_id: 3, q: "rails") }

    assert_equal "/api/v1/notes", captured[:uri].path
    assert_equal "notebook_id=3&q=rails", captured[:uri].query
    assert_equal "Bearer notes-tok", request_headers(captured[:request])["authorization"]
    assert_equal "application/json", request_headers(captured[:request])["accept"]
  end

  test "note sub-resources are nested under the note id" do
    assert_equal "/api/v1/notes/9/backlinks", capture_request(NotesApiClient) { @client.note_backlinks(9) }[:uri].path
    assert_equal "/api/v1/notes/9/similar", capture_request(NotesApiClient) { @client.similar_notes(9) }[:uri].path
    assert_equal "/api/v1/notes/9/versions", capture_request(NotesApiClient) { @client.note_versions(9) }[:uri].path
    assert_equal "/api/v1/notes/9/versions/2/revert",
      capture_request(NotesApiClient) { @client.revert_note(9, 2) }[:uri].path
  end

  test "post requests wrap attributes in the resource key" do
    captured = capture_request(NotesApiClient) { @client.create_note(title: "Hi", body: "There") }

    assert_kind_of Net::HTTP::Post, captured[:request]
    assert_equal({ "note" => { "title" => "Hi", "body" => "There" } }, JSON.parse(captured[:request].body))
  end

  test "patch requests wrap attributes in the resource key" do
    captured = capture_request(NotesApiClient) { @client.update_notebook(4, name: "Trading") }

    assert_kind_of Net::HTTP::Patch, captured[:request]
    assert_equal "/api/v1/notebooks/4", captured[:uri].path
    assert_equal({ "notebook" => { "name" => "Trading" } }, JSON.parse(captured[:request].body))
  end

  test "sharing a note only sends an expiry when one is given" do
    without = capture_request(NotesApiClient) { @client.share_note(5) }
    assert_equal({}, JSON.parse(without[:request].body))

    with = capture_request(NotesApiClient) { @client.share_note(5, expires_in: 3600) }
    assert_equal({ "expires_in" => 3600 }, JSON.parse(with[:request].body))
  end

  test "delete requests carry the token and no body" do
    captured = capture_request(NotesApiClient) { @client.delete_note(11) }

    assert_kind_of Net::HTTP::Delete, captured[:request]
    assert_equal "/api/v1/notes/11", captured[:uri].path
    assert_nil captured[:request].body
    assert_equal "Bearer notes-tok", request_headers(captured[:request])["authorization"]
  end

  test "unsharing a note deletes the share resource" do
    captured = capture_request(NotesApiClient) { @client.unshare_note(5) }

    assert_kind_of Net::HTTP::Delete, captured[:request]
    assert_equal "/api/v1/notes/5/share", captured[:uri].path
  end

  test "bulk operations post collections of note ids" do
    tagged = capture_request(NotesApiClient) { @client.bulk_tag_notes([ 1, 2 ], [ 7 ]) }
    assert_equal({ "note_ids" => [ 1, 2 ], "tag_ids" => [ 7 ] }, JSON.parse(tagged[:request].body))

    moved = capture_request(NotesApiClient) { @client.bulk_move_notes([ 1 ], 4) }
    assert_equal({ "note_ids" => [ 1 ], "notebook_id" => 4 }, JSON.parse(moved[:request].body))

    pinned = capture_request(NotesApiClient) { @client.bulk_pin_notes([ 1 ], true) }
    assert_equal({ "note_ids" => [ 1 ], "pinned" => true }, JSON.parse(pinned[:request].body))

    favorited = capture_request(NotesApiClient) { @client.bulk_favorite_notes([ 1 ], false) }
    assert_equal({ "note_ids" => [ 1 ], "favorited" => false }, JSON.parse(favorited[:request].body))

    deleted = capture_request(NotesApiClient) { @client.bulk_delete_notes([ 1, 2, 3 ]) }
    assert_equal({ "note_ids" => [ 1, 2, 3 ] }, JSON.parse(deleted[:request].body))
  end

  test "shared notes are fetched without an authorization header" do
    captured = capture_request(NotesApiClient) { @client.shared_note("abc123") }

    assert_equal "/api/v1/shared/abc123", captured[:uri].path
    assert_nil request_headers(captured[:request])["authorization"]
  end

  test "exports return the raw response body" do
    http = ClientTestHelpers::FakeHttp.new(http_response(Net::HTTPOK, "200", "# Note\n"))
    Thread.current[:notes_api_http] = http

    assert_equal "# Note\n", @client.export_note_markdown(3)
    assert_equal "/api/v1/export/3/markdown", http.requests.first.path
  end

  test "parse_response handles no content, success and error bodies" do
    assert_equal({ "success" => true }, NotesApiClient.parse_response(http_response(Net::HTTPNoContent, "204")))
    assert_equal({ "notes" => [] }, NotesApiClient.parse_response(http_response(Net::HTTPOK, "200", '{"notes":[]}')))
    assert_equal({ "error" => "404", "message" => "Not Found" },
      NotesApiClient.parse_response(http_response(Net::HTTPNotFound, "404", "Not Found")))
    assert_equal({ "error" => "422", "message" => { "title" => [ "is required" ] } },
      NotesApiClient.parse_response(http_response(Net::HTTPUnprocessableEntity, "422", '{"title":["is required"]}')))
  end

  test "connection is memoized per thread and uses ssl for https urls" do
    http = ClientTestHelpers::FakeHttp.new

    Net::HTTP.stub(:new, http) do
      assert_same http, NotesApiClient.connection
      assert_same http, NotesApiClient.connection
    end

    assert http.started
    assert_equal NotesApiClient::BASE_URL.start_with?("https"), http.use_ssl
  end

  test "execute reports an unreachable api instead of raising" do
    NotesApiClient.stub(:connection, -> { raise Errno::ECONNREFUSED }) do
      Thread.current[:notes_api_http] = :stale
      result = NotesApiClient.execute(URI("http://example.test"), Net::HTTP::Get.new("/"))

      assert_equal({ "error" => "connection_failed", "message" => "Notes API is not reachable" }, result)
      assert_nil Thread.current[:notes_api_http]
    end
  end

  test "execute parses the response returned by the connection" do
    http = ClientTestHelpers::FakeHttp.new(http_response(Net::HTTPOK, "200", '{"notes":[]}'))
    Thread.current[:notes_api_http] = http

    assert_equal({ "notes" => [] }, NotesApiClient.execute(URI("http://example.test"), Net::HTTP::Get.new("/")))
  end

  test "requests retry once when the keep-alive connection is broken" do
    attempts = 0
    NotesApiClient.stub(:execute, ->(_uri, _request) {
      attempts += 1
      raise Errno::EPIPE if attempts == 1
      { "notes" => [] }
    }) do
      assert_equal({ "notes" => [] }, @client.notes)
    end

    assert_equal 2, attempts
  end

  test "execute re-raises io errors after clearing the cached connection" do
    NotesApiClient.stub(:connection, -> { raise IOError }) do
      Thread.current[:notes_api_http] = :stale

      assert_raises(IOError) { NotesApiClient.execute(URI("http://example.test"), Net::HTTP::Get.new("/")) }
      assert_nil Thread.current[:notes_api_http]
    end
  end
end
