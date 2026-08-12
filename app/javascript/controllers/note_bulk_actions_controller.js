import BulkActionsController from "lib/bulk_actions_controller"

export default class extends BulkActionsController {
  static targets = ["tagSelect", "notebookSelect"]
  static values = {
    bulkTagUrl: String,
    bulkMoveUrl: String,
    bulkDeleteUrl: String,
    bulkFavoriteUrl: String,
    bulkPinUrl: String
  }

  bulkTag() {
    const ids = this.selectedIds()
    if (ids.length === 0 || !this.hasTagSelectTarget) return

    const tagIds = Array.from(this.tagSelectTarget.selectedOptions).map(o => o.value)
    if (tagIds.length === 0) {
      alert("Select at least one tag to apply.")
      return
    }

    this.bulkRequest(this.bulkTagUrlValue, { note_ids: ids, tag_ids: tagIds }, {
      successKey: "updated",
      errorMessage: "Failed to tag notes."
    })
  }

  bulkMove() {
    const ids = this.selectedIds()
    if (ids.length === 0 || !this.hasNotebookSelectTarget) return

    const notebookId = this.notebookSelectTarget.value
    if (!notebookId) {
      alert("Select a notebook to move notes to.")
      return
    }

    this.bulkRequest(this.bulkMoveUrlValue, { note_ids: ids, notebook_id: notebookId }, {
      successKey: "updated",
      errorMessage: "Failed to move notes."
    })
  }

  bulkDelete() {
    const ids = this.selectedIds()
    if (ids.length === 0) return
    if (!confirm(`Move ${ids.length} note(s) to trash?`)) return

    this.bulkRequest(this.bulkDeleteUrlValue, { note_ids: ids }, {
      successKey: "deleted",
      errorMessage: "Failed to delete notes."
    })
  }

  bulkFavorite() {
    const ids = this.selectedIds()
    if (ids.length === 0) return

    this.bulkRequest(this.bulkFavoriteUrlValue, { note_ids: ids, favorited: true }, {
      successKey: "updated",
      errorMessage: "Failed to favorite notes."
    })
  }

  bulkPin() {
    const ids = this.selectedIds()
    if (ids.length === 0) return

    this.bulkRequest(this.bulkPinUrlValue, { note_ids: ids, pinned: true }, {
      successKey: "updated",
      errorMessage: "Failed to pin notes."
    })
  }
}
