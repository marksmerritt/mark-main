import CsvImportWizardController from "lib/csv_import_wizard_controller"

export default class extends CsvImportWizardController {
  get fields() {
    return [
      { key: "transaction_date", label: "Date", required: true },
      { key: "amount", label: "Amount", required: true },
      { key: "description", label: "Description", required: false },
      { key: "merchant", label: "Merchant", required: false },
      { key: "transaction_type", label: "Type (income/expense)", required: false },
      { key: "status", label: "Status", required: false },
      { key: "notes", label: "Notes", required: false }
    ]
  }

  get autoMapAliases() {
    return {
      transaction_date: ["date", "transaction date", "transaction_date", "trans date", "posting date", "posted", "posted date"],
      amount: ["amount", "total", "sum", "value", "debit", "credit", "price"],
      description: ["description", "desc", "memo", "details", "narrative", "transaction", "transaction description"],
      merchant: ["merchant", "payee", "vendor", "name", "store", "company", "merchant name"],
      transaction_type: ["type", "transaction type", "transaction_type", "category type", "kind"],
      status: ["status", "state", "cleared"],
      notes: ["notes", "note", "comment", "comments", "category"]
    }
  }

  get previewColumns() {
    return ["transaction_date", "amount", "description", "merchant", "transaction_type"]
  }

  validateRecord(txn) {
    const errors = []
    if (txn.amount && isNaN(parseFloat(txn.amount.replace(/[$,\s]/g, "")))) {
      errors.push("Invalid amount")
    }
    if (txn.transaction_date && isNaN(new Date(txn.transaction_date).getTime())) {
      errors.push("Invalid date")
    }
    return errors
  }

  recordLabel(txn) {
    return txn.description || txn.merchant || "?"
  }
}
