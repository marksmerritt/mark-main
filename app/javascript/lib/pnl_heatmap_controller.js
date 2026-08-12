import { Controller } from "@hotwired/stimulus"

// GitHub-style calendar heatmap of daily P&L over the last 52 weeks.
//
// Subclasses provide the data via `dailyPnl()` and may add extra cell
// attributes with `cellData()` / extra tooltip markup with `tooltipExtra()`.
export default class PnlHeatmapController extends Controller {
  static targets = ["grid", "tooltip"]

  // { "YYYY-MM-DD": pnl }
  dailyPnl() {
    return {}
  }

  // Extra data-* attributes to set on a day cell.
  cellData(_dateStr) {
    return {}
  }

  // Extra tooltip markup for a day cell.
  tooltipExtra(_cell) {
    return ""
  }

  connect() {
    this.render()
  }

  render() {
    const dailyPnl = this.dailyPnl()
    const grid = this.gridTarget
    grid.innerHTML = ""

    // Determine the date range: last 52 weeks
    const today = new Date()
    const endDate = new Date(today.getFullYear(), today.getMonth(), today.getDate())

    const startDate = new Date(endDate)
    startDate.setDate(startDate.getDate() - 363)
    // Align to the previous Sunday
    startDate.setDate(startDate.getDate() - startDate.getDay())

    // Compute absolute max PnL for color scaling
    const pnlValues = Object.values(dailyPnl).map(v => parseFloat(v)).filter(v => !isNaN(v))
    const maxAbsPnl = pnlValues.length > 0 ? Math.max(...pnlValues.map(v => Math.abs(v))) : 1

    // Build cells
    const cells = []
    const current = new Date(startDate)
    let weekIndex = 0
    let lastMonth = -1

    while (current <= endDate) {
      const dow = current.getDay()
      const dateStr = this.formatDate(current)
      const pnl = dailyPnl[dateStr]
      const pnlVal = pnl !== undefined ? parseFloat(pnl) : null

      // Track month labels
      const month = current.getMonth()
      if (month !== lastMonth && dow === 0) {
        cells.push({
          type: "month-label",
          month: current.toLocaleString("default", { month: "short" }),
          weekIndex: weekIndex
        })
        lastMonth = month
      }

      cells.push({
        type: "cell",
        date: dateStr,
        pnl: pnlVal,
        pnlFormatted: pnlVal !== null ? this.formatCurrency(pnlVal) : "No trades",
        dow: dow,
        weekIndex: weekIndex,
        colorClass: this.colorClass(pnlVal, maxAbsPnl),
        data: this.cellData(dateStr)
      })

      current.setDate(current.getDate() + 1)
      if (current.getDay() === 0) weekIndex++
    }

    const totalWeeks = weekIndex + 1

    // Render month labels row
    const monthRow = document.createElement("div")
    monthRow.className = "heatmap-months"
    monthRow.style.gridTemplateColumns = `2rem repeat(${totalWeeks}, 1fr)`

    const monthPositions = new Map()
    cells.filter(c => c.type === "month-label").forEach(ml => {
      monthPositions.set(ml.weekIndex, ml.month)
    })

    let monthHtml = `<div></div>` // spacer for day labels column
    for (let w = 0; w < totalWeeks; w++) {
      monthHtml += `<div class="heatmap-month-label">${monthPositions.get(w) || ""}</div>`
    }
    monthRow.innerHTML = monthHtml
    grid.appendChild(monthRow)

    // Render the heatmap grid with day labels
    const heatmapGrid = document.createElement("div")
    heatmapGrid.className = "heatmap-grid"
    heatmapGrid.style.gridTemplateColumns = `2rem repeat(${totalWeeks}, 1fr)`

    const dayLabels = ["", "Mon", "", "Wed", "", "Fri", ""]
    for (let dow = 0; dow < 7; dow++) {
      const label = document.createElement("div")
      label.className = "heatmap-day-label"
      label.textContent = dayLabels[dow]
      heatmapGrid.appendChild(label)

      for (let w = 0; w < totalWeeks; w++) {
        const cell = cells.find(c => c.type === "cell" && c.dow === dow && c.weekIndex === w)
        const el = document.createElement("div")
        if (cell) {
          el.className = `heatmap-cell ${cell.colorClass}`
          el.setAttribute("data-action", `mouseenter->${this.identifier}#showTooltip mouseleave->${this.identifier}#hideTooltip`)
          el.setAttribute("data-date", cell.date)
          el.setAttribute("data-pnl", cell.pnlFormatted)
          for (const [key, value] of Object.entries(cell.data)) {
            el.setAttribute(`data-${key}`, value)
          }
        } else {
          el.className = "heatmap-cell heatmap-empty"
        }
        heatmapGrid.appendChild(el)
      }
    }

    grid.appendChild(heatmapGrid)
  }

  showTooltip(event) {
    const cell = event.currentTarget
    const tooltip = this.tooltipTarget

    tooltip.innerHTML = `<strong>${cell.getAttribute("data-date")}</strong><br>${cell.getAttribute("data-pnl")}${this.tooltipExtra(cell)}`
    tooltip.classList.add("heatmap-tooltip-visible")

    const rect = cell.getBoundingClientRect()
    const containerRect = this.element.getBoundingClientRect()
    const tooltipRect = tooltip.getBoundingClientRect()

    let left = rect.left - containerRect.left + rect.width / 2 - tooltipRect.width / 2
    let top = rect.top - containerRect.top - tooltipRect.height - 8

    // Keep tooltip within container bounds
    if (left < 0) left = 0
    if (left + tooltipRect.width > containerRect.width) {
      left = containerRect.width - tooltipRect.width
    }
    if (top < 0) {
      top = rect.bottom - containerRect.top + 8
    }

    tooltip.style.left = `${left}px`
    tooltip.style.top = `${top}px`
  }

  hideTooltip() {
    this.tooltipTarget.classList.remove("heatmap-tooltip-visible")
  }

  colorClass(pnl, maxAbsPnl) {
    if (pnl === null || pnl === 0) return "heatmap-level-0"

    const ratio = Math.abs(pnl) / maxAbsPnl
    const direction = pnl > 0 ? "profit" : "loss"

    if (ratio > 0.75) return `heatmap-${direction}-4`
    if (ratio > 0.50) return `heatmap-${direction}-3`
    if (ratio > 0.25) return `heatmap-${direction}-2`
    return `heatmap-${direction}-1`
  }

  formatDate(date) {
    const y = date.getFullYear()
    const m = String(date.getMonth() + 1).padStart(2, "0")
    const d = String(date.getDate()).padStart(2, "0")
    return `${y}-${m}-${d}`
  }

  formatCurrency(val) {
    const sign = val >= 0 ? "+" : ""
    return `${sign}$${Math.abs(val).toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`
  }
}
