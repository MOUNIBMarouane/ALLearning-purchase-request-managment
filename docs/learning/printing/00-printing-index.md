# AL Printing & Reports — Complete Index
> **Platform:** Both | **Version:** All BC Versions

---

## What Is This Section?

This section is a complete, production-grade guide to **everything related to printing and reporting** in AL / Business Central. It is the deepest part of this workspace and covers every aspect of the reporting pipeline.

---

## Document Map

| # | Document | Covers | Level |
|---|---|---|---|
| 01 | [Report Object Anatomy](01-report-object-anatomy.md) | Full report structure, all properties, triggers, column types | Beginner → Advanced |
| 02 | [RDLC Layout Deep Dive](02-rdlc-layout-deep-dive.md) | RDLC XML, controls, expressions, grouping, formatting, workflow | Intermediate → Advanced |
| 03 | [Word Layout Deep Dive](03-word-layout-deep-dive.md) | Word content controls, repeating sections, BC add-in, limits | Intermediate → Advanced |
| 04 | [Printing From Code](04-printing-from-code.md) | All Report methods, PDF email, download, job queue, report selection | Intermediate → Advanced |
| 05 | [Advanced Report Patterns](05-advanced-report-patterns.md) | VAT grouping, report extensions, Excel layout, processing-only, multilingual | Advanced |
| 06 | [Dataset Design Guide](06-dataset-design-guide.md) | DataItem patterns, column types, trigger order, performance | Intermediate → Advanced |

---

## The Printing Pipeline

```
                    ┌─────────────────────────────────┐
                    │     AL Report Object (.al)       │
                    │                                  │
                    │  dataset                         │
                    │    dataitem(Table1)              │
                    │      column(field1; Field1)      │
                    │      dataitem(Table2)  [nested]  │
                    │        column(...)               │
                    │                                  │
                    │  requestpage  [optional UI]      │
                    │  rendering    [layout links]     │
                    │  labels       [translated text]  │
                    └──────────────┬──────────────────┘
                                   │
               ┌───────────────────┼───────────────────┐
               ▼                   ▼                   ▼
        ┌──────────┐        ┌──────────┐        ┌──────────┐
        │   RDLC   │        │   Word   │        │  Excel   │
        │ (.rdlc)  │        │ (.docx)  │        │ (.xlsx)  │
        └──────────┘        └──────────┘        └──────────┘
               │                   │                   │
               └───────────────────┼───────────────────┘
                                   │
                        ┌──────────▼──────────┐
                        │   Output / Delivery  │
                        │                      │
                        │  • Preview           │
                        │  • PDF download      │
                        │  • Send to printer   │
                        │  • Email attachment  │
                        │  • Save to disk      │
                        │  • Job queue batch   │
                        └──────────────────────┘
```

---

## Quick Reference — Most Common Tasks

### Print a report interactively
```al
SalesInvHeader.SetRange("No.", InvoiceNo);
Report.Run(Report::"Sales - Invoice", true, false, SalesInvHeader);
```

### Generate PDF into TempBlob
```al
TempBlob.CreateOutStream(OutStream);
Report.SaveAs(Report::"Sales - Invoice", '', ReportFormat::Pdf, OutStream, SalesInvHeader);
```

### Email a report as PDF
```al
// See docs/learning/printing/04-printing-from-code.md — "Emailing a Report as PDF"
```

### Download PDF in browser
```al
TempBlob.CreateInStream(InStream);
File.DownloadFromStream(InStream, 'Download', '', 'PDF Files|*.pdf', 'Invoice.pdf');
```

### Run a processing-only report (batch)
```al
Report.Execute(Report::"Recalculate Customer Tiers");
```

### Extend a standard BC report
```al
reportextension 50100 "My Invoice Ext" extends "Standard Sales - Invoice"
{
    dataset { add(Header) { column(myField; MyField) { } } }
}
```

---

## Printing Decision Tree

```
Do you need PRINTED OUTPUT?
├── Yes
│   ├── Complex layout (running totals, charts, barcodes)?
│   │   └── → RDLC Layout
│   │
│   ├── Simple document (letter, quote, confirmation)?
│   │   └── → Word Layout
│   │
│   └── Data for Excel analysis?
│       └── → Excel Layout
│
└── No — just run code against filtered data?
    └── → ProcessingOnly = true Report
```

```
How to DELIVER the output?
├── User clicks a button → Report.Run() or Report.RunModal()
├── No dialog, directly to printer → Report.Print()
├── Save as PDF → Report.SaveAs(ReportFormat::Pdf) → TempBlob
├── Email to customer → Report.SaveAs → TempBlob → Email.Send
├── Download in browser → DownloadFromStream
└── Scheduled background → Job Queue → Report.SaveAs
```

---

## Key Objects and Tables for Printing

| Object | Purpose |
|---|---|
| `Report` (built-in type) | Static methods: `Run`, `SaveAs`, `Print`, `Execute` |
| `"Report Selections"` table | Maps report IDs to document types (invoice, order, etc.) |
| `"Document Sending Profile"` | Controls how documents are delivered per customer |
| `"Report Layout Selection"` page | UI for managing layouts per report |
| `"Custom Report Layout"` table | Stores custom layouts (RDLC/Word) uploaded via UI |
| `"VAT Amount Line"` temp table | Standard BC temp table for VAT grouping in reports |
| `Temp Blob` codeunit | In-memory binary storage (PDF content, images) |
| `Email Message` codeunit | Build email messages with attachments |
| `Email` codeunit | Send emails |
| `File` built-in | `DownloadFromStream` — browser download |
| `Base64 Convert` codeunit | Convert BLOB images to base64 for RDLC |

---

## Exercises — Complete the Full Printing Suite

### Exercise 1 — Basic Invoice [Beginner]
Build a custom sales invoice report with:
- RDLC layout with company logo, customer address, line items table, totals
- Request page: date filter + "Show internal notes" checkbox
- Run it from the Posted Sales Invoice list page

### Exercise 2 — Word Quote Template [Intermediate]
Build a sales quote report with:
- Word layout (editable by marketing team)
- Header: company details, customer address, quote number, valid until date
- Repeating table: item, description, qty, price, total
- Footer: grand total, payment terms, signature line

### Exercise 3 — Invoice Email Action [Intermediate]
Add an **Email Invoice** action to the Posted Sales Invoice Card that:
- Generates the invoice as PDF
- Emails it to the customer's email address
- Shows a confirmation message with the recipient

### Exercise 4 — VAT Breakdown Invoice [Advanced]
Extend your invoice report (or use a report extension) to add:
- A VAT summary section grouped by VAT rate
- Show: VAT Rate, Base Amount, VAT Amount, Total Incl. VAT per rate
- Grand totals: Subtotal excl. VAT, Total VAT, Grand Total incl. VAT

### Exercise 5 — Scheduled Invoice Mailer [Advanced]
Build a system that:
- Uses a Job Queue entry triggered at 6 AM daily
- Finds all posted invoices from the previous day without "Email Sent" flag
- Emails each one to the customer as PDF
- Sets "Email Sent" to true after successful send
- Logs errors to a custom log table
