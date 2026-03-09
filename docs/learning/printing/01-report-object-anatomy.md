# Report Object Anatomy — Deep Dive
> **Difficulty:** Beginner → Advanced | **Version:** All BC Versions | **Platform:** Both

---

## Overview

A `report` object in AL is a structured pipeline that:
1. **Queries data** from one or more BC tables (the **dataset**)
2. **Passes that data** to a visual layout (RDLC, Word, or Excel)
3. **Renders output** as PDF, print, Word, Excel, or HTML

Understanding the full anatomy of a report object is essential before you can build anything beyond the trivial.

---

## The Five Sections of a Report Object

```
report 50100 "My Report"
│
├── [Properties]          ← Caption, UsageCategory, DefaultRenderingLayout, etc.
│
├── dataset               ← Data definition: what tables, what columns, what filters
│   └── dataitem(...)     ← One per table; can nest for parent-child relationships
│       └── column(...)   ← Fields/expressions exposed to the layout
│
├── requestpage           ← Optional UI shown before the report runs (filters + options)
│
├── rendering             ← Links to .rdlc and .docx layout files
│
└── labels                ← Static translated text used in layout expressions
```

---

## Full Report Object Template

```al
report 50100 "Sales Invoice Deep Dive"
{
    // ─── PROPERTIES ──────────────────────────────────────────────────

    Caption = 'Sales Invoice';
    UsageCategory = ReportsAndAnalysis;          // makes report visible in Tell Me
    ApplicationArea = All;
    DefaultRenderingLayout = RDLCLayout;         // which layout opens by default
    PreviewMode = PrintLayout;                   // how it looks in preview
    WordMergeDataItem = SalesInvoiceHeader;      // root dataitem for Word merge
    EnableExternalImages = false;                // allow external image URLs in RDLC
    EnableHyperlinks = false;
    EnableExternalLinks = false;
    MaximumDataSetSize = 1000000;               // default dataset row limit

    // ─── DATASET ─────────────────────────────────────────────────────

    dataset
    {
        // Each dataitem maps to one BC table
        dataitem(SalesInvoiceHeader; "Sales Invoice Header")
        {
            // DataItemTableView: apply a permanent filter (cannot be overridden by user)
            DataItemTableView = where("Document Type" = const(Invoice));

            // RequestFilterFields: fields shown as filters on the request page
            RequestFilterFields = "No.", "Sell-to Customer No.", "Posting Date";

            // RequestFilterHeading: label above the filter section
            RequestFilterHeading = 'Sales Invoice Filters';

            // PrintOnlyIfDetail: skip this header row if there are no child rows
            PrintOnlyIfDetail = true;

            // UseTemporary: use a temporary copy of the table for this dataitem
            // UseTemporary = true;   ← uncomment if you need to pre-process data

            // ─── COLUMNS ─────────────────────────────────────────────

            // Simple field column
            column(InvoiceNo; "No.")
            {
                IncludeCaption = false;    // whether to include the field caption as a column
            }

            // Column with a calculated expression
            column(PostingDateFormatted; Format("Posting Date", 0, '<Day,2>/<Month,2>/<Year4>'))
            {
                IncludeCaption = false;
            }

            // Column calling a local procedure
            column(CustomerAddressBlock; FormatAddress(SalesInvoiceHeader))
            {
                IncludeCaption = false;
            }

            // Column from a related table (loaded in trigger)
            column(CustomerVATNo; CustomerVATNo)
            {
                IncludeCaption = false;
            }

            // Column with caption (generates a separate _Caption column for RDLC)
            column(InvoiceNoWithCaption; "No.")
            {
                IncludeCaption = true;     // RDLC gets both InvoiceNoWithCaption
                                           // AND InvoiceNoWithCaption_Caption
            }

            // Boolean column
            column(IsCreditMemo; "Document Type" = "Document Type"::"Credit Memo")
            {
                IncludeCaption = false;
            }

            // ─── TRIGGERS ────────────────────────────────────────────

            trigger OnPreDataItem()
            var
                CompanyInformation: Record "Company Information";
            begin
                // Runs ONCE before iterating any records in this dataitem
                // Ideal for: loading lookup data, resetting accumulators

                CompanyInformation.Get();
                CompanyName := CompanyInformation.Name;
                CompanyAddress := CompanyInformation.Address + ' ' + CompanyInformation.City;
                CompanyVATNo := CompanyInformation."VAT Registration No.";

                TotalInvoiced := 0;
                InvoiceCount := 0;
            end;

            trigger OnAfterGetRecord()
            var
                Customer: Record Customer;
            begin
                // Runs for EACH record that passes the filter
                // Ideal for: per-record calculations, loading related data, skipping records

                // Load data from related table
                if Customer.Get("Sell-to Customer No.") then
                    CustomerVATNo := Customer."VAT Registration No."
                else
                    CustomerVATNo := '';

                // Accumulate totals
                TotalInvoiced += "Amount Including VAT";
                InvoiceCount += 1;

                // Conditionally skip a record
                if "Amount Including VAT" = 0 then
                    CurrReport.Skip();   // exclude this record from output
            end;

            trigger OnPostDataItem()
            begin
                // Runs ONCE after all records in this dataitem are processed
                // Ideal for: final totals, cleanup
                // Variables set here are accessible in the layout footer
            end;

            // ─── NESTED DATAITEM ──────────────────────────────────────

            dataitem(SalesInvoiceLine; "Sales Invoice Line")
            {
                // DataItemLink: how this child connects to its parent
                // Parent field = child field  (like a JOIN in SQL)
                DataItemLink =
                    "Document No." = field("No."),
                    "Document Type" = field("Document Type");

                // Sort child records
                DataItemTableView =
                    sorting("Document No.", "Line No.")
                    where(Type = filter(<> " "));  // skip blank/comment lines

                column(LineNo; "Line No.") { }
                column(LineType; Format(Type)) { }
                column(ItemNo; "No.") { }
                column(Description; Description) { }
                column(Quantity; Quantity) { }
                column(UnitOfMeasure; "Unit of Measure Code") { }
                column(UnitPrice; "Unit Price") { }
                column(LineDiscountPct; "Line Discount %") { }
                column(LineAmount; "Line Amount") { }
                column(VATPct; "VAT %") { }
                column(AmountInclVAT; "Amount Including VAT") { }

                trigger OnAfterGetRecord()
                begin
                    LineCount += 1;

                    // Skip lines with zero quantity
                    if Quantity = 0 then
                        CurrReport.Skip();
                end;
            }
        }
    }

    // ─── REQUEST PAGE ─────────────────────────────────────────────────

    requestpage
    {
        SaveValues = true;    // remember user's last selections

        layout
        {
            area(Content)
            {
                group(Options)
                {
                    Caption = 'Print Options';

                    field(ShowLineDetails; ShowLineDetails)
                    {
                        ApplicationArea = All;
                        Caption = 'Show Line Details';
                        ToolTip = 'When enabled, prints additional detail for each invoice line.';
                    }

                    field(ShowVATSummary; ShowVATSummary)
                    {
                        ApplicationArea = All;
                        Caption = 'Show VAT Summary';
                        ToolTip = 'When enabled, prints a VAT breakdown by rate at the bottom.';
                    }

                    field(LogoPositionOnDocuments; LogoPosition)
                    {
                        ApplicationArea = All;
                        Caption = 'Logo Position';
                        OptionCaption = 'No Logo,Left,Center,Right';
                        ToolTip = 'Specifies where the company logo is printed.';
                    }
                }
            }
        }

        trigger OnOpenPage()
        begin
            // Pre-populate defaults when request page opens
            ShowVATSummary := true;
            LogoPosition := LogoPosition::Left;
        end;
    }

    // ─── RENDERING ────────────────────────────────────────────────────

    rendering
    {
        layout(RDLCLayout)
        {
            Type = RDLC;
            LayoutFile = 'Reports/SalesInvoiceDeepDive.rdlc';
            Caption = 'Standard Invoice (RDLC)';
            Summary = 'Standard printed invoice layout using RDLC.';
        }
        layout(WordLayout)
        {
            Type = Word;
            LayoutFile = 'Reports/SalesInvoiceDeepDive.docx';
            Caption = 'Branded Invoice (Word)';
            Summary = 'Branded invoice layout using Microsoft Word.';
        }
        layout(ExcelLayout)
        {
            Type = Excel;
            LayoutFile = 'Reports/SalesInvoiceDeepDive.xlsx';
            Caption = 'Invoice Data (Excel)';
        }
    }

    // ─── LABELS ───────────────────────────────────────────────────────
    // Labels are static text strings used in layout expressions.
    // They are automatically translated when .xlf files are added.

    labels
    {
        ReportTitle = 'SALES INVOICE';
        InvoiceNoLbl = 'Invoice No.';
        InvoiceDateLbl = 'Invoice Date';
        DueDateLbl = 'Due Date';
        CustomerNoLbl = 'Customer No.';
        DescriptionLbl = 'Description';
        QuantityLbl = 'Qty.';
        UnitPriceLbl = 'Unit Price';
        DiscountLbl = 'Discount';
        AmountLbl = 'Amount';
        SubtotalLbl = 'Subtotal';
        VATLbl = 'VAT';
        TotalAmountLbl = 'TOTAL';
        PageLbl = 'Page';
        PageOfLbl = 'of';
        BankDetailsLbl = 'Bank Details';
        PaymentTermsLbl = 'Payment Terms';
        ThanksLbl = 'Thank you for your business!';
    }

    // ─── VARIABLES ────────────────────────────────────────────────────

    var
        // Company info (loaded in OnPreDataItem)
        CompanyName: Text;
        CompanyAddress: Text;
        CompanyVATNo: Text;

        // Per-record data (set in OnAfterGetRecord)
        CustomerVATNo: Text;

        // Accumulators
        TotalInvoiced: Decimal;
        InvoiceCount: Integer;
        LineCount: Integer;

        // Request page options
        ShowLineDetails: Boolean;
        ShowVATSummary: Boolean;
        LogoPosition: Option "No Logo","Left","Center","Right";

    // ─── LOCAL PROCEDURES ─────────────────────────────────────────────

    local procedure FormatAddress(InvHeader: Record "Sales Invoice Header"): Text
    var
        Lines: List of [Text];
        Builder: TextBuilder;
        Line: Text;
    begin
        if InvHeader."Sell-to Customer Name" <> '' then
            Lines.Add(InvHeader."Sell-to Customer Name");
        if InvHeader."Sell-to Address" <> '' then
            Lines.Add(InvHeader."Sell-to Address");
        if InvHeader."Sell-to Address 2" <> '' then
            Lines.Add(InvHeader."Sell-to Address 2");

        Line := '';
        if InvHeader."Sell-to Post Code" <> '' then
            Line += InvHeader."Sell-to Post Code" + ' ';
        if InvHeader."Sell-to City" <> '' then
            Line += InvHeader."Sell-to City";
        if Line <> '' then
            Lines.Add(Line);

        if InvHeader."Sell-to Country/Region Code" <> '' then
            Lines.Add(InvHeader."Sell-to Country/Region Code");

        foreach Line in Lines do begin
            if Builder.Length > 0 then Builder.AppendLine();
            Builder.Append(Line);
        end;
        exit(Builder.ToText());
    end;
}
```

---

## Dataset Design Principles

### Rule 1 — One DataItem Per Table
Each `dataitem` maps to exactly one table. If you need data from multiple tables at the same level, use triggers to load them into variables.

```al
// WRONG: You cannot reference two tables at the same level without nesting
dataitem(Customer; Customer) { }
dataitem(Vendor; Vendor) { }   // This is TWO separate, independent loops

// RIGHT: If you need Customer data inside a Sales Invoice report,
// load it in the OnAfterGetRecord trigger of SalesInvoiceHeader
trigger OnAfterGetRecord()
var
    Customer: Record Customer;
begin
    Customer.SetLoadFields("VAT Registration No.", "E-Mail");
    if Customer.Get("Sell-to Customer No.") then
        CustomerVATNo := Customer."VAT Registration No.";
end;
```

### Rule 2 — DataItemLink = SQL JOIN
The `DataItemLink` on a nested dataitem is equivalent to a SQL `INNER JOIN ON`:

```al
dataitem(SalesInvoiceLine; "Sales Invoice Line")
{
    DataItemLink =
        "Document No." = field("No."),        // SalesInvoiceLine."Document No." = SalesInvoiceHeader."No."
        "Document Type" = field("Document Type");
}
// SQL equivalent:
// SELECT * FROM "Sales Invoice Line" l
// INNER JOIN "Sales Invoice Header" h ON l."Document No." = h."No."
// AND l."Document Type" = h."Document Type"
```

### Rule 3 — Column Names Are Case-Sensitive in RDLC
RDLC layout references column names **exactly as typed** in AL. Use camelCase with no spaces:

```al
// GOOD — RDLC expression: =Fields!invoiceNo.Value
column(invoiceNo; "No.") { }

// BAD — RDLC breaks with spaces
column(Invoice No; "No.") { }    // Not valid AL anyway

// BAD — inconsistent casing causes RDLC mapping issues
// AL: column(InvoiceNo; ...)
// RDLC: =Fields!invoiceno.Value  ← wrong — must match exactly
```

### Rule 4 — CurrReport Methods

| Method | Purpose |
|---|---|
| `CurrReport.Skip()` | Skip the current record (exclude from output) |
| `CurrReport.Break()` | Stop iterating the current dataitem |
| `CurrReport.Quit()` | Stop the entire report immediately |
| `CurrReport.Preview` | `true` if running in preview mode |
| `CurrReport.UseRequestPage` | `true` if request page should be shown |
| `CurrReport.Language` | Current report language ID |
| `CurrReport.ObjectId(false)` | Returns the report object ID |

---

## Report Properties Reference

| Property | Values | Description |
|---|---|---|
| `Caption` | Text | Report name shown in UI |
| `UsageCategory` | `ReportsAndAnalysis`, `Administration`, `Documents`, `History`, `None` | Where report appears in Tell Me |
| `ApplicationArea` | `All`, `Basic`, `Suite`, etc. | Controls visibility by license |
| `DefaultRenderingLayout` | Layout name from `rendering` section | Which layout is selected by default |
| `PreviewMode` | `Normal`, `PrintLayout` | How the preview looks |
| `WordMergeDataItem` | DataItem name | Root data for Word layout merge |
| `EnableExternalImages` | `true`/`false` | Allow image URLs from web in RDLC |
| `MaximumDataSetSize` | Integer | Max rows in dataset (default 1,000,000) |
| `ProcessingOnly` | `true`/`false` | Report runs code but produces no output |
| `ShowPrintStatus` | `true`/`false` | Show "Printing..." dialog |
| `TransactionType` | `UpdateNoLocks`, `Update`, `Snapshot`, `Browse` | DB transaction isolation |
| `UseSystemPrinter` | `true`/`false` | Use system default printer |

---

## DataItem Properties Reference

| Property | Description |
|---|---|
| `DataItemTableView` | Permanent WHERE + ORDER BY (user cannot override) |
| `DataItemLink` | JOIN condition to parent dataitem |
| `DataItemLinkReference` | Which parent dataitem to link to (when not the immediate parent) |
| `RequestFilterFields` | Fields shown as filter controls on request page |
| `RequestFilterHeading` | Caption for the filter group on request page |
| `PrintOnlyIfDetail` | Skip header if no child records exist |
| `UseTemporary` | Work with an in-memory copy of the table |
| `MaxIteration` | Max number of records to process |
| `Indentation` | Visual indentation in dataset (cosmetic) |

---

## Column Properties Reference

| Property | Description |
|---|---|
| `IncludeCaption` | If `true`, generates an extra `_Caption` column with the field's translated caption |
| `AutoFormatType` | Auto-format as: `0`=None, `1`=Amount, `2`=UnitAmount, `10`=General |
| `AutoFormatExpression` | Expression to determine the format (e.g., currency code) |
| `DecimalPlaces` | Override decimal places for the column |

---

## Exercises

### Exercise 1 — Single DataItem Report
Build a report listing all open Purchase Orders with:
- Columns: `No.`, `Vendor Name`, `Order Date`, `Amount`, `Status`
- Request page filter on `Vendor No.` and `Order Date`
- A request page option: `Show Only Overdue` (boolean)
- In `OnAfterGetRecord`: skip orders that are not overdue when `ShowOnlyOverdue = true`

### Exercise 2 — Nested DataItem Report
Extend Exercise 1 to include order lines beneath each header:
- Add a nested `dataitem(PurchaseLine; "Purchase Line")`
- Link by `Document Type` and `Document No.`
- Show: Item No., Description, Quantity, Unit Cost, Line Amount
- Accumulate line totals per header in `OnAfterGetRecord`

### Exercise 3 — Column Expressions
Add the following calculated columns to any of your reports:
- A column that formats a date as `"January 15, 2024"` using `Format()`
- A column that returns `"OVERDUE"` if due date has passed, else `"ON TIME"`
- A column with the full vendor/customer address as a single block of text

---

## Further Reading

- [Report Object](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-object)
- [Report DataItem Properties](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/properties/devenv-dataitemlink-property)
- [CurrReport Methods](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/methods-auto/report/report-data-type)
- [Report Triggers](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-triggers)
