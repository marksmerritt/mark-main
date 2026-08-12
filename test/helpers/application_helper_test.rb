require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "rich_text keeps formatting markup" do
    html = rich_text("<h2>Title</h2><p><strong>bold</strong></p><table><tr><td>cell</td></tr></table>")

    assert_includes html, "<h2>Title</h2>"
    assert_includes html, "<strong>bold</strong>"
    assert_includes html, "<td>cell</td>"
  end

  test "rich_text strips scripts and event handlers" do
    html = rich_text('<p onclick="steal()">hi</p><script>steal()</script><img src=x onerror="steal()">')

    assert_not_includes html, "<script"
    assert_not_includes html, "onclick"
    assert_not_includes html, "onerror"
  end

  test "rich_text strips javascript urls" do
    assert_not_includes rich_text('<a href="javascript:steal()">x</a>'), "javascript:"
  end
end
