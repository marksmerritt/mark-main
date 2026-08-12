import PnlHeatmapController from "lib/pnl_heatmap_controller"

export default class extends PnlHeatmapController {
  static values = {
    data: Object
  }

  dataValueChanged() {
    this.render()
  }

  dailyPnl() {
    return this.dataValue || {}
  }
}
