# Dataset Design Guide — Building Efficient Report Datasets
> **Difficulty:** Intermediate → Advanced | **Version:** All BC Versions | **Platform:** Both

---

## Overview

The dataset is the data contract between your AL code and your layout. A poorly designed dataset causes slow reports, missing data, layout mapping errors, and maintenance nightmares. This document covers everything about building correct, performant report datasets.

---

## Dataset Design Principles

### Principle 1 — Design the Output First, Then the Dataset

Before writing a single column, sketch the layout on paper:

```
What do I need to PRINT?
  ┌─────────────────────────────────┐
  │ Company Logo  │  Invoice No.    │
  │ Company Name  │  Invoice Date   │
  │ Company Addr  │  Due Date       │
  ├───────────────┴─────────────────┤
  │ Customer Name + Address block   │
  ├─────────────────────────────────┤
  │ Item | Desc | Qty | Price | Amt │  ← repeating lines
  ├─────────────────────────────────┤
  │ VAT 10%: base / vat / total     │  ← VAT summary
  │ VAT 20%: base / vat / total     │
  ├─────────────────────────────────┤
  │ Subtotal | VAT | GRAND TOTAL    │
  └─────────────────────────────────┘

What DATAITEMS do I need?
  → SalesInvoiceHeader      (one per invoice)
  → SalesInvoiceLine        (nested — many per header)
  → VATAmountLine           (nested — one per VAT rate)
```

### Principle 2 — One Column per Layout Field

Every piece of data that appears in the layout needs its own column. You cannot write expressions in the layout that access data not in the dataset.

```al
// WRONG: trying to use a related table's field directly in RDLC
// The RDLC engine has no access to the database — only the columns you defined

// RIGHT: pre-calculate everything in AL, expose as columns
column(CustomerVATRegNo; CustomerVATRegNoVar) { }     // set in OnAfterGetRecord
column(FormattedAmount; Format(Amount, 0, '<Precision,2:2>')) { }
column(AddressBlock; FormatAddress(SalesInvoiceHeader)) { }
column(IsOverdue; "Due Date" < Today()) { }
```

### Principle 3 — Column Names Use camelCase, No Spaces

```al
// GOOD — maps cleanly to RDLC =Fields!invoiceNo.Value
column(invoiceNo; "No.") { }
column(customerName; "Sell-to Customer Name") { }
column(postingDateFmt; Format("Posting Date", 0, '<Day,2>/<Month,2>/<Year4>')) { }

// BAD — spaces and special chars break RDLC mapping
column(Invoice No.; "No.") { }         // invalid AL syntax
column(Customer_Name; Name) { }        // underscore is OK but inconsistent
```

### Principle 4 — Load Lookup Data Once, Not Per Row

```al
// BAD: Database read per record
trigger OnAfterGetRecord()
var
    CompanyInfo: Record "Company Information";
begin
    CompanyInfo.Get();                    // runs for EVERY invoice!
    CompanyNameVar := CompanyInfo.Name;
end;

// GOOD: Load once in OnPreDataItem
trigger OnPreDataItem()
var
    CompanyInfo: Record "Company Information";
begin
    CompanyInfo.Get();                    // runs ONCE
    CompanyNameVar := CompanyInfo.Name;
    CompanyAddressVar := CompanyInfo.Address;
end;
```

### Principle 5 — Use SetLoadFields on Related Tables

```al
trigger OnAfterGetRecord()
var
    Customer: Record Customer;
begin
    // BAD: loads all 100+ Customer fields
    if Customer.Get("Sell-to Customer No.") then
        CustomerVATNo := Customer."VAT Registration No.";

    // GOOD: loads only what you need
    Customer.SetLoadFields("No.", "VAT Registration No.", "E-Mail");
    if Customer.Get("Sell-to Customer No.") then
        CustomerVATNo := Customer."VAT Registration No.";
end;
```

---

## DataItem Patterns

### Pattern A — Flat Single Table

```al
dataitem(Customer; Customer)
{
    RequestFilterFields = "No.", "Customer Posting Group";
    DataItemTableView = where(Blocked = const(" "));

    column(no; "No.") { }
    column(name; Name) { }
    column(email; "E-Mail") { }
    column(balanceLCY; "Balance (LCY)") { }

    trigger OnPreDataItem()
    begin
        SetAutoCalcFields("Balance (LCY)");   // efficient FlowField loading
    end;
}
```

### Pattern B — Two-Level Parent-Child

```al
dataitem(SalesHeader; "Sales Header")
{
    RequestFilterFields = "No.", "Posting Date";

    column(headerNo; "No.") { }
    column(customerName; "Sell-to Customer Name") { }

    dataitem(SalesLine; "Sales Line")
    {
        // JOIN: SalesLine."Document No." = SalesHeader."No."
        DataItemLink =
            "Document No." = field("No."),
            "Document Type" = field("Document Type");
        DataItemTableView =
            sorting("Document No.", "Line No.")
            where(Type = filter(<> " "));

        column(lineNo; "Line No.") { }
        column(description; Description) { }
        column(quantity; Quantity) { }
        column(lineAmount; "Line Amount") { }
    }
}
```

### Pattern C — Three-Level (Header → Lines → Sub-Lines)

```al
dataitem(SalesHeader; "Sales Header")
{
    column(headerNo; "No.") { }

    dataitem(SalesLine; "Sales Line")
    {
        DataItemLink = "Document No." = field("No.");

        column(lineNo; "Line No.") { }
        column(itemNo; "No.") { }

        // Item tracking (lot/serial numbers per line)
        dataitem(ItemLedgerEntry; "Item Ledger Entry")
        {
            DataItemLink =
                "Document No." = field("Document No."),
                "Document Line No." = field("Line No.");
            DataItemTableView = where("Entry Type" = const(Sale));

            column(lotNo; "Lot No.") { }
            column(serialNo; "Serial No.") { }
            column(trackedQty; Quantity) { }
        }
    }
}
```

### Pattern D — Independent Parallel DataItems

Two `dataitem`s at the same level run completely independently (no link between them).

```al
dataset
{
    // Dataitem 1: Customer summary
    dataitem(Customer; Customer)
    {
        column(customerNo; "No.") { }
        column(customerName; Name) { }
    }

    // Dataitem 2: Vendor summary — INDEPENDENT from Customer
    // Runs after all Customer records are processed
    dataitem(Vendor; Vendor)
    {
        column(vendorNo; "No.") { }
        column(vendorName; Name) { }
    }
}
```

### Pattern E — Temporary Table DataItem

Pre-populate a temporary table with custom data, then use it as a dataitem.

```al
dataset
{
    dataitem(TempData; "Integer")   // Integer is a dummy table with values 1..N
    {
        DataItemTableView = sorting(Number) where(Number = filter(1 .. 100));

        column(rowNumber; Number) { }
        column(customValue; CustomValues[Number]) { }

        trigger OnPreDataItem()
        begin
            // Populate the array before iteration
            PopulateCustomValues();
        end;
    }
}

var
    CustomValues: array[100] of Text[100];

local procedure PopulateCustomValues()
var
    i: Integer;
begin
    for i := 1 to 100 do
        CustomValues[i] := StrSubstNo('Value %1', i);
end;
```

---

## Column Expression Types

### Type 1 — Simple Field
```al
column(invoiceNo; "No.") { }                     // direct field reference
column(amount; "Amount Including VAT") { }
column(currencyCode; "Currency Code") { }
```

### Type 2 — Formatted Field
```al
column(postingDateStr; Format("Posting Date", 0, '<Day,2>/<Month,2>/<Year4>')) { }
column(amountStr; Format("Amount Including VAT", 0, '<Precision,2:2>')) { }
column(boolText; Format("VIP Customer")) { }   // "Yes" or "No"
column(optionText; Format("Document Type")) { }   // "Invoice", "Credit Memo", etc.
```

### Type 3 — Calculated Expression
```al
column(vatAmount; "Amount Including VAT" - Amount) { }
column(discountAmount; "Line Amount" - "Inv. Discount Amount") { }
column(lineAmtPlusVAT; "Line Amount" + ("Line Amount" * "VAT %" / 100)) { }
```

### Type 4 — Boolean Expression
```al
column(isOverdue; "Due Date" < Today()) { }
column(hasDiscount; "Line Discount %" > 0) { }
column(isVIPCustomer; Customer."VIP Customer") { }
```

### Type 5 — Procedure Call
```al
column(addressBlock; FormatFullAddress(SalesInvoiceHeader)) { }
column(tierLabel; GetTierDisplayName(Customer."Loyalty Tier")) { }
column(daysDue; CalculateDaysOverdue("Due Date")) { }
```

### Type 6 — Global Variable (set in trigger)
```al
// In trigger:
trigger OnAfterGetRecord()
begin
    CompanyLogoBase64 := LoadLogo();
end;

// As column:
column(companyLogo; CompanyLogoBase64) { }   // base64 string for image rendering
```

### Type 7 — Labels
```al
labels
{
    InvoiceTitleLbl = 'Sales Invoice';
    TotalLbl = 'Total';
}

// Exposed automatically as Parameters in RDLC
// Access in RDLC: =Parameters!InvoiceTitleLbl.Value
```

---

## Dataset Trigger Execution Order

Understanding when each trigger fires is critical for correct totals and data flow.

```
Report.Run() called
    │
    ▼
Report OnPreReport()
    │
    ▼ (for each parent dataitem record)
DataItem1 OnPreDataItem()
    │
    ├─► DataItem1 OnAfterGetRecord()  [per record]
    │       │
    │       ├─► DataItem2 (child) OnPreDataItem()
    │       ├─► DataItem2 OnAfterGetRecord()  [per child record]
    │       └─► DataItem2 OnPostDataItem()
    │
    └─► DataItem1 OnPostDataItem()
    │
    ▼
Report OnPostReport()
```

**Key Rule:** Variables accumulated inside `DataItem2.OnAfterGetRecord` are available as columns in both `DataItem2` rows AND in `DataItem1.OnAfterGetRecord` after all children are processed — but ONLY for that parent's children.

---

## DataItem Filter Interaction

```al
// DataItemTableView = permanent filter (always applied, user cannot change)
DataItemTableView = where("Document Type" = const(Invoice), Blocked = const(false));

// RequestFilterFields = user-visible filter fields on request page
// These ADD to DataItemTableView filters (they are ANDed together)
RequestFilterFields = "No.", "Sell-to Customer No.", "Posting Date";

// SetFilter in OnPreDataItem = programmatic filter (added on top)
trigger OnPreDataItem()
begin
    // Add filter based on request page option
    if ShowOnlyPosted then
        SetRange(Status, Status::Released);

    // Add filter based on date range option
    SetRange("Posting Date", FromDate, ToDate);
end;

// Final SQL WHERE clause = DataItemTableView AND RequestFilterFields AND SetFilter
```

---

## Performance Tuning Checklist for Datasets

| Optimization | How to Apply |
|---|---|
| Don't load all fields | Add `SetLoadFields` in `OnPreDataItem` |
| FlowFields in loops | Use `SetAutoCalcFields` in `OnPreDataItem` |
| Load related records once | Load in `OnPreDataItem`, not `OnAfterGetRecord` |
| Avoid nested database reads | Pre-load into arrays or dictionaries in `OnPreDataItem` |
| Large datasets | Use `Query` objects for aggregations, not nested dataitems |
| Sorting | Set `DataItemTableView = sorting(...)` to use an existing key |
| Skip early | Use `CurrReport.Skip()` as early as possible in `OnAfterGetRecord` |
| Temporary tables | Use for pre-processing complex sorting/grouping logic |

---

## Further Reading

- [Report Dataset Design](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-reports)
- [DataItem Triggers](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-triggers)
- [Report Performance](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/performance/performance-developer#report-dataset-design)
