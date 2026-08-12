import { Controller } from "@hotwired/stimulus"

// Three-step CSV import wizard: upload, map columns, preview & submit.
//
// Subclasses describe the target records by overriding `fields`,
// `autoMapAliases`, `previewColumns` and, optionally, `fieldOrder`,
// `validateRecord` and `recordLabel`.
export default class CsvImportWizardController extends Controller {
  static targets = ["dropZone", "fileInput", "step1", "step2", "step3",
                    "fileName", "rowCount", "headerCount",
                    "mappingBody", "previewBody", "previewCount",
                    "validCount", "errorCount", "errorList",
                    "submitBtn", "hiddenFile"]

  static values = { step: { type: Number, default: 1 } }

  // [{ key, label, required }] — the columns a record can be built from.
  get fields() {
    return []
  }

  // { fieldKey: [lowercased CSV header aliases] }
  get autoMapAliases() {
    return {}
  }

  // Field keys shown in the preview table, in order.
  get previewColumns() {
    return this.fields.map(f => f.key)
  }

  // Field order of the remapped CSV sent to the server.
  get fieldOrder() {
    return this.fields.map(f => f.key)
  }

  // Extra per-record validation; returns an array of error messages.
  validateRecord(_record) {
    return []
  }

  // Short description of a record, shown next to its errors.
  recordLabel(_record) {
    return ""
  }

  connect() {
    this.csvData = null
    this.headers = []
    this.rows = []
    this.mapping = {}
  }

  // Drag & drop handlers
  dragOver(e) {
    e.preventDefault()
    e.stopPropagation()
    this.dropZoneTarget.classList.add("drag-over")
  }

  dragLeave(e) {
    e.preventDefault()
    e.stopPropagation()
    this.dropZoneTarget.classList.remove("drag-over")
  }

  drop(e) {
    e.preventDefault()
    e.stopPropagation()
    this.dropZoneTarget.classList.remove("drag-over")
    const file = e.dataTransfer.files[0]
    if (file) this.processFile(file)
  }

  selectFile() {
    this.fileInputTarget.click()
  }

  fileSelected(e) {
    const file = e.target.files[0]
    if (file) this.processFile(file)
  }

  processFile(file) {
    if (!file.name.endsWith(".csv")) {
      alert("Please select a CSV file.")
      return
    }

    this.file = file
    const reader = new FileReader()
    reader.onload = (e) => {
      this.csvData = e.target.result
      this.parseCSV()
      this.showStep(2)
    }
    reader.readAsText(file)
  }

  parseCSV() {
    const lines = this.csvData.split(/\r?\n/).filter(l => l.trim())
    if (lines.length < 2) {
      alert("CSV file must have a header row and at least one data row.")
      return
    }

    this.headers = this.parseCSVLine(lines[0])
    this.rows = lines.slice(1).map(l => this.parseCSVLine(l)).filter(r => r.some(c => c.trim()))

    this.fileNameTarget.textContent = this.file.name
    this.rowCountTarget.textContent = this.rows.length
    this.headerCountTarget.textContent = this.headers.length

    this.autoMap()
    this.renderMapping()
  }

  parseCSVLine(line) {
    const result = []
    let current = ""
    let inQuotes = false

    for (let i = 0; i < line.length; i++) {
      const ch = line[i]
      if (inQuotes) {
        if (ch === '"') {
          if (i + 1 < line.length && line[i + 1] === '"') {
            current += '"'
            i++
          } else {
            inQuotes = false
          }
        } else {
          current += ch
        }
      } else {
        if (ch === '"') {
          inQuotes = true
        } else if (ch === ',') {
          result.push(current.trim())
          current = ""
        } else {
          current += ch
        }
      }
    }
    result.push(current.trim())
    return result
  }

  autoMap() {
    this.mapping = {}
    this.headers.forEach((header, idx) => {
      const normalized = header.toLowerCase().trim()
      for (const [field, aliases] of Object.entries(this.autoMapAliases)) {
        if (aliases.includes(normalized)) {
          this.mapping[field] = idx
          break
        }
      }
    })
  }

  renderMapping() {
    const tbody = this.mappingBodyTarget
    tbody.innerHTML = ""

    this.fields.forEach(field => {
      const tr = document.createElement("tr")

      const tdField = document.createElement("td")
      tdField.innerHTML = `<strong>${field.label}</strong>${field.required ? ' <span style="color: var(--negative);">*</span>' : ''}`
      tr.appendChild(tdField)

      const tdSelect = document.createElement("td")
      const select = document.createElement("select")
      select.className = "form-control"
      select.dataset.field = field.key
      select.addEventListener("change", () => this.mappingChanged())

      const skipOpt = document.createElement("option")
      skipOpt.value = ""
      skipOpt.textContent = "-- Skip --"
      select.appendChild(skipOpt)

      this.headers.forEach((h, i) => {
        const opt = document.createElement("option")
        opt.value = i
        opt.textContent = h
        if (this.mapping[field.key] === i) opt.selected = true
        select.appendChild(opt)
      })
      tdSelect.appendChild(select)
      tr.appendChild(tdSelect)

      const tdSample = document.createElement("td")
      tdSample.className = "text-muted"
      tdSample.style.fontSize = "0.8125rem"
      tdSample.textContent = this.sampleFor(field.key)
      tdSample.dataset.sampleFor = field.key
      tr.appendChild(tdSample)

      tbody.appendChild(tr)
    })
  }

  mappingChanged() {
    const selects = this.mappingBodyTarget.querySelectorAll("select")
    this.mapping = {}
    selects.forEach(sel => {
      if (sel.value !== "") {
        this.mapping[sel.dataset.field] = parseInt(sel.value)
      }
    })
    this.fields.forEach(field => {
      const td = this.mappingBodyTarget.querySelector(`[data-sample-for="${field.key}"]`)
      if (td) td.textContent = this.sampleFor(field.key)
    })
  }

  sampleFor(fieldKey) {
    const colIdx = this.mapping[fieldKey]
    if (colIdx === undefined) return "\u2014"
    return this.rows.slice(0, 3).map(r => r[colIdx] || "").filter(Boolean).join(", ")
  }

  goToPreview() {
    const missing = this.fields.filter(f => f.required && this.mapping[f.key] === undefined)
    if (missing.length > 0) {
      alert(`Please map required fields: ${missing.map(f => f.label).join(", ")}`)
      return
    }
    this.buildPreview()
    this.showStep(3)
  }

  buildPreview() {
    const preview = this.rows.map((row, idx) => {
      const record = {}
      const errors = []

      for (const field of this.fields) {
        const colIdx = this.mapping[field.key]
        if (colIdx === undefined) continue
        const val = (row[colIdx] || "").trim()
        if (field.required && !val) {
          errors.push(`Missing ${field.label}`)
        }
        record[field.key] = val
      }

      errors.push(...this.validateRecord(record))

      return { record, errors, rowNum: idx + 2 }
    })

    this.preview = preview
    const valid = preview.filter(p => p.errors.length === 0)
    const invalid = preview.filter(p => p.errors.length > 0)

    this.previewCountTarget.textContent = preview.length
    this.validCountTarget.textContent = valid.length
    this.errorCountTarget.textContent = invalid.length

    if (invalid.length > 0) {
      this.errorListTarget.classList.remove("hidden")
      this.errorListTarget.innerHTML = invalid.slice(0, 10).map(p =>
        `<div style="padding: 0.375rem 0.5rem; border-bottom: 1px solid var(--border); font-size: 0.8125rem;">
          <strong>Row ${p.rowNum}:</strong> ${p.errors.join(", ")}
          <span class="text-muted" style="margin-left: 0.5rem;">${this.recordLabel(p.record)}</span>
        </div>`
      ).join("") + (invalid.length > 10 ? `<div style="padding: 0.375rem 0.5rem; font-size: 0.8125rem; color: var(--text-secondary);">...and ${invalid.length - 10} more</div>` : "")
    } else {
      this.errorListTarget.classList.add("hidden")
    }

    const tbody = this.previewBodyTarget
    tbody.innerHTML = ""
    preview.slice(0, 20).forEach(p => {
      const tr = document.createElement("tr")
      if (p.errors.length > 0) tr.style.opacity = "0.5"
      this.previewColumns.forEach(f => {
        const td = document.createElement("td")
        td.textContent = p.record[f] || "\u2014"
        td.style.fontSize = "0.8125rem"
        tr.appendChild(td)
      })
      const tdStatus = document.createElement("td")
      if (p.errors.length === 0) {
        tdStatus.innerHTML = '<span style="color: var(--positive); font-size: 0.8125rem;">Ready</span>'
      } else {
        tdStatus.innerHTML = `<span style="color: var(--negative); font-size: 0.8125rem;" title="${p.errors.join(', ')}">${p.errors.length} error(s)</span>`
      }
      tr.appendChild(tdStatus)
      tbody.appendChild(tr)
    })

    if (preview.length > 20) {
      const tr = document.createElement("tr")
      const td = document.createElement("td")
      td.colSpan = this.previewColumns.length + 1
      td.style.textAlign = "center"
      td.style.color = "var(--text-secondary)"
      td.style.fontSize = "0.8125rem"
      td.textContent = `...and ${preview.length - 20} more rows`
      tr.appendChild(td)
      tbody.appendChild(tr)
    }

    this.submitBtnTarget.disabled = valid.length === 0
  }

  backToMapping() {
    this.showStep(2)
  }

  backToUpload() {
    this.showStep(1)
  }

  // Builds a remapped CSV with the standard headers the API expects and
  // submits it through the wizard's hidden file field.
  submitImport() {
    const fieldOrder = this.fieldOrder
    const headerRow = fieldOrder.map(f => {
      const field = this.fields.find(tf => tf.key === f)
      return field ? field.label : f
    })

    const dataRows = this.rows.map(row => {
      return fieldOrder.map(f => {
        const colIdx = this.mapping[f]
        if (colIdx === undefined) return ""
        const val = (row[colIdx] || "").trim()
        if (val.includes(",") || val.includes('"') || val.includes("\n")) {
          return `"${val.replace(/"/g, '""')}"`
        }
        return val
      })
    })

    const csvContent = [headerRow.join(","), ...dataRows.map(r => r.join(","))].join("\n")

    const blob = new Blob([csvContent], { type: "text/csv" })
    const file = new File([blob], this.file.name, { type: "text/csv" })

    const dt = new DataTransfer()
    dt.items.add(file)
    this.hiddenFileTarget.files = dt.files

    this.submitBtnTarget.disabled = true
    this.submitBtnTarget.textContent = "Importing..."

    this.element.querySelector("form").requestSubmit()
  }

  showStep(n) {
    this.stepValue = n
    this.step1Target.classList.toggle("hidden", n !== 1)
    this.step2Target.classList.toggle("hidden", n !== 2)
    this.step3Target.classList.toggle("hidden", n !== 3)

    this.element.querySelectorAll("[data-step-indicator]").forEach(el => {
      const step = parseInt(el.dataset.stepIndicator)
      el.classList.toggle("active", step === n)
      el.classList.toggle("completed", step < n)
    })
  }
}
