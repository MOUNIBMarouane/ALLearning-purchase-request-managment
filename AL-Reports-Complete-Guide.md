# AL Business Central — Complete Report Guide (Deep Dive)

> **Line-by-line annotated reference** for building reports in Microsoft Dynamics 365 Business Central using AL.
> Every concept is explained from first principles — not just *what* to write, but *why* it works.

---

## Table of Contents

1. [How the BC Report Engine Works (Architecture)](#1-how-the-bc-report-engine-works-architecture)
2. [Report Object Structure — Line by Line](#2-report-object-structure--line-by-line)
3. [Dataset — DataItems and Columns (Deep Dive)](#3-dataset--dataitems-and-columns-deep-dive)
4. [Nested DataItems — Master-Detail Explained](#4-nested-dataitems--master-detail-explained)
5. [Report Trigger Lifecycle (Complete)](#5-report-trigger-lifecycle-complete)
6. [Request Page — Deep Dive](#6-request-page--deep-dive)
7. [Labels — Translation System](#7-labels--translation-system)
8. [Report Layouts — RDLC, Word, Excel](#8-report-layouts--rdlc-word-excel)
9. [Report Properties — Every Property Explained](#9-report-properties--every-property-explained)
10. [Running Reports — All Methods](#10-running-reports--all-methods)
11. [Processing-Only Reports](#11-processing-only-reports)
12. [Report Extensions — Deep Dive](#12-report-extensions--deep-dive)
13. [Filtering and Sorting — Complete Mechanism](#13-filtering-and-sorting--complete-mechanism)
14. [CurrReport Functions — Full Reference](#14-currreport-functions--full-reference)
15. [Advanced Patterns — Totals, Grouping, Counters](#15-advanced-patterns--totals-grouping-counters)
16. [Scheduling Reports via Job Queue](#16-scheduling-reports-via-job-queue)
17. [Using a Query as DataItem Source](#17-using-a-query-as-dataitem-source)
18. [Report Limits Reference](#18-report-limits-reference)
19. [Full Real-World Examples (Annotated)](#19-full-real-world-examples-annotated)

---

## 1. How the BC Report Engine Works (Architecture)

Before writing a single line of AL, understanding the engine prevents 80% of common mistakes.

### 1.1 The Two Phases

Every report runs in exactly two phases:

```
Phase 1 — DATA COLLECTION
┌─────────────────────────────────────────────────────────┐
│  Request Page shown (user sets filters/options)         │
│  OnPreReport fires                                      │
│  For each DataItem:                                     │
│    OnPreDataItem fires                                  │
│    Loop rows:                                           │
│      Fetch record from DB                               │
│      OnAfterGetRecord fires                             │
│      → columns are evaluated and written to XML buffer  │
│    OnPostDataItem fires                                 │
│  OnPostReport fires                                     │
└─────────────────────────────────────────────────────────┘

Phase 2 — RENDERING
┌─────────────────────────────────────────────────────────┐
│  AL passes the XML dataset to the layout engine         │
│  Layout engine (RDLC/Word/Excel) reads the XML          │
│  Produces the final document (PDF, DOCX, XLSX, etc.)   │
└─────────────────────────────────────────────────────────┘
```

**Why this matters:**
- AL code runs in Phase 1 only. You cannot run AL code during rendering.
- The layout reads a static XML snapshot — it cannot query the database.
- All computed values must be put into `column()` definitions before rendering starts.
- `ProcessingOnly = true` skips Phase 2 entirely.

### 1.2 The XML Dataset

Between Phase 1 and Phase 2, BC builds an in-memory XML document. Each `dataitem` becomes an XML element, each `column` becomes an XML attribute. The layout engine then reads this XML.

```xml
<!-- Example of what BC generates internally -->
<ReportDataSet>
  <DataItem name="SalesHeader">
    <Row>
      <Column name="No_">INV-001</Column>
      <Column name="PostingDate">2024-01-15</Column>
      <Column name="SellToCustomerName">Contoso Ltd.</Column>
      <DataItem name="SalesLine">
        <Row>
          <Column name="ItemNo">ITEM-100</Column>
          <Column name="Quantity">5</Column>
        </Row>
      </DataItem>
    </Row>
  </DataItem>
</ReportDataSet>
```

This is why RDLC uses `=Fields!ColumnName.Value` — it's reading XML field values.

### 1.3 Column Naming Convention

The column identifier in AL becomes the XML field name. BC applies a **sanitization rule**: it replaces spaces and special characters with underscores. But the safest practice is to always use explicit identifier names:

```al
column(No_Customer; "No.")  // identifier = No_Customer → XML field = No_Customer
```

If you write `column(No_; "No.")`, the RDLC references it as `No_`. Keep identifiers simple and consistent.

---

## 2. Report Object Structure — Line by Line

```al
report 50100 "My Sales Report"
// ──────────────────────────────────────────────────────
// 'report'     → AL keyword declaring a report object
// 50100        → Unique object ID (must be in your app's idRanges from app.json)
// "My Sales Report" → The object name used in AL code: Report::"My Sales Report"
//               Also shown as default caption if Caption property is not set
{
    Caption = 'My Sales Report';
    // Caption: The text shown in the UI (Tell Me, report title bar).
    // Supports translations via .xlf files. Always set this explicitly.

    UsageCategory = ReportsAndAnalysis;
    // UsageCategory: Controls where this report appears in the Tell Me (search).
    // Values:
    //   ReportsAndAnalysis → appears under Reports & Analysis section
    //   Administration     → appears under Administration
    //   Documents          → appears under Documents (e.g. invoices)
    //   Lists              → appears under Lists
    //   Tasks              → appears under Tasks
    //   None               → hidden from Tell Me (only callable from code/pages)
    // IMPORTANT: Without UsageCategory, the report won't appear in Tell Me search.

    ApplicationArea = All;
    // ApplicationArea: Controls visibility based on the BC license/configuration.
    // 'All' = visible to everyone. 'Basic', 'Suite' etc. = license-gated.
    // Must match the ApplicationArea of pages that call this report.

    dataset
    {
        // The dataset section defines ALL data the report will process.
        // Think of it as a SQL SELECT with nested JOINs, written in AL.
        // BC executes each dataitem as a loop over table records.

        dataitem(Customer; Customer)
        // dataitem(VariableName; TableName)
        // VariableName: How you refer to this record in triggers (e.g., Customer."No.")
        // TableName:    The BC table being iterated (must be an exact table name)
        // BC automatically creates a Record variable of this type.
        {
            column(No_Customer; "No.")
            // column(ColumnIdentifier; FieldOrExpression)
            // ColumnIdentifier: The XML field name in the dataset.
            //                   Referenced in RDLC as Fields!No_Customer.Value
            // "No.":            The source field from the Customer table.
            //                   Must be a valid field in the dataitem's table.
            { }

            column(Name_Customer; Name)
            // Same pattern — 'Name' is a field in the Customer table.
            // Note: no quotes needed for simple field names without special chars.
            { }

            column(FormattedCreditLimit; Format("Credit Limit (LCY)", 0, '<Precision,2:2><Standard Format,0>'))
            // Calculated column: the source is an AL expression, not a direct field.
            // 'Format()' converts a Decimal to a formatted Text string.
            // This is the ONLY way to pre-format values for the layout.
            // The column type becomes Text (determined by the expression's return type).
            { }
        }
    }

    requestpage
    {
        // The request page is a special page shown BEFORE data collection.
        // It lets users set filters, options, and parameters.
        // The request page structure follows the same rules as a normal Page object.

        layout
        {
            area(content)
            {
                group(Options)
                {
                    // Add option fields here (see Section 6)
                }
            }
        }

        actions { }
        // The actions section is required even if empty.
        // You can add custom buttons here that run AL code.
    }

    labels
    {
        // Labels are translatable text constants.
        // They appear in the RDLC/Word layout as companion dataset fields.
        // See Section 7 for full explanation.
        CustomerNoLbl = 'Customer No.';
        CustomerNameLbl = 'Customer Name';
    }

    rendering
    {
        // The rendering section defines which layout files are attached.
        // You can have multiple layouts — users pick at runtime.
        layout("MyRDLC")
        {
            Type = RDLC;
            LayoutFile = 'src/Reports/Layouts/MyReport.rdlc';
            // Path is relative to the AL project root.
        }
    }

    trigger OnInitReport()
    // Report-level trigger. Fires ONCE before the request page is shown.
    // Use it to set default values for request page fields.
    begin
    end;

    var
    // Report-level variables are shared across ALL triggers and the request page.
    // Declare variables used in multiple triggers here.
        TotalAmount: Decimal;
        RecordCount: Integer;
}
```

---

## 3. Dataset — DataItems and Columns (Deep Dive)

### 3.1 How DataItem Execution Works

When the report runs, BC processes the dataset **top to bottom, depth first**:

```
1. Enter SalesHeader dataitem
2. Call OnPreDataItem (apply filters, set sort)
3. Fetch first SalesHeader record from DB
4. Call OnAfterGetRecord
5. Evaluate all columns → write row to XML
6.   Enter SalesLine dataitem (child)
7.   Call OnPreDataItem for SalesLine
8.   Fetch first SalesLine for this header
9.   Call OnAfterGetRecord for SalesLine
10.  Evaluate SalesLine columns → write child row to XML
11.  Fetch next SalesLine → repeat from step 9
12.  Call OnPostDataItem for SalesLine
13. Fetch next SalesHeader record → repeat from step 4
14. Call OnPostDataItem for SalesHeader
```

This is **not** a SQL JOIN — it is a **nested loop**. Each parent record causes a full re-scan of the child table filtered by the link fields. This means N parent records → N child queries to the DB.

### 3.2 Full DataItem Syntax with Every Property

```al
dataset
{
    dataitem(SalesHeader; "Sales Header")
    {
        // ── PROPERTY: DataItemTableView ─────────────────────────────────────
        DataItemTableView = sorting("Posting Date") where("Document Type" = const(Invoice));
        // This is a DESIGN-TIME, FIXED filter and sort order.
        // Users CANNOT override this from the request page.
        // Think of it as: WHERE "Document Type" = 'Invoice' ORDER BY "Posting Date"
        // 'sorting(...)' sets the key used to read the table — must be an existing key.
        // 'where(...)' applies a constant filter that never changes.
        // Use this when the report is always for a specific document type.

        // ── PROPERTY: RequestFilterFields ───────────────────────────────────
        RequestFilterFields = "No.", "Sell-to Customer No.", "Posting Date";
        // These fields appear as filter rows on the request page for this dataitem.
        // Users can type filter values (e.g., Posting Date = '01/01/2024..31/01/2024')
        // BC automatically merges these user filters with DataItemTableView filters.
        // The user CANNOT filter on fields NOT listed here (without custom code).
        // Best practice: expose only the fields users actually need to filter on.

        // ── PROPERTY: RequestFilterHeading ──────────────────────────────────
        RequestFilterHeading = 'Sales Invoices';
        // The tab/group label for this dataitem's filter section on the request page.
        // Defaults to the table caption if not set.

        // ── PROPERTY: PrintOnlyIfDetail ─────────────────────────────────────
        PrintOnlyIfDetail = true;
        // When true: if the child dataitem returns ZERO rows for a parent record,
        // the parent record is SKIPPED (not written to XML at all).
        // Example: Skip invoice headers that have no lines.
        // Very useful for document reports — prevents empty header rows.

        // ── PROPERTY: MaxIteration ──────────────────────────────────────────
        // MaxIteration = 100;
        // Limits how many rows this dataitem processes. After N rows, it stops
        // as if there are no more records. Useful for testing or limiting output.

        // ── PROPERTY: Temporary ─────────────────────────────────────────────
        // Temporary = true;
        // The dataitem reads from a TEMPORARY table (in-memory, not DB).
        // You must populate the temporary table in OnPreDataItem or OnInitReport.
        // Used for complex computed datasets that don't come directly from one table.

        column(DocumentNo; "No.")
        {
            // IncludeCaption: Automatically generates a companion column named
            // DocumentNo_Caption that contains the field's caption text.
            // In the RDLC you reference it as Fields!DocumentNo_Caption.Value
            // This gives you the translated column header automatically.
            IncludeCaption = true;
        }

        column(PostingDate; "Posting Date")
        {
            // No properties needed for a simple date column.
        }

        column(Amount; Amount)
        {
            // DecimalPlaces: Overrides how many decimal places are shown.
            // This affects the XML dataset value (not just display).
            DecimalPlaces = 2 : 2;

            // AutoCalcField: For FlowField fields (computed sum/count fields),
            // this auto-calls CalcFields() before the value is written to XML.
            // Default is true. Set to false if you manually call CalcFields()
            // in OnAfterGetRecord for performance reasons.
            AutoCalcField = false;
        }

        // ── CALCULATED COLUMN ────────────────────────────────────────────────
        // A column whose source is an AL expression or a report-level variable.
        // The variable must be declared in the 'var' section.
        // The value is SET in OnAfterGetRecord before BC reads the column.
        column(FormattedPostingDate; FormattedPostingDate) { }
        // FormattedPostingDate is a Text variable set in OnAfterGetRecord.

        // ── TRIGGER: OnPreDataItem ───────────────────────────────────────────
        trigger OnPreDataItem()
        begin
            // Fires ONCE before the first record is fetched for this dataitem.
            // This is the right place to:
            //   1. Add programmatic filters (in addition to user request page filters)
            //   2. Set the sort order
            //   3. Initialize counters/accumulators for this dataitem
            //   4. Call CurrReport.Break() to skip this dataitem entirely

            // CRITICAL: Filters set here are MERGED with request page filters.
            // They do NOT override the user's filters.
            SetRange("Posting Date", WorkDate() - 30, WorkDate());
            // SetRange adds a filter: Posting Date must be in last 30 days.
            // This is merged with whatever the user typed in the request page.

            SetCurrentKey("Sell-to Customer No.", "Posting Date");
            // Changes the sort order. Must be an existing key in the table.
        end;

        // ── TRIGGER: OnAfterGetRecord ────────────────────────────────────────
        trigger OnAfterGetRecord()
        begin
            // Fires ONCE for EVERY record fetched from the database.
            // This is the most-used trigger. Use it to:
            //   1. Compute derived/formatted values for calculated columns
            //   2. Call CurrReport.Skip() to exclude specific records
            //   3. Accumulate totals/counters
            //   4. Look up related records
            //   5. Fetch FlowFields manually (when AutoCalcField = false)

            // Set the calculated column value
            FormattedPostingDate := Format("Posting Date", 0, '<Day,2>/<Month,2>/<Year4>');

            // Skip zero-amount records
            if Amount = 0 then
                CurrReport.Skip();
            // CurrReport.Skip() immediately stops processing this record.
            // The record is NOT written to the XML dataset.
            // Execution jumps to the next record fetch.

            // Accumulate a running total
            TotalAmount += Amount;
            TotalCount += 1;
        end;

        // ── TRIGGER: OnPostDataItem ──────────────────────────────────────────
        trigger OnPostDataItem()
        begin
            // Fires ONCE after the last record of this dataitem.
            // Use it to:
            //   1. Log a summary (e.g., total records processed)
            //   2. Set grand-total variables that appear in the layout footer
            //   3. Send notifications based on results
        end;
    }
}

var
    FormattedPostingDate: Text;
    TotalAmount: Decimal;
    TotalCount: Integer;
```

### 3.3 DataItem Properties Quick Reference

| Property | Type | Description |
|---|---|---|
| `DataItemTableView` | Filter expression | Fixed design-time filter + sort. Not overridable by user. |
| `RequestFilterFields` | Field list | Fields shown as user filters on request page. |
| `RequestFilterHeading` | Text | Tab label on request page for this dataitem. |
| `PrintOnlyIfDetail` | Boolean | Skip parent if child dataitem has no rows. |
| `DataItemLink` | Field link | Maps child fields to parent fields (for nested dataitems). |
| `DataItemLinkReference` | DataItem name | Parent dataitem reference (set on child). |
| `Temporary` | Boolean | Read from in-memory temporary table instead of DB. |
| `MaxIteration` | Integer | Maximum rows to process. |

### 3.4 Column Properties Quick Reference

| Property | Type | Description |
|---|---|---|
| `IncludeCaption` | Boolean | Auto-generates a `_Caption` companion column with the field's label text. |
| `AutoCalcField` | Boolean | Auto-calls `CalcFields()` for FlowFields before writing value. Default: `true`. |
| `DecimalPlaces` | `min:max` | Override decimal precision for Decimal fields. |

---

## 4. Nested DataItems — Master-Detail Explained

### 4.1 The Linking Mechanism

When you nest a `dataitem` inside another, you must tell BC how to JOIN them. This is done with two properties:

```al
dataset
{
    dataitem(SalesHeader; "Sales Header")
    {
        DataItemTableView = where("Document Type" = const(Invoice));
        RequestFilterFields = "No.", "Posting Date";

        column(HeaderNo; "No.") { }
        column(CustomerName; "Sell-to Customer Name") { }
        column(HeaderAmount; Amount) { }

        // ── CHILD DATAITEM ────────────────────────────────────────────────
        dataitem(SalesLine; "Sales Line")
        {
            // DataItemLink: The JOIN condition between child and parent.
            // LEFT side  = child table field
            // RIGHT side = parent table field (referenced via 'field(...)')
            // This generates: WHERE SalesLine."Document Type" = SalesHeader."Document Type"
            //                   AND SalesLine."Document No." = SalesHeader."No."
            DataItemLink = "Document Type" = field("Document Type"),
                           "Document No." = field("No.");

            // DataItemLinkReference: Explicitly declares which dataitem is the parent.
            // Required when the parent is not the immediately enclosing dataitem.
            // In simple 2-level nesting, it's optional but good practice.
            DataItemLinkReference = SalesHeader;

            // This fixed filter is applied IN ADDITION to the DataItemLink.
            // So lines with Type = ' ' (blank, i.e. comment lines) are excluded.
            DataItemTableView = where("Document Type" = const(Invoice),
                                      Type = filter(<> " "));

            column(LineNo; "Line No.") { }
            column(ItemNo; "No.") { }
            column(Description; Description) { }
            column(Quantity; Quantity) { }
            column(UnitPrice; "Unit Price") { }
            column(LineAmount; "Line Amount") { }
            column(VATPct; "VAT %") { }

            trigger OnAfterGetRecord()
            begin
                // You can access parent fields directly via the parent dataitem name:
                // SalesHeader."No." → the current parent header's No.
                // This works because BC keeps the parent record in scope.
                if SalesHeader."Currency Code" = '' then
                    CurrencyCode := 'LCY'
                else
                    CurrencyCode := SalesHeader."Currency Code";
            end;
        }

        trigger OnAfterGetRecord()
        begin
            // The child dataitem runs AFTER this trigger for each parent record.
            // So execution order per parent record is:
            //   1. SalesHeader.OnAfterGetRecord
            //   2. Write SalesHeader columns to XML
            //   3. SalesLine.OnPreDataItem (only first parent)
            //   4. For each SalesLine: OnAfterGetRecord + write columns
            //   5. SalesLine.OnPostDataItem (only last parent)
            //   6. Next SalesHeader record → repeat
        end;
    }
}

var
    CurrencyCode: Code[10];
```

### 4.2 Three-Level Nesting Example

```al
// Order Header → Order Lines → Line Charges
dataitem(PurchHeader; "Purchase Header")
{
    DataItemTableView = where("Document Type" = const(Order));
    column(PurchNo; "No.") { }

    dataitem(PurchLine; "Purchase Line")
    {
        DataItemLink = "Document Type" = field("Document Type"),
                       "Document No." = field("No.");
        DataItemLinkReference = PurchHeader;
        DataItemTableView = where("Document Type" = const(Order));

        column(PurchLineNo; "Line No.") { }
        column(PurchItemNo; "No.") { }

        dataitem(ItemCharge; "Item Charge Assignment (Purch)")
        {
            // Links to PurchLine using TWO parent fields
            DataItemLink = "Document Type" = field("Document Type"),
                           "Document No." = field("Document No."),
                           "Document Line No." = field("Line No.");
            DataItemLinkReference = PurchLine;

            column(ChargeItemNo; "Item Charge No.") { }
            column(ChargeAmount; "Amount to Assign") { }
        }
    }
}
```

### 4.3 PrintOnlyIfDetail — Explained

```al
dataitem(SalesHeader; "Sales Header")
{
    PrintOnlyIfDetail = true;
    // Effect: If SalesLine returns 0 rows for a given SalesHeader record,
    // that SalesHeader row is COMPLETELY OMITTED from the XML dataset.
    // Without this, the header row would appear with no child rows —
    // which usually causes an ugly blank section in the printed output.

    dataitem(SalesLine; "Sales Line")
    {
        DataItemLink = "Document No." = field("No.");
    }
}
```

---

## 5. Report Trigger Lifecycle (Complete)

### 5.1 Full Execution Order

```
Report.Run() called
│
├─► OnInitReport()
│     Purpose: Initialize variables before request page opens.
│     CurrReport.Preview is NOT yet known here.
│
├─► [Request Page shown — user sets filters and options]
│
├─► OnPreReport()
│     Purpose: Validate options. Set final filters. Prepare global state.
│     CurrReport.UseRequestPage tells you if request page was shown.
│     CurrReport.Preview tells you if user clicked Preview (not Print).
│
├─► DataItem 1 loop:
│   ├─► OnPreDataItem()      (once, before first record)
│   ├─► [Fetch record 1]
│   │   ├─► OnAfterGetRecord()
│   │   ├─► [Evaluate columns] → write to XML
│   │   └─► [Child DataItem loop runs here if nested]
│   ├─► [Fetch record 2]
│   │   └─► ... repeat ...
│   └─► OnPostDataItem()     (once, after last record)
│
├─► DataItem 2 loop (if any at same level):
│   └─► ... same pattern ...
│
└─► OnPostReport()
      Purpose: Final actions. Messages. Audit records. Emails.
      Note: At this point all data is collected. Rendering hasn't started.
```

### 5.2 All Triggers Explained

```al
// ── REPORT-LEVEL TRIGGERS ────────────────────────────────────────────────────

trigger OnInitReport()
begin
    // WHEN: Before the request page opens.
    // WHY:  Set default values for request page variables so the page
    //       opens with sensible pre-filled values.
    // CAN:  Access global variables. Cannot yet access CurrReport.Preview.
    StartDate := CalcDate('<-1M>', WorkDate());
    EndDate := WorkDate();
end;

trigger OnPreReport()
begin
    // WHEN: After user closes request page (clicked OK or Preview).
    // WHY:  Validate options. Set global filters. Prepare output.
    // CAN:  Access CurrReport.Preview to know if this is a preview run.
    //       Access all request page variables.
    if StartDate > EndDate then
        Error('Start Date cannot be after End Date.');
    // Error() here aborts the report before any data is fetched.

    if CurrReport.Preview then
        Message('Running in preview mode — no data will be saved.');
end;

trigger OnPostReport()
begin
    // WHEN: After ALL dataitems have finished processing.
    //       After all XML dataset rows are written.
    //       BEFORE the layout renders the output.
    //       Wait — actually OnPostReport fires AFTER rendering too.
    //       More precisely: after the full report execution completes.
    // WHY:  Show summary messages. Write audit log. Send notifications.
    // CAN:  Show Message(), create records, send emails.
    if ProcessedCount > 0 then
        Message('Processed %1 records.', ProcessedCount);
end;

// ── DATAITEM-LEVEL TRIGGERS ──────────────────────────────────────────────────

// Inside a dataitem:

trigger OnPreDataItem()
begin
    // WHEN: Once, before the first record of THIS dataitem is fetched.
    // WHY:  Apply programmatic filters, change sort order, skip the dataitem.
    // NOTE: Filters set here are ADDED to request page user filters.

    SetRange(Blocked, false);
    // Adds filter: only non-blocked records.
    // User's request page filters are still applied on top of this.

    CurrReport.Break();
    // Immediately stops this dataitem (no records fetched at all).
    // Execution jumps to OnPostDataItem.
    // Use when a condition makes processing pointless.
end;

trigger OnAfterGetRecord()
begin
    // WHEN: After EACH record is fetched from the database.
    // WHY:  Compute values, skip records, accumulate totals.
    // MOST IMPORTANT trigger — used in almost every real report.

    CurrReport.Skip();
    // Skips the CURRENT record — it is not written to the XML dataset.
    // Child dataitems do NOT run for skipped records.
    // Execution resumes with fetching the next record.
end;

trigger OnPostDataItem()
begin
    // WHEN: Once, after the last record of THIS dataitem is processed.
    // WHY:  Finalize accumulators. Write summary rows to temp tables.
end;
```

### 5.3 DataItem Trigger Quick Reference

| Trigger | Fires | Count | Common Use |
|---|---|---|---|
| `OnPreDataItem` | Before first record | Once per dataitem | Add filters, set sort, call `CurrReport.Break()` |
| `OnAfterGetRecord` | After each record fetch | Once per row | Compute columns, call `CurrReport.Skip()` |
| `OnPostDataItem` | After last record | Once per dataitem | Finalize summaries |

---

## 6. Request Page — Deep Dive

### 6.1 What the Request Page Actually Is

The request page is a **special-purpose Page object** embedded in the report. It behaves almost identically to a normal AL Page, with these differences:
- It has no `SourceTable` — data comes from report-level variables.
- It automatically includes a "Filter" tab for each dataitem's `RequestFilterFields`.
- It has built-in Print/Preview/Send/Cancel buttons.
- Its values are serialized to XML and stored per-user (when `SaveValues = true`).

### 6.2 Full Request Page Anatomy

```al
requestpage
{
    SaveValues = true;
    // SaveValues: When true, BC saves each user's last-used request page
    // values to the database (table "Object Options").
    // The next time the same user runs this report, those values are pre-filled.
    // Per-user, per-report storage. Default: false.

    layout
    {
        area(content)
        {
            // 'area(content)' is the only area type on a request page.
            // Unlike normal pages, there's no area(factboxes) etc.

            group(Options)
            // A 'group' creates a collapsible section with a header.
            // The group name is used as the section's ID.
            {
                Caption = 'Report Options';
                // Caption is what users see as the section title.

                field(StartDateField; StartDate)
                // field(ControlName; VariableOrField)
                // ControlName: Internal name for this UI control.
                // StartDate:   Must be a variable declared in the report's var section.
                //              The field type is inferred from the variable type.
                {
                    ApplicationArea = All;
                    Caption = 'Start Date';
                    ToolTip = 'Specifies the first date to include in the report.';
                    // ToolTip is shown when user hovers — always fill this in.
                }

                field(EndDateField; EndDate)
                {
                    ApplicationArea = All;
                    Caption = 'End Date';
                    ToolTip = 'Specifies the last date to include in the report.';
                }

                field(ShowDetailsField; ShowDetails)
                {
                    ApplicationArea = All;
                    Caption = 'Show Detail Lines';
                    ToolTip = 'Show individual line items for each document.';
                }

                field(CurrencyFilterField; CurrencyFilter)
                {
                    ApplicationArea = All;
                    Caption = 'Currency Filter';
                    // For Code fields, BC shows a lookup automatically
                    // if the variable is a Code type with a TableRelation.
                    // Without TableRelation, it's a plain text box.
                    TableRelation = Currency.Code;
                    // TableRelation on a request page field gives a lookup button.
                }
            }

            group(Advanced)
            {
                Caption = 'Advanced';

                field(MaxRowsField; MaxRows)
                {
                    ApplicationArea = All;
                    Caption = 'Max Rows';
                    MinValue = 1;
                    MaxValue = 1000000;
                    // MinValue/MaxValue work on request page fields.
                }
            }
        }
    }

    actions
    {
        area(processing)
        {
            action(SetDefaults)
            {
                ApplicationArea = All;
                Caption = 'Set Defaults';
                Image = Default;
                ToolTip = 'Reset all options to their default values.';

                trigger OnAction()
                begin
                    // Runs when user clicks this button.
                    // Can modify the request page variables.
                    // The page re-renders with new values.
                    StartDate := CalcDate('<-CM>', WorkDate()); // first day of current month
                    EndDate := WorkDate();
                    ShowDetails := true;
                end;
            }
        }
    }

    // ── REQUEST PAGE TRIGGERS ────────────────────────────────────────────────

    trigger OnOpenPage()
    begin
        // Fires when the request page is about to be shown to the user.
        // Use to initialize variables if they haven't been set yet
        // (e.g., first time the report is run with SaveValues = true).
        if StartDate = 0D then
            StartDate := CalcDate('<-1M>', WorkDate());
        if EndDate = 0D then
            EndDate := WorkDate();
    end;

    trigger OnQueryClosePage(CloseAction: Action): Boolean
    begin
        // Fires when the user tries to close the request page.
        // CloseAction: Action::OK (Print/Preview clicked), Action::Cancel, etc.
        // Return true  → allow the page to close.
        // Return false → keep the page open (show an error to guide the user).
        if CloseAction = Action::OK then begin
            if StartDate > EndDate then begin
                Message('Start Date must be before or equal to End Date.');
                exit(false); // Keep the request page open
            end;
            if StartDate = 0D then begin
                Message('Please enter a Start Date.');
                exit(false);
            end;
        end;
        exit(true); // Allow closing
    end;
}

// ── VARIABLES USED BY REQUEST PAGE ──────────────────────────────────────────
// These must be in the report's var section (not inside requestpage).
var
    StartDate: Date;
    EndDate: Date;
    ShowDetails: Boolean;
    CurrencyFilter: Code[10];
    MaxRows: Integer;
```

### 6.3 Skipping the Request Page

```al
report 50101 "Silent Batch Report"
{
    UseRequestPage = false;
    // When false: The request page is NEVER shown.
    // The report runs immediately when called.
    // Useful for reports triggered from code that pre-set all filters.
    // Users cannot override filters — all filtering must be done in code.

    dataset
    {
        dataitem(Customer; Customer) { ... }
    }
}
```

### 6.4 Request Page XML Serialization

When `SaveValues = true`, BC serializes the request page state to XML and stores it in the `Object Options` table. The XML looks like:

```xml
<ReportParameters name="My Sales Report" id="50100">
  <Options>
    <Field name="StartDate">2024-01-01</Field>
    <Field name="EndDate">2024-01-31</Field>
    <Field name="ShowDetails">true</Field>
  </Options>
  <DataItems>
    <DataItem name="Customer">
      <Filters>
        <Filter fieldname="No." value="C001..C999"/>
      </Filters>
    </DataItem>
  </DataItems>
</ReportParameters>
```

This XML is what `REPORT.RunRequestPage()` returns and what `REPORT.Execute()` accepts.

---

## 7. Labels — Translation System

### 7.1 What Labels Are and Why They Exist

Labels solve a specific problem: **layout files (RDLC, Word) are not translated automatically**. If you hard-code the text "Customer No." directly in the RDLC, it will always be in English regardless of the user's language.

Labels are the solution:
1. You define them in AL with a default English text.
2. BC automatically adds them to the XML dataset as special columns named `<LabelName>_lblCaption`.
3. Translators translate them via `.xlf` translation files.
4. At runtime, BC uses the correct translated text.
5. Your RDLC/Word layout reads `Fields!CustomerNoLbl_lblCaption.Value` — always translated.

### 7.2 Full Label Syntax

```al
labels
{
    // Syntax: LabelName = 'Default Text' [, Property = Value]*;

    ReportTitleLbl = 'Sales Invoice';
    // Simplest form. Default text = 'Sales Invoice'.
    // In RDLC: Fields!ReportTitleLbl_lblCaption.Value

    CompanyNameLbl = 'Company Name', Comment = 'Header section label';
    // Comment: A note for translators explaining the context.
    // Not shown to users — only in .xlf translation files.

    PageOfLbl = 'Page %1 of %2', MaxLength = 50;
    // MaxLength: Limits the translated text to this character count.
    // Translators are warned if they exceed it.

    CurrencyLbl = 'Currency', Locked = true;
    // Locked = true: This label should NOT be translated.
    // Use for technical terms, product names, abbreviations that must stay constant.

    // ── COMMON LABELS FOR A DOCUMENT REPORT ─────────────────────────────────
    InvoiceNoLbl        = 'Invoice No.';
    PostingDateLbl      = 'Posting Date';
    DueDateLbl          = 'Due Date';
    CustomerNoLbl       = 'Customer No.';
    CustomerNameLbl     = 'Customer Name';
    AddressLbl          = 'Address';
    ItemNoLbl           = 'Item No.';
    DescriptionLbl      = 'Description';
    QuantityLbl         = 'Quantity';
    UnitPriceLbl        = 'Unit Price';
    DiscountPctLbl      = 'Disc. %';
    AmountLbl           = 'Amount';
    VATAmountLbl        = 'VAT Amount';
    TotalAmountLbl      = 'Total Amount';
    PageLbl             = 'Page';
    OfLbl               = 'of';
}
```

### 7.3 Referencing Labels in RDLC

In the RDLC `.rdlc` file, labels appear as dataset fields:

```
Label defined in AL:     CustomerNoLbl = 'Customer No.';
XML field name:          CustomerNoLbl_lblCaption
RDLC expression:         =Fields!CustomerNoLbl_lblCaption.Value
```

### 7.4 Using Labels in AL Code (Rare)

You can also reference labels directly in AL if needed:

```al
// Labels defined in the labels section can be used as Text constants in AL:
// However, this is uncommon. Labels are primarily for layouts.
// For AL text constants, use 'Label' type variables instead:

var
    MyErrorLbl: Label 'No records found for the selected filters.';
    // This is an AL Label variable — different from the report labels section.
    // Report labels section → for layouts (RDLC/Word)
    // var Label type        → for AL code (Error, Message, etc.)
begin
    Error(MyErrorLbl);
end;
```

---

## 8. Report Layouts — RDLC, Word, Excel

### 8.1 Layout Architecture

```
AL Report Object
│
├── dataset section    → Defines what data goes into the XML
├── labels section     → Defines translatable text constants
└── rendering section  → Points to layout files
                         │
                         ├── RDLC Layout (.rdlc)
                         │     → Microsoft Report Definition Language
                         │     → Best for: precise formatted documents (invoices, statements)
                         │     → Designed in: Visual Studio or Report Builder
                         │
                         ├── Word Layout (.docx)
                         │     → Microsoft Word Mail Merge
                         │     → Best for: letter-style documents, correspondence
                         │     → Designed in: Microsoft Word
                         │
                         └── Excel Layout (.xlsx)
                               → Excel template with named cells
                               → Best for: analytical data, pivot-ready output
                               → Designed in: Microsoft Excel
```

### 8.2 RDLC Layout — Deep Dive

```al
rendering
{
    layout("InvoiceRDLC")
    // Layout identifier: used internally and as the key for DefaultRenderingLayout.
    {
        Type = RDLC;
        // Tells BC this is an RDLC layout.

        LayoutFile = 'src/Reports/Layouts/SalesInvoice.rdlc';
        // Path relative to the AL project root.
        // The .rdlc file must exist at this path.
        // BC compiles the layout into the .app package.

        Caption = 'Classic Invoice (RDLC)';
        // Shown in the layout picker dialog when the user chooses a layout.

        Summary = 'Traditional formatted invoice for printing on A4 paper.';
        // Optional longer description shown in the layout picker.
    }
}
```

**Key RDLC concepts:**

| RDLC Concept | Description |
|---|---|
| Dataset | The report's XML data. In RDLC, you define a "dataset" that maps to the BC XML. |
| Tablix | A table/matrix/list control. Most report data is displayed in a Tablix. |
| `=Fields!ColumnName.Value` | Read a column value from the current row. |
| `=Fields!LabelName_lblCaption.Value` | Read a translated label. |
| Groups | Tablix rows can be grouped by a field — creates sub-totals and headers. |
| Page Header/Footer | Sections that repeat on every page. Use for page numbers, company info. |
| Report Header/Footer | Sections that appear only on the first/last page. |
| `=Globals!PageNumber.Value` | Built-in: current page number. |
| `=Globals!TotalPages.Value` | Built-in: total page count. |

**RDLC expression examples:**

```
=Fields!SellToCustomerName.Value           → Display customer name
=Format(Fields!PostingDate.Value, "dd/MM/yyyy")  → Format a date
=IIF(Fields!Amount.Value > 0, "Positive", "Zero or Negative")  → Conditional
=Sum(Fields!LineAmount.Value)              → Sum within a group
=Fields!ReportTitleLbl_lblCaption.Value    → Translated label
="Page " & Globals!PageNumber.Value & " of " & Globals!TotalPages.Value
```

### 8.3 Word Layout — Deep Dive

```al
report 50102 "Word Invoice"
{
    WordMergeDataItem = SalesInvHeader;
    // REQUIRED for Word layouts.
    // Specifies which dataitem is the "root" for the Word mail merge.
    // Each row in this dataitem produces one merged document (or one page).
    // Child dataitem rows appear in repeating sections within the document.

    dataset
    {
        dataitem(SalesInvHeader; "Sales Invoice Header") { ... }
    }

    rendering
    {
        layout(WordLayout)
        {
            Type = Word;
            LayoutFile = 'src/Reports/Layouts/Invoice.docx';
            Caption = 'Modern Invoice (Word)';
        }
    }
}
```

**Word layout design process:**
1. Download the base Word template from BC (Report Layouts page).
2. In Word: **Mailings → Insert Merge Field** to insert dataset columns.
3. For repeating sections (lines): insert a repeating section content control.
4. Map the repeating section to the child dataitem name.
5. Inside the repeating section, insert child column merge fields.
6. Upload the completed .docx back to BC or reference it via `LayoutFile`.

### 8.4 Excel Layout — Deep Dive

```al
rendering
{
    layout("SalesAnalysisExcel")
    {
        Type = Excel;
        LayoutFile = 'src/Reports/Layouts/SalesAnalysis.xlsx';
        Caption = 'Sales Analysis (Excel)';
    }
}
```

**Excel layout rules:**
- The Excel file **must** have a sheet named exactly `Data`. Column headers in row 1 of this sheet must **exactly match** the dataset column names.
- A sheet named `Metadata` is auto-generated by BC at runtime — do not delete it or rename it.
- Additional sheets (pivot tables, charts) can reference the `Data` sheet and will auto-update.
- Best for: management dashboards, pivot-ready exports, analytical reports.

### 8.5 Multiple Layouts

```al
report 50103 "Sales Invoice Multi-Layout"
{
    DefaultRenderingLayout = WordLayout;
    // Which layout is selected by default when the user opens the report.
    // References the layout identifier defined in rendering{}.
    // If not set, BC uses the first layout in the rendering section.

    rendering
    {
        layout(WordLayout)
        {
            Type = Word;
            LayoutFile = 'src/Reports/Layouts/Invoice.docx';
            Caption = 'Invoice (Word) — Default';
        }
        layout(RDLCLayout)
        {
            Type = RDLC;
            LayoutFile = 'src/Reports/Layouts/Invoice.rdlc';
            Caption = 'Invoice (Classic RDLC)';
        }
        layout(ExcelLayout)
        {
            Type = Excel;
            LayoutFile = 'src/Reports/Layouts/Invoice.xlsx';
            Caption = 'Invoice Data (Excel)';
        }
    }
}
```

Users can switch layouts via: **Report Request Page → Send To → Select Layout**.

---

## 9. Report Properties — Every Property Explained

```al
report 50104 "All Properties Demonstrated"
{
    // ── IDENTIFICATION ───────────────────────────────────────────────────────

    Caption = 'All Properties Demo';
    // Displayed name in UI. Translatable. Use this instead of relying on object name.

    UsageCategory = ReportsAndAnalysis;
    // Controls Tell Me search placement. Without this: hidden from Tell Me.
    // Values: ReportsAndAnalysis | Administration | Documents | Lists | Tasks | None

    ApplicationArea = All;
    // License area gate. 'All' = always visible regardless of BC license.

    // ── BEHAVIOR ─────────────────────────────────────────────────────────────

    ProcessingOnly = false;
    // false (default): Report has a layout and produces visual output.
    // true: No layout. Report is just code that processes data. Like a batch codeunit.
    // When true: rendering{} section is ignored. No PDF/Word/Excel is produced.

    UseRequestPage = true;
    // true (default): Show the request page before running.
    // false: Skip the request page. Run immediately with no user interaction.

    ShowPrintStatus = true;
    // true (default): Shows a "Printing..." progress dialog while the report runs.
    // false: No status dialog. Useful for silent background reports.

    TransactionType = Retrieve;
    // Retrieve (default): Read-only transaction. Cannot modify records.
    // Update: Read-write transaction. Required if OnAfterGetRecord modifies records.
    // NOTE: For processing-only reports that write data, use Update.

    // ── LAYOUT & RENDERING ───────────────────────────────────────────────────

    DefaultRenderingLayout = MyLayout;
    // Which layout is pre-selected in the layout picker. Must match a layout ID
    // defined in the rendering{} section.

    WordMergeDataItem = MyDataItem;
    // REQUIRED when using Word layouts. The root dataitem for the mail merge.

    EnableExternalImages = false;
    // false (default): Blocks external image URLs in RDLC for security.
    // true: Allows images from external URLs (e.g., company logo from web).

    EnableHyperlinks = false;
    // false (default): Disables clickable hyperlinks in RDLC output.
    // true: Allows hyperlinks in the rendered PDF.

    // ── DATA LIMITS ──────────────────────────────────────────────────────────

    MaximumDataSetSize = 1000000;
    // Override the default maximum row limit (1,000,000 rows).
    // Increasing this is rarely needed — if you need more rows, rethink your design.

    // ── PAPER HANDLING ───────────────────────────────────────────────────────

    PaperSourceDefaultPage = Upper;
    // Default paper tray for all pages.
    // Values: Upper | Lower | Middle | Manual | Envelope | EnvelopeManual |
    //         Auto | Tractor | SmallFormat | LargeFormat | LargeCapacity |
    //         Cassette | FormSource | Default

    PaperSourceFirstPage = Upper;
    // Paper tray used for the FIRST page only.
    // Common use: letterhead paper in tray 1, plain paper in tray 2.

    PaperSourceLastPage = Lower;
    // Paper tray used for the LAST page only.
    // Common use: a special back page from a different tray.
}
```

---

## 10. Running Reports — All Methods

### 10.1 Choosing the Right Method

```
Do you need to show the request page?
│
├─ YES → Does the caller need to know if the user cancelled?
│        ├─ YES → REPORT.RunModal()  → returns false if cancelled
│        └─ NO  → REPORT.Run()
│
└─ NO  → What output do you need?
          ├─ Print to printer  → REPORT.Print()
          ├─ PDF file/stream   → REPORT.SaveAsPdf()
          ├─ Word document     → REPORT.SaveAsWord()
          ├─ Excel workbook    → REPORT.SaveAsExcel()
          ├─ HTML string       → REPORT.SaveAsHtml()
          ├─ Run code only     → REPORT.Execute() (ProcessingOnly)
          └─ Just get XML params (no run) → REPORT.RunRequestPage()
```

### 10.2 REPORT.Run — Annotated

```al
// Signature:
// REPORT.Run(ReportId [, RequestPage: Boolean] [, SystemPrinter: Boolean] [, var Record])

// ── Minimal call ─────────────────────────────────────────────────────────────
REPORT.Run(Report::"Sales Invoice");
// Report::"Sales Invoice" → uses the report object name to get the ID.
// You can also write REPORT.Run(50600) — using the ID directly.
// Shows request page. Uses default printer.

// ── Skip request page ────────────────────────────────────────────────────────
REPORT.Run(Report::"Sales Invoice", false);
// Second param = false → skip request page, run immediately.
// No user interaction. Report runs with no user-set filters.

// ── Pre-filter the record ─────────────────────────────────────────────────────
SalesHeader.SetRange("Document Type", SalesHeader."Document Type"::Invoice);
SalesHeader.SetRange("No.", '10000');
REPORT.Run(Report::"Sales Invoice", true, false, SalesHeader);
// Fourth param: a pre-filtered record.
// The first dataitem in the report whose table matches SalesHeader's table
// will have these filters pre-applied BEFORE the request page opens.
// Users see these as pre-set "initial" filters on the request page.
// Third param = false → don't force system printer (use user's default).

// ── Force system printer ─────────────────────────────────────────────────────
REPORT.Run(Report::"Sales Invoice", false, true);
// Third param = true → bypass printer selection, use system default printer.
// Useful for silent printing from the server side.
```

### 10.3 REPORT.RunModal — Annotated

```al
// Same as Run but returns a Boolean.
// Returns true if the user clicked Print/Preview/OK.
// Returns false if the user clicked Cancel.

if REPORT.RunModal(Report::"Customer - List", true, false, Customer) then
    Message('Report printed successfully.')
else
    Message('User cancelled the report.');

// USE CASE: You need to take action only if the report actually ran.
// Example: Update a "Last Printed" date field after printing.
```

### 10.4 REPORT.Print — Annotated

```al
// Sends directly to a printer — NO request page shown.
// The report runs silently and output goes to the printer.

// ── Print to default printer ──────────────────────────────────────────────────
REPORT.Print(Report::"Sales Invoice", false);
// Second param = false → don't show request page.

// ── Print to a named printer ─────────────────────────────────────────────────
REPORT.Print(Report::"Sales Invoice", false, 'Microsoft Print to PDF');
// Third param: printer name. Must be a printer installed on the BC server.

// ── Print with pre-filtered record ───────────────────────────────────────────
SalesInvHeader.SetRecFilter(); // SetRecFilter() filters to just this one record
REPORT.Print(Report::"Sales Invoice", false, '', SalesInvHeader);
// Empty string for printer = use default printer.

// IMPORTANT: REPORT.Print sends to the SERVER's printer.
// In cloud BC (SaaS), this goes through the Universal Print service.
// For client-side printing, use REPORT.Run() instead.
```

### 10.5 REPORT.SaveAsPdf — Annotated

```al
// Renders the report to PDF format and saves to a stream or file path.

// ── Save to a stream (most common in cloud BC) ────────────────────────────────
var
    TempBlob: Codeunit "Temp Blob";
    OutStr: OutStream;
    InStr: InStream;
begin
    // Step 1: Pre-filter to the specific record(s) you want
    SalesInvHeader.SetRecFilter();
    // SetRecFilter() creates a filter matching the current record's primary key.
    // Without this, ALL records would be included.

    // Step 2: Create the output stream
    TempBlob.CreateOutStream(OutStr);
    // TempBlob holds binary data in memory (no disk file needed in cloud).

    // Step 3: Render the report to PDF into the stream
    REPORT.SaveAsPdf(Report::"My Sales Invoice", OutStr, SalesInvHeader);
    // This runs Phase 1 (data collection) + Phase 2 (rendering to PDF).
    // The PDF bytes go into OutStr → which goes into TempBlob.

    // Step 4: Use the PDF (email, attach to record, download, etc.)
    TempBlob.CreateInStream(InStr);
    // Switch TempBlob to read mode.

    // Example: Download to user's browser
    DownloadFromStream(InStr, 'Download', '', 'PDF Files (*.pdf)|*.pdf', 'Invoice.pdf');
end;

// ── Save to a server file path (on-prem only) ─────────────────────────────────
REPORT.SaveAsPdf(Report::"Sales Invoice", '/home/reports/Invoice_10000.pdf', SalesInvHeader);
// NOT recommended for cloud BC — use stream approach instead.
```

### 10.6 SaveAsWord, SaveAsExcel, SaveAsHtml

```al
// All follow the same pattern as SaveAsPdf.
// Replace the method name — everything else is identical.

// ── SaveAsWord ────────────────────────────────────────────────────────────────
REPORT.SaveAsWord(Report::"Sales Invoice", OutStr, SalesInvHeader);
// Output: .docx format (Word document)
// Uses the Word layout if available, otherwise falls back to RDLC.

// ── SaveAsExcel ───────────────────────────────────────────────────────────────
REPORT.SaveAsExcel(Report::"Customer - List", OutStr);
// Output: .xlsx format (Excel workbook)
// No record filter needed here — Customer - List shows all customers.

// ── SaveAsHtml ────────────────────────────────────────────────────────────────
REPORT.SaveAsHtml(Report::"Customer - List", OutStr);
// Output: HTML string — useful for embedding in email body.
// Not all layouts support HTML output cleanly.
```

### 10.7 REPORT.Execute — Annotated

```al
// Runs the report's DATA COLLECTION phase only (no rendering).
// Used for processing-only reports that are driven by XML parameters.
// Also used to run a report with programmatically-built request page XML.

var
    RequestPageXml: Text;
begin
    // Build the XML parameters (what would normally come from the request page)
    // You can get a valid XML template from REPORT.RunRequestPage()
    RequestPageXml := '<ReportParameters name="My Report" id="50100">' +
                      '<Options><Field name="StartDate">2024-01-01</Field></Options>' +
                      '</ReportParameters>';

    REPORT.Execute(Report::"My Report", RequestPageXml);
    // Runs the report with these parameters.
    // For ProcessingOnly reports: this IS the full execution.
    // For layout reports: this only runs data collection, no output produced.
end;
```

### 10.8 REPORT.RunRequestPage — Annotated

```al
// Shows ONLY the request page dialog.
// Does NOT run the report.
// Returns the user's selections as XML text.
// Returns '' (empty) if user clicked Cancel.

var
    RequestPageXml: Text;
    TempBlob: Codeunit "Temp Blob";
    OutStr: OutStream;
begin
    // Show request page, capture user's choices
    RequestPageXml := REPORT.RunRequestPage(Report::"Sales Invoice");

    if RequestPageXml = '' then begin
        Message('User cancelled.');
        exit;
    end;

    // Now run the report with those choices
    // (e.g., save as PDF without showing request page again)
    TempBlob.CreateOutStream(OutStr);
    REPORT.SaveAsPdf(Report::"Sales Invoice", OutStr);
    // Note: The filters the user set are stored in the session state,
    // so SaveAsPdf will use them even without passing RequestPageXml directly.

    // USE CASE: Show request page first, then do custom logic, then render.
    // Gives you maximum control over the report execution flow.
end;
```

---

## 11. Processing-Only Reports

### 11.1 Concept

A processing-only report uses the report framework's **data iteration engine** to loop through records and run business logic — without producing any printed output.

**Why use a report instead of a codeunit?**
- Automatic request page with filter UI (users can scope the operation).
- Automatic progress dialog.
- Schedulable via Job Queue.
- Consistent UX pattern users already understand.
- Built-in filter handling.

### 11.2 Full Example with Annotations

```al
report 50105 "Update Customer Credit Limit"
{
    Caption = 'Update Customer Credit Limit';
    UsageCategory = Administration;
    ApplicationArea = All;
    ProcessingOnly = true;
    // KEY PROPERTY: No layout, no rendered output.
    // The report engine runs data collection triggers only.
    // OnPostReport fires after all records, but nothing is printed.

    dataset
    {
        dataitem(Customer; Customer)
        {
            RequestFilterFields = "No.", "Customer Posting Group", "Country/Region Code";
            // Users can scope which customers are updated.
            // This is the main UX advantage over a plain codeunit.

            trigger OnAfterGetRecord()
            begin
                // This fires for every Customer record matching the user's filters.
                // Here we do the actual business logic.

                if NewCreditLimit <> Customer."Credit Limit (LCY)" then begin
                    Customer."Credit Limit (LCY)" := NewCreditLimit;
                    Customer.Modify(true);
                    // Modify(true) runs the OnModify trigger on Customer.
                    // Use TransactionType = Update (default for ProcessingOnly).
                    UpdatedCount += 1;
                end else
                    SkippedCount += 1;
            end;
        }
    }

    requestpage
    {
        SaveValues = true;
        layout
        {
            area(content)
            {
                group(Options)
                {
                    Caption = 'Update Options';

                    field(NewCreditLimitField; NewCreditLimit)
                    {
                        ApplicationArea = All;
                        Caption = 'New Credit Limit (LCY)';
                        ToolTip = 'The credit limit to apply to all selected customers.';
                        MinValue = 0;
                    }
                }
            }
        }
    }

    trigger OnPreReport()
    begin
        // Validate BEFORE any records are processed.
        if NewCreditLimit = 0 then
            if not Confirm('Credit limit is 0. This will remove all credit limits. Continue?') then
                CurrReport.Quit();
        // CurrReport.Quit() aborts the entire report immediately.
        // Nothing is processed, nothing is saved.
    end;

    trigger OnPostReport()
    begin
        // Fires after ALL customers have been processed.
        // Perfect for showing a summary result message.
        Message('Done. %1 customer(s) updated, %2 skipped (already had this limit).',
                UpdatedCount, SkippedCount);
    end;

    var
        NewCreditLimit: Decimal;
        UpdatedCount: Integer;
        SkippedCount: Integer;
}
```

---

## 12. Report Extensions — Deep Dive

### 12.1 What Report Extensions Do

A `reportextension` lets you add to an existing base report **without modifying its source code**. This is critical for:
- Microsoft base app reports (you can't edit them directly).
- ISV reports where you want to add your own columns/logic.
- AppSource extensions that must stay upgrade-safe.

### 12.2 What You CAN Do in a Report Extension

| Area | Operations |
|---|---|
| `dataset` | `add()` columns to existing dataitems, `addafter()`/`addbefore()` new dataitems |
| `dataset` | `modify()` to hook into existing dataitem triggers |
| `requestpage` | `addlast()`/`addfirst()`/`addafter()`/`addbefore()` new fields/groups |
| `labels` | Add new labels |
| Triggers | Hook into `OnPreReport`, `OnPostReport`, and dataitem triggers |

### 12.3 Full Report Extension Example

```al
reportextension 50200 "Sales Invoice Ext" extends "Standard Sales - Invoice"
// "Standard Sales - Invoice" is the base report name (exact match required).
// You can also extend by ID: extends Report::"Standard Sales - Invoice"
// The extension ID (50200) must be in your app's idRanges.
{
    dataset
    {
        // ── ADD COLUMNS TO AN EXISTING DATAITEM ──────────────────────────────
        add(Header)
        // 'Header' is the DATAITEM NAME (not the table name) in the base report.
        // You must know the exact dataitem name from the base report's AL source.
        // For Microsoft base app reports, check docs.microsoft.com or use F12 in VS Code.
        {
            column(ExternalDocNo; "External Document No.")
            // Adds a new column to the Header dataitem's XML output.
            // The layout (if extended) can now reference Fields!ExternalDocNo.Value
            { }

            column(YourReference; "Your Reference") { }
            column(ShipmentMethodDesc; ShipmentMethodDescription) { }
            // ShipmentMethodDescription must be a report-level var or field.
        }

        // ── ADD A NEW DATAITEM AFTER AN EXISTING ONE ─────────────────────────
        addafter(Line)
        // 'Line' is the existing child dataitem name in the base report.
        // addafter() inserts the new dataitem AFTER 'Line' in the dataset structure.
        {
            dataitem(SalesCommentLine; "Sales Comment Line")
            // This is a completely new dataitem — not in the base report.
            {
                DataItemLink = "Document Type" = field("Document Type"),
                               "No." = field("Document No.");
                // Links to the base report's Header dataitem fields.
                // 'field("Document No.")' references the PARENT dataitem's field.

                DataItemTableView = where("Document Type" = const("Posted Invoice"));

                column(CommentText; Comment) { }
                column(CommentDate; Date) { }
            }
        }

        // ── HOOK INTO AN EXISTING DATAITEM'S TRIGGERS ─────────────────────────
        modify(Header)
        {
            // Add logic to the existing Header dataitem's triggers.
            // Your code runs IN ADDITION TO the base report's code — not replacing it.
            trigger OnPreDataItem()
            begin
                // This fires after the base report's OnPreDataItem for Header.
                // Use to add additional filters or initialization.
                if OnlyUnpaid then
                    SetRange("Remaining Amount", 1, MaxInt);
            end;

            trigger OnAfterGetRecord()
            begin
                // Fires after the base OnAfterGetRecord.
                // Use to compute your extension columns.
                ShipmentMethodDescription := GetShipmentMethodDesc("Shipment Method Code");
            end;
        }
    }

    requestpage
    {
        layout
        {
            // ── ADD FIELDS TO THE EXISTING REQUEST PAGE ───────────────────────
            addlast(content)
            // 'content' is the area name. You can also use addafter(GroupName) etc.
            {
                group(ExtOptions)
                {
                    Caption = 'Extension Options';

                    field(ShowCommentsField; ShowComments)
                    {
                        ApplicationArea = All;
                        Caption = 'Show Comment Lines';
                        ToolTip = 'Include comment lines below each invoice line.';
                    }

                    field(OnlyUnpaidField; OnlyUnpaid)
                    {
                        ApplicationArea = All;
                        Caption = 'Only Unpaid Invoices';
                    }
                }
            }
        }
    }

    labels
    {
        // Add new labels for the extension columns/sections.
        CommentLbl          = 'Comment';
        ExternalDocNoLbl    = 'External Document No.';
        YourReferenceLbl    = 'Your Reference';
    }

    trigger OnPreReport()
    begin
        // Fires after the base report's OnPreReport.
        // Add your own pre-report logic here.
    end;

    var
        ShowComments: Boolean;
        OnlyUnpaid: Boolean;
        ShipmentMethodDescription: Text[50];

    local procedure GetShipmentMethodDesc(Code: Code[10]): Text[50]
    var
        ShipmentMethod: Record "Shipment Method";
    begin
        if ShipmentMethod.Get(Code) then
            exit(ShipmentMethod.Description);
        exit('');
    end;
}
```

---

## 13. Filtering and Sorting — Complete Mechanism

### 13.1 Filter Layers — How They Stack

BC applies filters in this order (all are cumulative — they AND together):

```
Layer 1 (Design Time):    DataItemTableView = where(...)
                          ↓ Always applied. Cannot be removed.
Layer 2 (Code):           SetRange/SetFilter in OnPreDataItem
                          ↓ Added programmatically. Cannot be removed by user.
Layer 3 (User Filters):   Request page filter fields
                          ↓ User-set at runtime. Only on RequestFilterFields.
Layer 4 (Caller Code):    Record variable passed to REPORT.Run()/SaveAsPdf() etc.
                          ↓ Set by the calling code before the report runs.
                          ↓ Shown as pre-set filters on the request page.
```

All four layers AND together — all conditions must be true for a record to be processed.

### 13.2 Programmatic Filtering

```al
// ── IN OnPreDataItem ─────────────────────────────────────────────────────────
dataitem(Item; Item)
{
    trigger OnPreDataItem()
    begin
        // SetRange: Filter a field to a single value or range.
        SetRange(Type, Type::Inventory);
        // SQL equivalent: WHERE Type = 'Inventory'

        SetRange(Blocked, false);
        // SQL: AND Blocked = false

        // SetFilter: Use filter expressions (wildcards, ranges, etc.)
        SetFilter("Unit Price", '>%1', 100);
        // SQL: AND "Unit Price" > 100

        SetFilter("No.", 'ITEM-1*|ITEM-2*');
        // Filter to items whose No. starts with ITEM-1 or ITEM-2.

        // SetCurrentKey: Change the key used to iterate records.
        // Must be an existing key defined in the table.
        SetCurrentKey("Item Category Code", "No.");

        Ascending(false);
        // Iterate in descending order of the current key.

        // GetFilter: Read the current filter on a field (useful for logging)
        Message('Current date filter: %1', GetFilter("Date Filter"));
    end;
}
```

### 13.3 DataItemTableView — Design-Time Fixed Filter

```al
dataitem(PostedInvoice; "Sales Invoice Header")
{
    // 'sorting(...)' sets the KEY used to read the table.
    // 'where(...)' sets PERMANENT filters users cannot change.
    DataItemTableView = sorting("Posting Date")
                        where("Posting Date" = filter('>01/01/2024'),
                              "Currency Code" = const('EUR'));
    // This report ONLY processes EUR invoices posted after 2024-01-01.
    // These filters are not shown on the request page.
    // Users cannot add filter exceptions to these.
}
```

### 13.4 Pre-Filtering from Calling Code

```al
// Pattern: Filter a record BEFORE passing to REPORT.Run()
// The first matching dataitem (by table) picks up these filters.

procedure PrintCustomerInvoices(CustomerNo: Code[20]; FromDate: Date; ToDate: Date)
var
    SalesInvHeader: Record "Sales Invoice Header";
begin
    SalesInvHeader.SetRange("Sell-to Customer No.", CustomerNo);
    SalesInvHeader.SetRange("Posting Date", FromDate, ToDate);

    // Pass the pre-filtered record. The report's SalesInvHeader dataitem
    // will start with these filters pre-applied.
    // The request page (if shown) will display these as existing filters.
    REPORT.Run(Report::"My Sales Invoice", false, false, SalesInvHeader);
end;
```

### 13.5 Sorting Best Practices

```al
dataitem(Customer; Customer)
{
    // Set a key that supports your sorting needs.
    // WRONG: SetCurrentKey("Credit Limit (LCY)") — if this key doesn't exist,
    //        BC will use a table scan (very slow on large tables).
    // RIGHT: Only use fields that are part of an existing table key.

    trigger OnPreDataItem()
    begin
        // Check existing keys in the Customer table:
        // Key 1: "No." (primary key)
        // Key 2: "Search Name"
        // Key 3: "Customer Posting Group"
        // etc.

        SetCurrentKey("Customer Posting Group");
        // Safe: this key exists.
        // BC will read records in posting group order.
        Ascending(true);
    end;
}
```

---

## 14. CurrReport Functions — Full Reference

`CurrReport` is a built-in object available inside all report triggers. It gives you control over report execution flow.

```al
// ── CurrReport.Skip() ────────────────────────────────────────────────────────
CurrReport.Skip();
// Skips the current record in OnAfterGetRecord.
// The record is NOT written to the XML dataset.
// Child dataitems do NOT run for this record.
// Execution immediately fetches the next parent record.
// IMPORTANT: This only works inside OnAfterGetRecord.

trigger OnAfterGetRecord()
begin
    if "Unit Price" = 0 then
        CurrReport.Skip(); // Don't include free items in the report
end;

// ── CurrReport.Break() ───────────────────────────────────────────────────────
CurrReport.Break();
// Immediately stops processing the CURRENT dataitem.
// No more records are fetched for this dataitem.
// Execution continues with the next dataitem at the same level (if any).
// Then OnPostDataItem fires for the stopped dataitem.
// Works in: OnPreDataItem, OnAfterGetRecord, OnPostDataItem.

trigger OnPreDataItem()
begin
    if not SomeCondition then
        CurrReport.Break(); // Don't process this dataitem at all
end;

// ── CurrReport.Quit() ────────────────────────────────────────────────────────
CurrReport.Quit();
// Aborts the ENTIRE report.
// All processing stops immediately.
// OnPostReport does NOT fire.
// Nothing is printed/saved.
// Use in: OnPreReport for validation that should cancel everything.

trigger OnPreReport()
begin
    if not ConfirmDataIsCorrect() then
        CurrReport.Quit();
end;

// ── CurrReport.Preview ───────────────────────────────────────────────────────
if CurrReport.Preview then begin
    // The user clicked "Preview" (not "Print").
    // You might skip certain side effects (email, audit log) in preview mode.
    Message('This is a preview — no email will be sent.');
end else begin
    // The user clicked "Print" or the report was called from code.
    SendConfirmationEmail();
end;

// ── CurrReport.UseRequestPage ────────────────────────────────────────────────
if CurrReport.UseRequestPage then
    // Report was started with the request page shown.
else
    // Report was called with UseRequestPage = false or REPORT.Run(..., false, ...).

// ── CurrReport.Language ──────────────────────────────────────────────────────
CurrentLanguage := CurrReport.Language;
// Returns the language code used for this report run.
// Useful if you need to look up translated text manually.

// ── CurrReport.PaperSource(PageNo, Source) ───────────────────────────────────
// Change the paper tray for a specific page number.
// Called in OnAfterGetRecord to switch trays dynamically.
CurrReport.PaperSource(1, 2); // Page 1: tray 2 (lower tray = letterhead)
CurrReport.PaperSource(0, 1); // Page 0 = all remaining pages: tray 1 (plain)

// ── CurrReport.NewPage() ──────────────────────────────────────────────────────
// Force a page break in the RDLC output.
// NOTE: NewPage() is only effective in RDLC layouts.
// In Word/Excel layouts, page breaks are controlled by the layout itself.
CurrReport.NewPage();

// ── CurrReport.ObjectId(AsText) ──────────────────────────────────────────────
ReportId := CurrReport.ObjectId(false); // Returns Integer: 50600
ReportName := CurrReport.ObjectId(true); // Returns Text: 'Report 50600'
```

---

## 15. Advanced Patterns — Totals, Grouping, Counters

### 15.1 Running Totals and Grand Totals

```al
report 50300 "Sales Summary with Totals"
{
    dataset
    {
        dataitem(SalesInvHeader; "Sales Invoice Header")
        {
            RequestFilterFields = "Posting Date", "Sell-to Customer No.";

            // These columns hold the ACCUMULATED values.
            // They are set in OnAfterGetRecord as running totals.
            column(GrandTotalAmount; GrandTotalAmount) { }
            column(GrandTotalVAT; GrandTotalVAT) { }
            column(RecordCount; RecordCount) { }

            column(Amount; Amount) { }
            column(AmountInclVAT; "Amount Including VAT") { }
            column(VATAmount; VATAmount) { }  // Calculated: VAT only

            trigger OnAfterGetRecord()
            begin
                // Calculate VAT amount (not a direct field)
                VATAmount := "Amount Including VAT" - Amount;

                // Accumulate into report-level totals
                GrandTotalAmount += Amount;
                GrandTotalVAT += VATAmount;
                RecordCount += 1;
            end;
        }

        // ── SUMMARY DATAITEM PATTERN ───────────────────────────────────────
        // To output a single summary row at the end (totals row):
        // Use an Integer dataitem that loops exactly ONCE.
        dataitem(Totals; Integer)
        {
            DataItemTableView = sorting(Number) where(Number = const(1));
            // This trick makes the Integer dataitem run exactly once.
            // 'Number' is the only field in the Integer virtual table.
            // Filtering to Number = 1 means: process exactly one "record".

            column(TotalAmount; GrandTotalAmount) { }
            column(TotalVAT; GrandTotalVAT) { }
            column(TotalRecords; RecordCount) { }
            // These columns output the grand total values that were
            // accumulated while processing SalesInvHeader.
        }
    }

    var
        GrandTotalAmount: Decimal;
        GrandTotalVAT: Decimal;
        VATAmount: Decimal;
        RecordCount: Integer;
}
```

### 15.2 Grouping with Subtotals

```al
// Scenario: Sales by Customer — subtotal per customer, grand total at end
report 50301 "Sales by Customer Subtotals"
{
    dataset
    {
        dataitem(Customer; Customer)
        {
            RequestFilterFields = "No.", "Customer Posting Group";

            column(CustomerNo; "No.") { }
            column(CustomerName; Name) { }
            column(CustomerSubtotal; CustomerSubtotal) { }
            column(CustomerInvoiceCount; CustomerInvoiceCount) { }

            dataitem(SalesInvHeader; "Sales Invoice Header")
            {
                DataItemLink = "Sell-to Customer No." = field("No.");
                DataItemLinkReference = Customer;
                DataItemTableView = where("Document Type" = const(Invoice));

                column(InvoiceNo; "No.") { }
                column(PostingDate; "Posting Date") { }
                column(InvoiceAmount; Amount) { }

                trigger OnPreDataItem()
                begin
                    // Reset per-customer accumulators before each customer's invoices
                    CustomerSubtotal := 0;
                    CustomerInvoiceCount := 0;
                end;

                trigger OnAfterGetRecord()
                begin
                    CustomerSubtotal += Amount;
                    CustomerInvoiceCount += 1;
                    GrandTotal += Amount;
                end;
            }

            trigger OnAfterGetRecord()
            begin
                // At this point, all invoices for THIS customer have been processed.
                // CustomerSubtotal and CustomerInvoiceCount are ready.
                // The RDLC can display these as a subtotal row after the customer's lines.
                GrandCustomerCount += 1;
            end;
        }

        dataitem(GrandTotalLine; Integer)
        {
            DataItemTableView = sorting(Number) where(Number = const(1));
            column(GrandTotalAmount; GrandTotal) { }
            column(GrandTotalCustomers; GrandCustomerCount) { }
        }
    }

    var
        CustomerSubtotal: Decimal;
        CustomerInvoiceCount: Integer;
        GrandTotal: Decimal;
        GrandCustomerCount: Integer;
}
```

### 15.3 Using a Temporary Table for Complex Data

```al
report 50302 "Aged Accounts Receivable"
{
    dataset
    {
        dataitem(TempAgingLine; "Aging Line Buffer")
        // This is a TEMPORARY table — defined as a custom table with Temporary record
        {
            Temporary = true;
            // BC won't query the database for this dataitem.
            // You fill TempAgingLine with data in OnPreDataItem or OnInitReport.

            column(CustomerNo; "Customer No.") { }
            column(CustomerName; "Customer Name") { }
            column(Current; "Current Amount") { }
            column(Period1; "Period 1 Amount") { }
            column(Period2; "Period 2 Amount") { }
            column(Period3; "Period 3 Amount") { }
            column(TotalOutstanding; "Total Outstanding") { }

            trigger OnPreDataItem()
            begin
                // Populate the temporary table with calculated aging data.
                // This is where all the complex business logic goes.
                BuildAgingData();
                // After this, TempAgingLine contains all rows.
                // BC then iterates them just like a real table.
            end;
        }
    }

    local procedure BuildAgingData()
    var
        CustLedgerEntry: Record "Cust. Ledger Entry";
        AgingLine: Record "Aging Line Buffer";
    begin
        CustLedgerEntry.SetRange(Open, true);
        CustLedgerEntry.SetRange("Due Date", 0D, WorkDate());

        if CustLedgerEntry.FindSet() then
            repeat
                // Complex aging calculation logic here
                // Build AgingLine records and insert into TempAgingLine
                AgingLine.Init();
                AgingLine."Customer No." := CustLedgerEntry."Customer No.";
                // ... more fields ...
                if not TempAgingLine.Get(AgingLine."Customer No.") then begin
                    TempAgingLine := AgingLine;
                    TempAgingLine.Insert();
                end else begin
                    // Accumulate into existing row
                    TempAgingLine."Total Outstanding" += CustLedgerEntry."Remaining Amount";
                    TempAgingLine.Modify();
                end;
            until CustLedgerEntry.Next() = 0;
    end;

    var
        TempAgingLine: Record "Aging Line Buffer" temporary;
        // The 'temporary' keyword makes this an in-memory record variable.
}
```

---

## 16. Scheduling Reports via Job Queue

```al
codeunit 50400 "Schedule Report Helper"
{
    procedure ScheduleWeeklyReport()
    var
        JobQueueEntry: Record "Job Queue Entry";
    begin
        JobQueueEntry.Init();

        // Specify what to run
        JobQueueEntry."Object Type to Run" := JobQueueEntry."Object Type to Run"::Report;
        JobQueueEntry."Object ID to Run" := Report::"Update Customer Credit Limit";
        // For ProcessingOnly reports, the report ID points directly to the report.

        // Schedule: Run every Monday at 2 AM
        JobQueueEntry."Run on Mondays" := true;
        JobQueueEntry."Run on Tuesdays" := false;
        // ... set other days as needed ...
        JobQueueEntry."Starting Time" := 020000T; // 02:00:00

        // Optional: recurring
        JobQueueEntry."Recurring Job" := true;

        // Description shown in Job Queue Entries page
        JobQueueEntry.Description := 'Weekly Customer Credit Limit Update';

        JobQueueEntry."Maximum No. of Attempts to Run" := 3;
        // Retry up to 3 times if it fails.

        // Insert and enqueue
        JobQueueEntry.Insert(true);
        CODEUNIT.Run(CODEUNIT::"Job Queue - Enqueue", JobQueueEntry);
        // Enqueue makes BC aware of this job. It will run at the scheduled time.

        Message('Report scheduled to run every Monday at 02:00 AM.');
    end;

    procedure ScheduleWithParameters(CustomerGroup: Code[10])
    var
        JobQueueEntry: Record "Job Queue Entry";
        RequestPageXml: Text;
    begin
        // Build XML parameters to pre-set the report's options/filters
        RequestPageXml := StrSubstNo(
            '<ReportParameters name="Update Customer Credit Limit" id="%1">' +
            '<DataItems>' +
            '<DataItem name="Customer">VERSION(1) SORTING(Field1) WHERE(Field9=1(%2))</DataItem>' +
            '</DataItems>' +
            '</ReportParameters>',
            Report::"Update Customer Credit Limit",
            CustomerGroup);

        JobQueueEntry.Init();
        JobQueueEntry."Object Type to Run" := JobQueueEntry."Object Type to Run"::Report;
        JobQueueEntry."Object ID to Run" := Report::"Update Customer Credit Limit";
        JobQueueEntry."Report Request Page Options" := true;
        JobQueueEntry.SetXmlContent(RequestPageXml);
        // Pre-set the request page options so the job runs with specific parameters.

        JobQueueEntry.Description := StrSubstNo('Credit Limit Update — Group %1', CustomerGroup);
        JobQueueEntry.Insert(true);
        CODEUNIT.Run(CODEUNIT::"Job Queue - Enqueue", JobQueueEntry);
    end;
}
```

---

## 17. Using a Query as DataItem Source

### 17.1 Why Use a Query

A Query object lets you pre-join multiple tables and aggregate data in SQL — much more efficient than doing it in report triggers. Use queries when:
- You need multi-table JOINs.
- You need GROUP BY aggregations (SUM, COUNT, AVG).
- You want to avoid writing complex AL in `OnAfterGetRecord`.

### 17.2 Full Example

```al
// Step 1: Define the Query object
query 50400 "Customer Sales by Month"
{
    Caption = 'Customer Sales by Month';
    QueryType = Normal;
    // TopNumberOfRows = 100; // Optional: LIMIT clause

    elements
    {
        dataitem(SalesInvHeader; "Sales Invoice Header")
        {
            // Group by these fields
            column(CustomerNo; "Sell-to Customer No.") { }
            column(PostingMonth; "Posting Date")
            {
                Method = Month;
                // Extract just the month component for grouping
            }
            column(PostingYear; "Posting Date")
            {
                Method = Year;
            }

            dataitem(SalesInvLine; "Sales Invoice Line")
            {
                DataItemLink = "Document No." = SalesInvHeader."No.";
                // This is a JOIN (INNER by default).
                // DataItemLinkType = Inner; // or Outer for LEFT JOIN

                // Aggregated columns
                column(TotalAmount; Amount)
                {
                    Method = Sum;
                    // SUM(Amount) per group
                }
                column(LineCount; "Line No.")
                {
                    Method = Count;
                    // COUNT(Line No.) per group
                }

                // Filter within the query (equivalent to WHERE in SQL)
                filter(TypeFilter; Type)
                {
                }
                // Usage: MyQuery.SetFilter(TypeFilter, '<> %1', "Sales Invoice Line".Type::" ");
            }
        }
    }
}

// Step 2: Use the Query as a DataItem source in the Report
report 50401 "Customer Sales Summary Report"
{
    Caption = 'Customer Sales Summary';
    UsageCategory = ReportsAndAnalysis;
    ApplicationArea = All;

    dataset
    {
        dataitem(SalesQuery; "Customer Sales by Month")
        // Reference the Query object name as the "table".
        // BC executes the query (which runs the SQL JOIN + GROUP BY).
        {
            // You cannot use DataItemLink here — the query itself defines the joins.
            // You CAN use RequestFilterFields on query columns.
            RequestFilterFields = CustomerNo, PostingYear;

            column(CustNo; CustomerNo) { }
            column(SalesMonth; PostingMonth) { }
            column(SalesYear; PostingYear) { }
            column(MonthlyTotal; TotalAmount) { }
            column(InvoiceLineCount; LineCount) { }

            trigger OnPreDataItem()
            begin
                // You can filter query columns programmatically too:
                SetFilter(PostingYear, '%1', Date2DMY(WorkDate(), 3));
                // Only show current year data.
            end;

            trigger OnAfterGetRecord()
            begin
                GrandTotal += TotalAmount;
            end;
        }
    }

    var
        GrandTotal: Decimal;
}
```

---

## 18. Report Limits Reference

| Limit | Default | Override |
|---|---|---|
| Maximum dataset rows | 1,000,000 | `MaximumDataSetSize` property |
| Max document output size | 1 GB | Cannot override |
| Request page timeout | 10 minutes | Cannot override |
| Report execution timeout (SaaS) | 30 minutes | Cannot override |
| Report execution timeout (on-prem) | 6 hours | Cannot override |
| Word/Excel layout file size | 50 MB | Cannot override |
| Number of layouts per report | Unlimited | — |
| Nested dataitem levels | No hard limit (practical: 3-4) | — |

```al
report 50500 "Large Dataset Report"
{
    MaximumDataSetSize = 5000000;
    // Override the default 1M row limit to 5M.
    // WARNING: Large datasets cause memory pressure and slow rendering.
    // Better approach: add more specific filters to reduce rows.

    dataset { ... }
}
```

---

## 19. Full Real-World Examples (Annotated)

### Example A — Posted Sales Invoice (Complete Document Report)

```al
report 50600 "My Posted Sales Invoice"
{
    Caption = 'Sales Invoice';
    UsageCategory = Documents;
    // UsageCategory = Documents → appears under Documents in Tell Me.
    // Most printed business documents use this category.

    ApplicationArea = All;

    DefaultRenderingLayout = WordLayout;
    // If user doesn't pick a layout, Word is used by default.

    WordMergeDataItem = SalesInvHeader;
    // Required: Word layouts need to know which dataitem is the "root" merge source.

    dataset
    {
        dataitem(SalesInvHeader; "Sales Invoice Header")
        // "Sales Invoice Header" is the POSTED invoice table (not "Sales Header").
        // Posted invoices cannot be deleted, so this is safe to report on.
        {
            RequestFilterFields = "No.", "Sell-to Customer No.", "Posting Date";
            // Users can filter which invoices to print.

            // ── HEADER COLUMNS ──────────────────────────────────────────────
            column(No; "No.")                               { IncludeCaption = true; }
            column(PostingDate; "Posting Date")             { IncludeCaption = true; }
            column(SellToCustomerNo; "Sell-to Customer No.") { }
            column(SellToCustomerName; "Sell-to Customer Name") { }
            column(BillToAddress; "Bill-to Address")        { }
            column(BillToAddress2; "Bill-to Address 2")     { }
            column(BillToCity; "Bill-to City")              { }
            column(BillToPostCode; "Bill-to Post Code")     { }
            column(BillToCountry; "Bill-to Country/Region Code") { }
            column(PaymentTermsCode; "Payment Terms Code")  { }
            column(DueDate; "Due Date")                     { }
            column(CurrencyCode; CurrencyCodeText)          { }
            // Calculated: uses a variable so we can show 'LCY' when code is blank.

            column(Amount; Amount)                          { }
            column(AmountInclVAT; "Amount Including VAT")  { }
            column(VATAmount; VATAmountDecimal)             { }
            // VAT amount = AmountInclVAT - Amount (calculated in OnAfterGetRecord)

            // ── COMPANY INFO COLUMNS ─────────────────────────────────────────
            // These come from the Company Information table, not the invoice.
            // They're loaded once in OnPreDataItem and stored in variables.
            column(CompanyName; CompanyName)                { }
            column(CompanyAddress; CompanyAddress)          { }
            column(CompanyCity; CompanyCity)                { }
            column(CompanyPhone; CompanyPhone)              { }
            column(CompanyVATRegNo; CompanyVATRegNo)        { }

            trigger OnPreDataItem()
            begin
                // Load company info ONCE before processing any invoice.
                // Do NOT put this in OnAfterGetRecord (would run for every record).
                CompanyInfo.Get();
                // Get() with no args loads the single Company Information record.
                CompanyName := CompanyInfo.Name;
                CompanyAddress := CompanyInfo.Address;
                CompanyCity := CompanyInfo.City;
                CompanyPhone := CompanyInfo."Phone No.";
                CompanyVATRegNo := CompanyInfo."VAT Registration No.";
            end;

            trigger OnAfterGetRecord()
            begin
                // Calculate derived values for this invoice record.

                // Show 'LCY' when no foreign currency
                if "Currency Code" = '' then
                    CurrencyCodeText := 'LCY'
                else
                    CurrencyCodeText := "Currency Code";

                // Calculate VAT amount (not stored directly in the header)
                VATAmountDecimal := "Amount Including VAT" - Amount;
            end;

            // ── LINES CHILD DATAITEM ─────────────────────────────────────────
            dataitem(SalesInvLine; "Sales Invoice Line")
            {
                DataItemLink = "Document No." = field("No.");
                // Links child lines to parent header via "Document No." = header's "No."

                DataItemLinkReference = SalesInvHeader;

                DataItemTableView = where(Type = filter(<> " "));
                // Exclude blank lines (comment/empty lines with Type = ' ').
                // Only show actual item/G/L account lines.

                column(LineNo; "Line No.")              { }
                column(ItemNo; "No.")                   { }
                column(ItemDescription; Description)    { }
                column(Quantity; Quantity)              { }
                column(UnitOfMeasure; "Unit of Measure Code") { }
                column(UnitPrice; "Unit Price")         { }
                column(LineDiscPct; "Line Discount %")  { }
                column(LineAmount; "Line Amount")       { }
                column(VATPct; "VAT %")                 { }
                column(LineType; LineTypeText)          { }
                // Display-friendly type name (Item, G/L Account, etc.)

                trigger OnAfterGetRecord()
                begin
                    // Convert the Type enum to readable text for the layout
                    case Type of
                        Type::Item:
                            LineTypeText := 'Item';
                        Type::"G/L Account":
                            LineTypeText := 'G/L Account';
                        Type::Resource:
                            LineTypeText := 'Resource';
                        Type::"Fixed Asset":
                            LineTypeText := 'Fixed Asset';
                        Type::"Charge (Item)":
                            LineTypeText := 'Item Charge';
                        else
                            LineTypeText := Format(Type);
                    end;
                end;
            }
        }
    }

    requestpage
    {
        SaveValues = true;
        // Remember last-used options per user.

        layout
        {
            area(content)
            {
                group(Options)
                {
                    Caption = 'Print Options';

                    field(ShowVATBreakdownField; ShowVATBreakdown)
                    {
                        ApplicationArea = All;
                        Caption = 'Show VAT Breakdown';
                        ToolTip = 'Show a separate VAT amount line for each line.';
                    }

                    field(ShowBankDetailsField; ShowBankDetails)
                    {
                        ApplicationArea = All;
                        Caption = 'Show Bank Details';
                        ToolTip = 'Include company bank account details at the bottom.';
                    }
                }
            }
        }
    }

    labels
    {
        // Document labels — all translatable
        InvoiceLbl          = 'SALES INVOICE';
        InvoiceNoLbl        = 'Invoice No.';
        InvoiceDateLbl      = 'Invoice Date';
        DueDateLbl          = 'Due Date';
        CustomerNoLbl       = 'Customer No.';
        BillToLbl           = 'Bill To:';
        PaymentTermsLbl     = 'Payment Terms';

        // Line table headers
        ItemNoLbl           = 'Item No.';
        DescriptionLbl      = 'Description';
        QuantityLbl         = 'Qty';
        UnitLbl             = 'Unit';
        UnitPriceLbl        = 'Unit Price';
        DiscountLbl         = 'Disc. %';
        AmountLbl           = 'Amount';

        // Totals
        SubtotalLbl         = 'Subtotal';
        VATLbl              = 'VAT';
        TotalLbl            = 'Total';
        CurrencyLbl         = 'Currency';

        // Footer
        PageLbl             = 'Page';
        OfLbl               = 'of';
        ThankYouLbl         = 'Thank you for your business!';
    }

    rendering
    {
        layout(WordLayout)
        {
            Type = Word;
            LayoutFile = 'src/Reports/Layouts/SalesInvoice.docx';
            Caption = 'Invoice (Word) — Modern';
        }
        layout(RDLCLayout)
        {
            Type = RDLC;
            LayoutFile = 'src/Reports/Layouts/SalesInvoice.rdlc';
            Caption = 'Invoice (Classic RDLC)';
        }
        layout(ExcelLayout)
        {
            Type = Excel;
            LayoutFile = 'src/Reports/Layouts/SalesInvoice.xlsx';
            Caption = 'Invoice Data (Excel)';
        }
    }

    // ── REPORT-LEVEL VARIABLES ───────────────────────────────────────────────
    var
        CompanyInfo: Record "Company Information";
        // Declared here so it's available across all triggers.

        // Company info variables (loaded once in OnPreDataItem)
        CompanyName: Text[100];
        CompanyAddress: Text[100];
        CompanyCity: Text[50];
        CompanyPhone: Text[30];
        CompanyVATRegNo: Text[20];

        // Calculated column variables (set in OnAfterGetRecord)
        CurrencyCodeText: Text[10];
        VATAmountDecimal: Decimal;
        LineTypeText: Text[30];

        // Request page option variables
        ShowVATBreakdown: Boolean;
        ShowBankDetails: Boolean;
}
```

### Example B — Email Invoice as PDF (Codeunit calling a report)

```al
codeunit 50601 "Invoice Email Sender"
{
    procedure EmailPostedInvoice(var SalesInvHeader: Record "Sales Invoice Header")
    var
        TempBlob: Codeunit "Temp Blob";
        EmailMessage: Codeunit "Email Message";
        Email: Codeunit Email;
        OutStr: OutStream;
        InStr: InStream;
        FileName: Text;
        RecipientEmail: Text;
    begin
        // ── Validate email address ───────────────────────────────────────────
        RecipientEmail := SalesInvHeader."Sell-to E-Mail";
        if RecipientEmail = '' then
            Error('Customer %1 does not have an email address.', SalesInvHeader."Sell-to Customer No.");

        // ── Render the invoice as PDF ────────────────────────────────────────
        SalesInvHeader.SetRecFilter();
        // SetRecFilter() creates a filter on the primary key fields.
        // This ensures only THIS invoice is rendered, not all invoices.

        TempBlob.CreateOutStream(OutStr);
        // OutStream is the write channel into TempBlob's in-memory storage.

        REPORT.SaveAsPdf(Report::"My Posted Sales Invoice", OutStr, SalesInvHeader);
        // Renders the report to PDF, writes bytes into OutStr → TempBlob.
        // Uses the DefaultRenderingLayout. If that's Word, it renders as PDF from Word.

        // ── Prepare the PDF for attachment ───────────────────────────────────
        FileName := StrSubstNo('Invoice_%1.pdf', SalesInvHeader."No.");
        TempBlob.CreateInStream(InStr);
        // Switch TempBlob to read mode. We now read the PDF bytes.

        // ── Build and send the email ─────────────────────────────────────────
        EmailMessage.Create(
            RecipientEmail,
            // To:
            StrSubstNo('Invoice %1 from %2', SalesInvHeader."No.", CompanyName()),
            // Subject:
            StrSubstNo('Dear Customer,\n\nPlease find attached invoice %1.\n\nKind regards,\n%2',
                       SalesInvHeader."No.", CompanyName()),
            // Body: (plain text)
            true
            // IsBodyHtml: false = plain text. true = HTML body.
        );

        EmailMessage.AddAttachment(FileName, 'application/pdf', InStr);
        // Attach the PDF. MIME type 'application/pdf' is standard for PDFs.

        Email.Send(EmailMessage, Enum::"Email Scenario"::Default);
        // Send using the Default email scenario's SMTP/Exchange configuration.
        // Other scenarios: Sales, Purchases, etc. (configured in BC Email Scenarios).

        Message('Invoice %1 emailed to %2.', SalesInvHeader."No.", RecipientEmail);
    end;

    local procedure CompanyName(): Text[100]
    var
        CompanyInfo: Record "Company Information";
    begin
        CompanyInfo.Get();
        exit(CompanyInfo.Name);
    end;
}
```

### Example C — Processing-Only Batch with Detailed Logging

```al
report 50602 "Batch Update Item Unit Cost"
{
    Caption = 'Batch Update Item Unit Cost';
    UsageCategory = Administration;
    ApplicationArea = All;
    ProcessingOnly = true;
    // No layout = no output. Just code that modifies records.

    dataset
    {
        dataitem(Item; Item)
        {
            RequestFilterFields = "No.", "Item Category Code", "Vendor No.";
            DataItemTableView = where(Type = const(Inventory), Blocked = const(false));
            // Only process inventory-type, non-blocked items.
            // Users can further narrow by item number, category, or vendor.

            trigger OnAfterGetRecord()
            var
                ItemCopy: Record Item;
                NewCost: Decimal;
            begin
                // Calculate new unit cost based on last direct cost
                Item.CalcFields("Last Direct Cost");
                // CalcFields() must be called manually when AutoCalcField = false
                // OR when we need the value for logic (not just display).

                NewCost := Item."Last Direct Cost";

                if NewCost = 0 then begin
                    LogError(Item."No.", 'Last Direct Cost is zero — skipped');
                    ZeroCount += 1;
                    CurrReport.Skip(); // Don't count this as processed
                end;

                if Abs(NewCost - Item."Unit Cost") < 0.01 then begin
                    SkippedCount += 1;
                    CurrReport.Skip(); // No meaningful change — skip
                end;

                // Apply the new cost
                ItemCopy := Item;
                // Copy the record to avoid issues with the dataitem record variable.
                ItemCopy."Unit Cost" := NewCost;
                ItemCopy.Modify(true);
                // Modify(true) runs validation. Use Modify(false) to bypass triggers.

                UpdatedCount += 1;

                // Log success
                LogSuccess(Item."No.", Item."Unit Cost", NewCost);
            end;
        }
    }

    requestpage
    {
        SaveValues = true;
        layout
        {
            area(content)
            {
                group(Options)
                {
                    Caption = 'Batch Options';

                    field(MaxChangePctField; MaxChangePct)
                    {
                        ApplicationArea = All;
                        Caption = 'Max Change % Allowed';
                        ToolTip = 'Skip items where the cost change exceeds this percentage.';
                        MinValue = 0;
                        MaxValue = 100;
                    }

                    field(SimulateModeField; SimulateMode)
                    {
                        ApplicationArea = All;
                        Caption = 'Simulate Only (no changes)';
                        ToolTip = 'Run without making any actual changes — preview what would happen.';
                    }
                }
            }
        }
    }

    trigger OnPreReport()
    begin
        if SimulateMode then
            Message('SIMULATION MODE: No records will be modified.');
    end;

    trigger OnPostReport()
    begin
        Message('Batch complete.\n\nUpdated: %1\nSkipped (no change): %2\nSkipped (zero cost): %3',
                UpdatedCount, SkippedCount, ZeroCount);
    end;

    local procedure LogSuccess(ItemNo: Code[20]; OldCost: Decimal; NewCost: Decimal)
    begin
        // In a real report: insert into a log table or write to a temp buffer
        // that gets saved or displayed to the user.
    end;

    local procedure LogError(ItemNo: Code[20]; ErrorMsg: Text)
    begin
        // Log errors for reporting to the user at the end.
    end;

    var
        MaxChangePct: Decimal;
        SimulateMode: Boolean;
        UpdatedCount: Integer;
        SkippedCount: Integer;
        ZeroCount: Integer;
}
```

### Example D — Report Extension with Custom Layout

```al
reportextension 50700 "Customer List + Turnover" extends "Customer - List"
// Extends Microsoft's standard Customer - List report.
// Adds Sales (LCY) and Profit (LCY) columns + a minimum sales filter.
{
    dataset
    {
        add(Customer)
        // 'Customer' is the dataitem name in the base "Customer - List" report.
        // To find this name: search docs or use Go to Definition in VS Code.
        {
            column(SalesLCY; "Sales (LCY)")
            // "Sales (LCY)" is a FlowField on the Customer table.
            // It automatically totals sales for this customer.
            // AutoCalcField = true by default → BC calls CalcFields() automatically.
            { }

            column(ProfitLCY; "Profit (LCY)") { }

            column(BalanceLCY; "Balance (LCY)") { }
            // Current open balance — also a FlowField.

            column(ProfitPct; ProfitPctDecimal) { }
            // Calculated column — profit as percentage of sales.
        }

        modify(Customer)
        {
            trigger OnAfterGetRecord()
            begin
                // Calculate profit percentage
                if "Sales (LCY)" <> 0 then
                    ProfitPctDecimal := Round("Profit (LCY)" / "Sales (LCY)" * 100, 0.01)
                else
                    ProfitPctDecimal := 0;

                // Skip customers below minimum sales threshold
                if MinSales > 0 then
                    if "Sales (LCY)" < MinSales then
                        CurrReport.Skip();
            end;
        }
    }

    requestpage
    {
        layout
        {
            addlast(content)
            // 'content' = the main area name. addlast adds at the bottom.
            {
                group(TurnoverOptions)
                {
                    Caption = 'Turnover Filter';

                    field(MinSalesField; MinSales)
                    {
                        ApplicationArea = All;
                        Caption = 'Minimum Sales (LCY)';
                        ToolTip = 'Only show customers with at least this total sales amount.';
                        MinValue = 0;
                    }
                }
            }
        }
    }

    labels
    {
        SalesLCYLbl         = 'Sales (LCY)';
        ProfitLCYLbl        = 'Profit (LCY)';
        BalanceLCYLbl       = 'Balance (LCY)';
        ProfitPctLbl        = 'Profit %';
    }

    var
        MinSales: Decimal;
        ProfitPctDecimal: Decimal;
}
```

---

## Quick Reference Cards

### Report Method Cheat Sheet

| Method | Shows Request Page | Output | Returns |
|---|---|---|---|
| `REPORT.Run(Id)` | Yes | Printer/Preview | — |
| `REPORT.RunModal(Id)` | Yes | Printer/Preview | `Boolean` (true = confirmed) |
| `REPORT.Print(Id, false)` | No | Printer (silent) | — |
| `REPORT.SaveAsPdf(Id, Stream)` | No | PDF stream | — |
| `REPORT.SaveAsWord(Id, Stream)` | No | DOCX stream | — |
| `REPORT.SaveAsExcel(Id, Stream)` | No | XLSX stream | — |
| `REPORT.SaveAsHtml(Id, Stream)` | No | HTML stream | — |
| `REPORT.Execute(Id, Xml)` | No | None (code only) | — |
| `REPORT.RunRequestPage(Id)` | Yes (page only) | None | `Text` XML |

### CurrReport Cheat Sheet

| Call | Effect | Where to Use |
|---|---|---|
| `CurrReport.Skip()` | Skip current record from XML output | `OnAfterGetRecord` |
| `CurrReport.Break()` | Stop current dataitem entirely | Any dataitem trigger |
| `CurrReport.Quit()` | Abort entire report | `OnPreReport`, `OnPreDataItem` |
| `CurrReport.Preview` | `true` if preview mode | Any trigger |
| `CurrReport.NewPage()` | Force page break (RDLC only) | `OnAfterGetRecord` |
| `CurrReport.Language` | Current language code | Any trigger |

### DataItem Filter Layers

| Layer | Where | User-Overridable? |
|---|---|---|
| `DataItemTableView = where(...)` | Design time property | No |
| `SetRange`/`SetFilter` in `OnPreDataItem` | Runtime code | No |
| `RequestFilterFields` (user input) | Request page | Yes |
| Pre-filtered `Record` in `REPORT.Run()` | Caller code | Yes (shown on req. page) |

---

## References

- [Report Object](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-object)
- [Report Extension Object](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-ext-object)
- [Report Triggers](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-triggers)
- [Report Layouts Overview](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-layouts)
- [RDLC Layouts](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-rdlc-layout)
- [Word Layouts](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-word-layout)
- [Excel Layouts](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-excel-layout)
- [REPORT.SaveAsPdf](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/methods-auto/report/report-saveaspdf-method)
- [REPORT.RunRequestPage](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/methods-auto/report/report-runrequestpage-method)
- [Job Queue](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-job-queue)
