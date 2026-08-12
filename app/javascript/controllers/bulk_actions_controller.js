import BulkActionsController from "lib/bulk_actions_controller"

export default class extends BulkActionsController {
  static targets = ["tagSelect"]
  static values = {
    compareUrl: String,
    bulkTagUrl: String,
    bulkDeleteUrl: String
  }

  compare() {
    const ids = this.selectedIds()
    if (ids.length < 2) {
      alert("Select at least 2 trades to compare.")
      return
    }
    if (ids.length > 10) {
      alert("Select at most 10 trades to compare.")
      return
    }
    const params = ids.map(id => `trade_ids[]=${id}`).join("&")
    window.location.href = `${this.compareUrlValue}?${params}`
  }

  bulkTag() {
    const ids = this.selectedIds()
    if (ids.length === 0 || !this.hasTagSelectTarget) return

    const tagIds = Array.from(this.tagSelectTarget.selectedOptions).map(o => o.value)
    if (tagIds.length === 0) {
      alert("Select at least one tag to apply.")
      return
    }

    this.bulkRequest(this.bulkTagUrlValue, { trade_ids: ids, tag_ids: tagIds }, {
      successKey: "updated",
      errorMessage: "Failed to update trades."
    })
  }

  bulkDelete() {
    const ids = this.selectedIds()
    if (ids.length === 0) return
    if (!confirm(`Delete ${ids.length} trade(s)? This cannot be undone.`)) return

    this.bulkRequest(this.bulkDeleteUrlValue, { trade_ids: ids }, {
      successKey: "deleted",
      errorMessage: "Failed to delete trades."
    })
  }
}
