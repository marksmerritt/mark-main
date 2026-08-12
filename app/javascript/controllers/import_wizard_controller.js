import CsvImportWizardController from "lib/csv_import_wizard_controller"

export default class extends CsvImportWizardController {
  get fields() {
    return [
      { key: "symbol", label: "Symbol", required: true },
      { key: "side", label: "Side", required: true },
      { key: "quantity", label: "Quantity", required: true },
      { key: "entry_price", label: "Entry Price", required: true },
      { key: "exit_price", label: "Exit Price", required: false },
      { key: "entry_time", label: "Entry Time", required: false },
      { key: "exit_time", label: "Exit Time", required: false },
      { key: "commissions", label: "Commissions", required: false },
      { key: "fees", label: "Fees", required: false },
      { key: "notes", label: "Notes", required: false },
      { key: "asset_class", label: "Asset Class", required: false },
      { key: "setup", label: "Setup", required: false },
      { key: "stop_loss", label: "Stop Loss", required: false },
      { key: "take_profit", label: "Take Profit", required: false }
    ]
  }

  get autoMapAliases() {
    return {
      symbol: ["symbol", "ticker", "sym", "instrument", "stock"],
      side: ["side", "direction", "type", "action", "buy/sell", "b/s"],
      quantity: ["quantity", "qty", "shares", "contracts", "size", "volume", "lots"],
      entry_price: ["entry price", "entry", "open price", "open", "buy price", "entry_price", "entryprice"],
      exit_price: ["exit price", "exit", "close price", "close", "sell price", "exit_price", "exitprice"],
      entry_time: ["entry time", "entry date", "open time", "open date", "date", "entry_time", "entrytime", "trade date"],
      exit_time: ["exit time", "exit date", "close time", "close date", "exit_time", "exittime"],
      commissions: ["commissions", "commission", "comm"],
      fees: ["fees", "fee", "charges"],
      notes: ["notes", "note", "comment", "comments", "description"],
      asset_class: ["asset class", "asset_class", "assetclass", "class", "market"],
      setup: ["setup", "strategy", "pattern"],
      stop_loss: ["stop loss", "stop", "sl", "stop_loss", "stoploss"],
      take_profit: ["take profit", "target", "tp", "take_profit", "takeprofit"]
    }
  }

  get previewColumns() {
    return ["symbol", "side", "quantity", "entry_price", "exit_price", "entry_time", "commissions"]
  }

  validateRecord(trade) {
    const errors = []
    if (trade.quantity && isNaN(parseFloat(trade.quantity))) {
      errors.push("Invalid quantity")
    }
    if (trade.entry_price && isNaN(parseFloat(trade.entry_price))) {
      errors.push("Invalid entry price")
    }
    if (trade.side && !["long", "short", "buy", "sell"].includes(trade.side.toLowerCase())) {
      errors.push(`Unknown side: ${trade.side}`)
    }
    return errors
  }

  recordLabel(trade) {
    return `${trade.symbol || "?"} ${trade.side || ""}`
  }
}
