# Advanced Topics — AL Reports, Printing, APIs, and Integrations
> **Difficulty:** Advanced | **Version:** BC20+ | **Platform:** Both

---

## Overview

This document covers the advanced pillars of AL development: **report design and printing**, **API pages**, **web service integration**, **interfaces**, and **complex event patterns**. Reports and printing receive special depth of coverage as a primary focus of this workspace.

---

## Part 1 — Reports and Printing

### 1.1 Report Object Anatomy

A Report object in AL has five major sections:

```
report 50100 "My Report"
│
├── Properties (Caption, UsageCategory, ApplicationArea, etc.)
│
├── dataset          ← Defines what data goes into the report
│   └── dataitem     ← One per table; can be nested
│       └── column   ← Fields or expressions exposed to the layout
│
├── requestpage      ← Optional filter/options page shown before printing
│
├── rendering        ← Links to RDLC or Word layout files
│
└── labels           ← Translated text labels used in the layout
```

### 1.2 Dataset Design

The dataset is the bridge between your AL data and the layout engine.

```al
report 50100 "Sales Invoice Report"
{
    Caption = 'Sales Invoice';
    UsageCategory = ReportsAndAnalysis;
    ApplicationArea = All;
    DefaultRenderingLayout = RDLCLayout;

    dataset
    {
        // Root data item: Sales Header
        dataitem(SalesHeader; "Sales Header")
        {
            DataItemTableView = where("Document Type" = const(Invoice));
            RequestFilterFields = "No.", "Sell-to Customer No.", "Posting Date";
            PrintOnlyIfDetail = true;   // skip header if no lines

            // Expose columns for the layout
            column(DocumentNo; "No.") { }
            column(CustomerNo; "Sell-to Customer No.") { }
            column(CustomerName; "Sell-to Customer Name") { }
            column(PostingDate; "Posting Date") { }
            column(DueDate; "Due Date") { }
            column(AmountInclVAT; "Amount Including VAT") { }
            column(CurrencyCode; "Currency Code") { }

            // Calculated column (expression)
            column(FormattedAmount; FormatAmount(SalesHeader."Amount Including VAT")) { }

            // Company info columns
            column(CompanyName; CompanyName()) { }
            column(CompanyAddress; CompanyInfo.Address) { }
            column(ReportTitle; ReportTitleLbl) { }

            // Nested data item: Sales Lines
            dataitem(SalesLine; "Sales Line")
            {
                DataItemLink = "Document Type" = field("Document Type"),
                               "Document No." = field("No.");
                DataItemTableView = where("Document Type" = const(Invoice));

                column(LineNo; "Line No.") { }
                column(ItemNo; "No.") { }
                column(Description; Description) { }
                column(Quantity; Quantity) { }
                column(UnitPrice; "Unit Price") { }
                column(LineAmount; "Line Amount") { }
                column(VATPercent; "VAT %") { }

                trigger OnAfterGetRecord()
                begin
                    // Executed for every line record
                    TotalAmount += "Line Amount";
                end;
            }

            trigger OnPreDataItem()
            begin
                CompanyInfo.Get();          // load company info once before all headers
                TotalAmount := 0;
            end;

            trigger OnAfterGetRecord()
            begin
                TotalAmount := 0;           // reset per invoice
            end;
        }
    }

    rendering
    {
        layout(RDLCLayout)
        {
            Type = RDLC;
            LayoutFile = 'Reports/SalesInvoiceReport.rdlc';
        }
        layout(WordLayout)
        {
            Type = Word;
            LayoutFile = 'Reports/SalesInvoiceReport.docx';
        }
    }

    labels
    {
        ReportTitleLbl = 'Sales Invoice';
        QuantityLbl = 'Qty.';
        UnitPriceLbl = 'Unit Price';
        TotalLbl = 'Total';
    }

    var
        CompanyInfo: Record "Company Information";
        TotalAmount: Decimal;

    local procedure FormatAmount(Amount: Decimal): Text
    begin
        exit(Format(Amount, 0, '<Precision,2:2><Sign><Integer Thousand><Decimals>'));
    end;
}
```

### 1.3 Request Page

The request page appears before the report runs, allowing users to set filters and options.

```al
requestpage
{
    SaveValues = true;   // remember last settings

    layout
    {
        area(Content)
        {
            group(Options)
            {
                Caption = 'Options';
                field(ShowDetails; ShowDetails)
                {
                    ApplicationArea = All;
                    Caption = 'Show Details';
                    ToolTip = 'Show detailed line information.';
                }
                field(FromDate; FromDate)
                {
                    ApplicationArea = All;
                    Caption = 'From Date';
                }
                field(ToDate; ToDate)
                {
                    ApplicationArea = All;
                    Caption = 'To Date';
                }
            }
        }
    }

    var
        ShowDetails: Boolean;
        FromDate: Date;
        ToDate: Date;
}
```

### 1.4 Running Reports from Code

```al
// Run report with request page (standard)
Report.Run(Report::"Sales Invoice Report");

// Run report modally (waits for completion)
Report.RunModal(Report::"Sales Invoice Report");

// Run with pre-set filters (skip request page)
var
    SalesHeader: Record "Sales Header";
    ReportSelections: Record "Report Selections";
begin
    SalesHeader.SetRange("No.", 'INV-0001');
    Report.Run(Report::"Sales Invoice Report", true, false, SalesHeader);
    //          ReportId,  RequestPage, SystemPrinter, TableView
end;

// Print to PDF file
var
    SalesHeader: Record "Sales Header";
    FileMgt: Codeunit "File Management";
    FileName: Text;
begin
    FileName := FileMgt.ServerTempFileName('.pdf');
    SalesHeader.SetRange("No.", 'INV-0001');
    Report.SaveAsPdf(Report::"Sales Invoice Report", FileName, SalesHeader);
end;

// Print directly to printer
var
    SalesHeader: Record "Sales Header";
begin
    SalesHeader.SetRange("No.", 'INV-0001');
    Report.Print(Report::"Sales Invoice Report", '', SalesHeader);
    //            ReportId, PrinterName ('' = default), TableView
end;
```

### 1.5 Report Extensions

Report extensions add columns, data items, or request page fields to existing reports **without modifying them**.

```al
reportextension 50100 "Sales Invoice Ext" extends "Standard Sales - Invoice"
{
    dataset
    {
        // Add a column to an existing data item
        add(Header)
        {
            column(CustomField; "My Custom Field") { }
            column(ExtraInfo; GetExtraInfo()) { }
        }

        // Add a nested data item
        addafter("Line")
        {
            dataitem(AttachmentLine; "My Attachment Table")
            {
                DataItemLink = "Document No." = field("Document No.");
                column(AttachmentName; "File Name") { }
            }
        }
    }

    requestpage
    {
        layout
        {
            addafter(Options)
            {
                group(ExtraOptions)
                {
                    field(IncludeAttachments; IncludeAttachments)
                    {
                        ApplicationArea = All;
                        Caption = 'Include Attachments';
                    }
                }
            }
        }
    }

    var
        IncludeAttachments: Boolean;

    local procedure GetExtraInfo(): Text
    begin
        // custom logic
    end;
}
```

### 1.6 RDLC Layout Concepts

RDLC (Report Definition Language Client-side) is an XML-based layout format. Key concepts:

| RDLC Element | Purpose |
|---|---|
| `Tablix` | Grid/table control for repeating data |
| `Rectangle` | Container for grouping visual elements |
| `Textbox` | Displays text or calculated values |
| `Image` | Displays images (logos, barcodes) |
| `Line` | Draws lines and borders |
| `Chart` | Bar, line, pie charts |
| `Groups` | Row groups for subtotals and sections |
| `Expressions` | `=Fields!ColumnName.Value` |

**Common RDLC Expressions:**
```
=Fields!CustomerName.Value                    // field value
=Fields!Amount.Value * 1.2                    // calculated
=Format(Fields!PostingDate.Value, "dd/MM/yyyy") // formatted date
=IIF(Fields!Amount.Value > 0, "Positive", "Zero") // conditional
=Sum(Fields!LineAmount.Value)                 // sum in group
=RunningValue(Fields!LineAmount.Value, Sum, "DocumentGroup") // running total
=First(Fields!CompanyName.Value)              // first value in group
=Parameters!ShowDetails.Value                 // from request page
```

### 1.7 Word Layout Reports

Word layout reports use `.docx` files with content controls mapped to dataset columns.

```al
// In the report object, add Word layout in rendering section
rendering
{
    layout(WordLayout)
    {
        Type = Word;
        LayoutFile = 'Reports/MyReport.docx';
        Caption = 'My Word Layout';
    }
}
```

**Setting up Word layout:**
1. Export the Word layout template from BC (`Report Layout Selection` page)
2. Open in Microsoft Word
3. Enable the **Business Central** Word add-in
4. Map content controls to dataset columns
5. Save and upload back to BC

### 1.8 Document Sending Profiles

BC's **Document Sending Profiles** control how printed documents are output:

```al
// Trigger document sending (invoice, order confirmation, etc.)
codeunit 50200 "Sales Document Sender"
{
    procedure SendInvoice(SalesInvoiceHeader: Record "Sales Invoice Header")
    var
        ReportDistributionMgt: Codeunit "Report Distribution Management";
        DocumentSendingProfile: Record "Document Sending Profile";
    begin
        DocumentSendingProfile.GetDefaultForCustomer(
            SalesInvoiceHeader."Sell-to Customer No.",
            DocumentSendingProfile);

        // This triggers the configured output (print, email PDF, etc.)
        SalesInvoiceHeader.SendRecords();
    end;
}
```

### 1.9 Email Reports as PDF

```al
procedure EmailReportAsPDF(CustomerNo: Code[20]; DocumentNo: Code[20])
var
    SalesInvoiceHeader: Record "Sales Invoice Header";
    EmailMessage: Codeunit "Email Message";
    Email: Codeunit Email;
    TempBlob: Codeunit "Temp Blob";
    InStream: InStream;
    OutStream: OutStream;
    FileName: Text;
begin
    SalesInvoiceHeader.SetRange("No.", DocumentNo);

    // Save report to TempBlob
    TempBlob.CreateOutStream(OutStream);
    Report.SaveAs(Report::"Sales - Invoice",
        '',                    // request page XML (empty = no request page)
        ReportFormat::Pdf,
        OutStream,
        SalesInvoiceHeader);

    TempBlob.CreateInStream(InStream);
    FileName := StrSubstNo('Invoice_%1.pdf', DocumentNo);

    // Build and send email
    EmailMessage.Create(
        GetCustomerEmail(CustomerNo),
        StrSubstNo('Invoice %1', DocumentNo),
        StrSubstNo('Please find attached invoice %1.', DocumentNo),
        true);   // HTML body

    EmailMessage.AddAttachment(FileName, 'application/pdf', InStream);

    Email.Send(EmailMessage, Enum::"Email Scenario"::Default);
end;
```

---

## Part 2 — API Pages

API pages expose BC data as RESTful JSON endpoints.

### Basic API Page

```al
page 50300 "Customer API"
{
    PageType = API;
    APIPublisher = 'mycompany';
    APIGroup = 'myapi';
    APIVersion = 'v1.0';
    EntityName = 'customer';
    EntitySetName = 'customers';
    SourceTable = Customer;
    DelayedInsert = true;
    ODataKeyFields = SystemId;

    layout
    {
        area(Content)
        {
            field(id; Rec.SystemId)
            {
                Caption = 'Id';
                Editable = false;
            }
            field(number; Rec."No.")
            {
                Caption = 'Number';
            }
            field(displayName; Rec.Name)
            {
                Caption = 'Display Name';
            }
            field(email; Rec."E-Mail")
            {
                Caption = 'Email';
            }
            field(loyaltyPoints; Rec."Loyalty Points")
            {
                Caption = 'Loyalty Points';
            }
        }
    }
}
```

**Accessing the API:**
```
GET  https://api.businesscentral.dynamics.com/v2.0/{tenant}/Sandbox/api/mycompany/myapi/v1.0/customers
POST https://api.businesscentral.dynamics.com/v2.0/{tenant}/Sandbox/api/mycompany/myapi/v1.0/customers
GET  .../customers({id})
PATCH .../customers({id})
DELETE .../customers({id})
```

---

## Part 3 — Complex Event Patterns

### Business Events (AppSource pattern)

```al
// Publisher codeunit
codeunit 50400 "Order Processing Events"
{
    // Business event: fired when an order ships
    [BusinessEvent(false)]
    procedure OnAfterOrderShipped(var SalesHeader: Record "Sales Header")
    begin
    end;

    // Integration event: fired before posting, allows cancellation
    [IntegrationEvent(false, false)]
    procedure OnBeforePostSalesOrder(
        var SalesHeader: Record "Sales Header";
        var IsHandled: Boolean)
    begin
    end;
}

// Subscriber in a different codeunit/extension
codeunit 50401 "Warehouse Integration"
{
    [EventSubscriber(ObjectType::Codeunit,
        Codeunit::"Order Processing Events",
        'OnAfterOrderShipped', '', false, false)]
    local procedure TriggerWarehousePickOnShip(
        var SalesHeader: Record "Sales Header")
    begin
        CreateWarehousePick(SalesHeader);
    end;
}
```

---

## Part 4 — Interfaces and Dependency Inversion

```al
// 1. Define the interface
interface "IShipping Calculator"
{
    procedure GetShippingCost(Weight: Decimal; DestCountry: Code[10]): Decimal;
    procedure GetEstimatedDays(DestCountry: Code[10]): Integer;
}

// 2. Implement it
codeunit 50500 "Standard Shipping" implements "IShipping Calculator"
{
    procedure GetShippingCost(Weight: Decimal; DestCountry: Code[10]): Decimal
    begin
        exit(Weight * 2.5);
    end;

    procedure GetEstimatedDays(DestCountry: Code[10]): Integer
    begin
        if DestCountry in ['US', 'CA'] then exit(3);
        exit(10);
    end;
}

// 3. Bind enum values to implementations
enum 50500 "Shipping Method" implements "IShipping Calculator"
{
    Extensible = true;
    value(0; Standard) {
        Caption = 'Standard';
        Implementation = "IShipping Calculator" = "Standard Shipping";
    }
    value(1; Express) {
        Caption = 'Express';
        Implementation = "IShipping Calculator" = "Express Shipping";
    }
}

// 4. Use polymorphically
procedure CalculateOrderShipping(ShippingMethod: Enum "Shipping Method"; Weight: Decimal; Country: Code[10]): Decimal
var
    Calc: Interface "IShipping Calculator";
begin
    Calc := ShippingMethod;
    exit(Calc.GetShippingCost(Weight, Country));
end;
```

---

## Common Mistakes in Advanced AL

| Mistake | Issue | Fix |
|---|---|---|
| Report columns with spaces in names | RDLC mapping breaks | Use camelCase column names: `customerName` not `Customer Name` |
| Nested `CalcFields` in report loop | Extreme slowness | Pre-calculate or use FlowField columns directly |
| API page without `SystemId` key | OData operations fail | Always include `ODataKeyFields = SystemId` |
| Event subscriber with wrong signature | Silent failure — event never fires | Match the publisher signature exactly |
| Report PDF output in cloud without `TempBlob` | Server path not accessible | Always use `InStream`/`OutStream` with `TempBlob` for file operations in SaaS |

---

## Exercises

### Exercise 1 — Basic Report
Build a report listing all customers with their balance. Include:
- Company logo in header
- Customer No., Name, Balance (LCY), Credit Limit
- Grand total at the bottom
- Both RDLC and Word layouts

### Exercise 2 — Nested Report (Invoice)
Build an invoice report with:
- Header: company info, customer address, invoice number, date
- Line table: item, description, qty, unit price, line amount
- Footer: subtotal, VAT, total
- PDF email button on the Posted Sales Invoice page

### Exercise 3 — API Page
Create an API page for a custom table. Test it with:
- GET all records
- POST a new record
- PATCH an existing record
- DELETE a record

---

## Further Reading

- [Report Object Reference](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-object)
- [Developing Reports](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-reports)
- [Report Extensions](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-ext-object)
- [API Pages](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-api-pagetype)
- [AL Interfaces](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-interfaces-in-al)
- [AL Events](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-event-types)
