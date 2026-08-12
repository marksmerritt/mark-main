import PnlHeatmapController from "lib/pnl_heatmap_controller"

export default class extends PnlHeatmapController {
  static values = {
    trades: Array
  }

  tradesValueChanged() {
    this.render()
  }

  dailyPnl() {
    this.dailyCount = {}
    const dailyPnl = {}
    const trades = this.tradesValue || []

    trades.forEach(trade => {
      if (trade.status !== "closed" || trade.pnl === null || trade.pnl === undefined) return
      const date = (trade.entry_time || "").slice(0, 10)
      if (!date) return
      dailyPnl[date] = (dailyPnl[date] || 0) + parseFloat(trade.pnl || 0)
      this.dailyCount[date] = (this.dailyCount[date] || 0) + 1
    })

    return dailyPnl
  }

  cellData(dateStr) {
    return { count: this.dailyCount[dateStr] || 0 }
  }

  tooltipExtra(cell) {
    const count = parseInt(cell.getAttribute("data-count") || "0")
    if (count === 0) return ""
    return `<br><span style="opacity:0.7">${count} trade${count !== 1 ? "s" : ""}</span>`
  }
}
