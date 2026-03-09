# Advanced Report Patterns — VAT, Totals, Grouping, Extensions
> **Difficulty:** Advanced | **Version:** BC20+ | **Platform:** Both

---

## Overview

This document covers production-grade reporting patterns that appear in real Business Central implementations: VAT line grouping, multi-currency totals, report extensions, custom rendering, Excel layouts, processing-only reports, and complex grouping scenarios.

---

## Pattern 1 — VAT Amount Line Summary

A standard BC invoice must show a VAT breakdown grouped by VAT rate. The BC base app provides the `"VAT Amount Line"` temporary table for exactly this purpose.

```al
report 50400 "Invoice with VAT Breakdown"
{
    DefaultRenderingLayout = RDLCLayout;

    dataset
    {
        dataitem(SalesInvoiceHeader; "Sales Invoice Header")
        {
            RequestFilterFields = "No.";

            column(InvoiceNo; "No.") { }
            column(CustomerName; "Sell-to Customer Name") { }
            column(PostingDate; "Posting Date") { }
            column(Amount; Amount) { }
            column(AmountInclVAT; "Amount Including VAT") { }

            // ─── INVOICE LINES ───
            dataitem(SalesInvoiceLine; "Sales Invoice Line")
            {
                DataItemLink = "Document No." = field("No.");
                DataItemTableView = where(Type = filter(<> " "));

                column(LineNo; "Line No.") { }
                column(Description; Description) { }
                column(Quantity; Quantity) { }
                column(UnitPrice; "Unit Price") { }
                column(LineAmount; "Line Amount") { }
                column(VATPercent; "VAT %") { }

                trigger OnAfterGetRecord()
                begin
                    // Accumulate into VAT Amount Line temp table
                    CollectVATLine(SalesInvoiceLine);
                end;
            }

            // ─── VAT SUMMARY (from temp table) ───
            // This dataitem runs AFTER SalesInvoiceLine has finished
            // because it comes AFTER it in the dataset
            dataitem(VATAmountLine; "VAT Amount Line")
            {
                DataItemTableView = sorting("VAT Identifier");
                UseTemporary = true;   // ← KEY: this is an in-memory table

                column(VATIdentifier; "VAT Identifier") { }
                column(VATBase; "VAT Base") { }
                column(VATRate; "VAT %") { }
                column(VATAmount; "VAT Amount") { }
                column(AmountInclVAT_VAT; "Amount Including VAT") { }

                trigger OnPreDataItem()
                begin
                    // This is a temporary table — the data was loaded
                    // by CollectVATLine() during the SalesInvoiceLine loop
                    // No action needed here
                end;
            }

            trigger OnPreDataItem()
            begin
                TempVATAmtLine.DeleteAll();   // clear VAT summary for each new invoice
            end;

            trigger OnAfterGetRecord()
            begin
                TempVATAmtLine.DeleteAll();   // reset per invoice
            end;
        }
    }

    rendering
    {
        layout(RDLCLayout)
        {
            Type = RDLC;
            LayoutFile = 'Reports/InvoiceVATBreakdown.rdlc';
        }
    }

    var
        TempVATAmtLine: Record "VAT Amount Line" temporary;

    local procedure CollectVATLine(SalesLine: Record "Sales Invoice Line")
    begin
        TempVATAmtLine.SetRange("VAT Identifier", SalesLine."VAT Identifier");
        TempVATAmtLine.SetRange("VAT %", SalesLine."VAT %");

        if TempVATAmtLine.FindFirst() then begin
            // Add to existing VAT group
            TempVATAmtLine."VAT Base" += SalesLine."VAT Base Amount";
            TempVATAmtLine."VAT Amount" += SalesLine."Amount Including VAT" - SalesLine."Line Amount";
            TempVATAmtLine."Amount Including VAT" += SalesLine."Amount Including VAT";
            TempVATAmtLine.Modify();
        end else begin
            // Create new VAT group
            TempVATAmtLine.Init();
            TempVATAmtLine."VAT Identifier" := SalesLine."VAT Identifier";
            TempVATAmtLine."VAT %" := SalesLine."VAT %";
            TempVATAmtLine."VAT Base" := SalesLine."VAT Base Amount";
            TempVATAmtLine."VAT Amount" := SalesLine."Amount Including VAT" - SalesLine."Line Amount";
            TempVATAmtLine."Amount Including VAT" := SalesLine."Amount Including VAT";
            TempVATAmtLine.Insert();
        end;

        // Make the temp table available to the VATAmountLine dataitem
        VATAmountLine := TempVATAmtLine;
    end;
}
```

**Expected output in RDLC:**
```
Line Items:
  Widget A     x10  @  5.00 = 50.00  (VAT 20%)
  Widget B     x5   @ 10.00 = 50.00  (VAT 10%)

VAT Summary:
  VAT 10%:   Base: 50.00    VAT: 5.00    Total: 55.00
  VAT 20%:   Base: 50.00    VAT: 10.00   Total: 60.00

Subtotal (excl. VAT):  100.00
Total VAT:              15.00
Grand Total:           115.00
```

---

## Pattern 2 — Multi-Level Grouping with Totals

Grouping invoices by customer, with sub-totals per customer and a grand total.

```al
report 50401 "Sales Summary by Customer"
{
    dataset
    {
        dataitem(Customer; Customer)
        {
            RequestFilterFields = "No.", "Customer Posting Group";
            DataItemTableView = where(Blocked = const(" "));

            column(CustomerNo; "No.") { }
            column(CustomerName; Name) { }
            column(CustomerGroup; "Customer Posting Group") { }

            // Subtotals per customer (calculated in trigger)
            column(CustomerTotalAmount; CustomerTotalAmount) { }
            column(CustomerInvoiceCount; CustomerInvoiceCount) { }

            // Grand total (accumulated across all customers)
            column(GrandTotalAmount; GrandTotalAmount) { }
            column(GrandTotalCount; GrandTotalCount) { }

            dataitem(SalesInvoiceHeader; "Sales Invoice Header")
            {
                DataItemLink = "Sell-to Customer No." = field("No.");
                DataItemTableView = where("Document Type" = const(Invoice));
                RequestFilterFields = "Posting Date";

                column(InvoiceNo; "No.") { }
                column(PostingDate; "Posting Date") { }
                column(InvoiceAmount; "Amount Including VAT") { }
                column(CurrencyCode; "Currency Code") { }

                trigger OnAfterGetRecord()
                begin
                    CustomerTotalAmount += "Amount Including VAT";
                    CustomerInvoiceCount += 1;
                    GrandTotalAmount += "Amount Including VAT";
                    GrandTotalCount += 1;
                end;

                trigger OnPreDataItem()
                begin
                    CustomerTotalAmount := 0;   // reset per customer
                    CustomerInvoiceCount := 0;
                end;
            }

            trigger OnAfterGetRecord()
            begin
                // Skip customers with no invoices
                if CustomerInvoiceCount = 0 then
                    CurrReport.Skip();
            end;
        }
    }

    var
        CustomerTotalAmount: Decimal;
        CustomerInvoiceCount: Integer;
        GrandTotalAmount: Decimal;
        GrandTotalCount: Integer;
}
```

**RDLC grouping for this pattern:**
- Create a **Tablix** over the full dataset
- Add a **Row Group** on `customerNo`
- Group **header** row: shows `customerName`
- **Detail** rows: shows each invoice
- Group **footer** row: shows `Sum(Fields!invoiceAmount.Value)` = customer subtotal
- After the Tablix, add textboxes showing `grandTotalAmount`

---

## Pattern 3 — Report Extensions

Report extensions add columns, dataitems, or request page fields to existing Microsoft reports without modifying them.

```al
reportextension 50100 "Sales Invoice - Loyalty Ext"
    extends "Standard Sales - Invoice"  // extend the standard BC invoice report
{
    dataset
    {
        // Add columns to an existing dataitem in the base report
        add(Header)   // "Header" is the dataitem name in the base report
        {
            column(LoyaltyPoints; Customer_LoyaltyPoints) { }
            column(LoyaltyTier; Customer_Tier) { }
            column(LoyaltyPointsEarned; LoyaltyPointsEarned) { }
        }

        // Add a new nested dataitem
        addafter(Line)   // add AFTER the "Line" dataitem
        {
            dataitem(LoyaltyEntry; "Loyalty Entry")
            {
                DataItemLink = "Invoice No." = field("No.");
                column(EntryDate; "Transaction Date") { }
                column(PointsEarned; Points) { }
            }
        }

        // Modify the trigger of an existing dataitem
        modify(Header)
        {
            trigger OnAfterGetRecord()
            var
                Customer: Record Customer;
            begin
                // This code runs IN ADDITION TO the base trigger
                if Customer.Get(Rec."Sell-to Customer No.") then begin
                    Customer_LoyaltyPoints := Customer."Loyalty Points";
                    Customer_Tier := Format(Customer."Loyalty Tier");
                end;

                LoyaltyPointsEarned := CalculateEarnedPoints(Rec."Amount Including VAT");
            end;
        }
    }

    // Add options to the request page
    requestpage
    {
        layout
        {
            addafter(Options)
            {
                group(LoyaltyOptions)
                {
                    Caption = 'Loyalty Program';
                    field(ShowLoyaltySection; ShowLoyaltySection)
                    {
                        ApplicationArea = All;
                        Caption = 'Show Loyalty Points';
                        ToolTip = 'Print the loyalty points earned on this invoice.';
                    }
                }
            }
        }
    }

    var
        Customer_LoyaltyPoints: Integer;
        Customer_Tier: Text;
        LoyaltyPointsEarned: Integer;
        ShowLoyaltySection: Boolean;

    local procedure CalculateEarnedPoints(Amount: Decimal): Integer
    begin
        exit(Round(Amount * 0.1, 1));   // 1 point per 10 currency units
    end;
}
```

### What You Can Do with Report Extensions

| Action | Keyword | Effect |
|---|---|---|
| Add columns to existing dataitem | `add(DataItemName) { column(...) }` | New columns available in layout |
| Add new nested dataitem | `addafter(DataItemName) { dataitem(...) }` | New repeating section |
| Modify existing trigger | `modify(DataItemName) { trigger OnAfterGetRecord() }` | Extend trigger behavior |
| Add request page fields | `requestpage { layout { addafter(...) } }` | New options on request page |

---

## Pattern 4 — Excel Layout Reports

Excel layouts use `.xlsx` templates with Power Query. Available from BC22+.

```al
report 50402 "Loyalty Analysis - Excel"
{
    Caption = 'Loyalty Points Analysis';
    UsageCategory = ReportsAndAnalysis;
    ApplicationArea = All;
    DefaultRenderingLayout = ExcelLayout;

    dataset
    {
        dataitem(Customer; Customer)
        {
            column(customerNo; "No.") { }
            column(customerName; Name) { }
            column(loyaltyPoints; "Loyalty Points") { }
            column(loyaltyTier; Format("Loyalty Tier")) { }
            column(vipCustomer; "VIP Customer") { }
            column(balance; "Balance (LCY)") { }
            column(postingGroup; "Customer Posting Group") { }
            column(country; "Country/Region Code") { }

            trigger OnPreDataItem()
            begin
                SetAutoCalcFields("Balance (LCY)");
            end;
        }
    }

    rendering
    {
        layout(ExcelLayout)
        {
            Type = Excel;
            LayoutFile = 'Reports/LoyaltyAnalysis.xlsx';
            Caption = 'Loyalty Analysis (Excel)';
        }
    }
}
```

**Setting up Excel layout:**
1. In BC → Report Layout Selection → find your report → Manage Layouts → New → Excel
2. BC generates a starter `.xlsx` with one sheet per dataitem and the columns as headers
3. Add Excel formulas, pivot tables, charts referencing the data sheets
4. Upload the `.xlsx` back to your AL project

---

## Pattern 5 — Processing-Only Reports (Batch Operations)

A `ProcessingOnly = true` report runs AL logic against filtered data with no printed output. It's essentially a batch operation with a filter UI.

```al
report 50403 "Recalculate Customer Tiers"
{
    Caption = 'Recalculate Customer Loyalty Tiers';
    UsageCategory = Tasks;
    ApplicationArea = All;
    ProcessingOnly = true;   // ← no layout, no output

    dataset
    {
        dataitem(Customer; Customer)
        {
            RequestFilterFields = "No.", "Customer Posting Group";

            trigger OnPreDataItem()
            begin
                ProcessedCount := 0;
                UpdatedCount := 0;
            end;

            trigger OnAfterGetRecord()
            var
                LoyaltyMgt: Codeunit "Loyalty Points Mgt.";
                OldTier: Enum "Loyalty Tier";
            begin
                OldTier := Customer."Loyalty Tier";
                LoyaltyMgt.UpdateTier(Customer."No.");

                ProcessedCount += 1;
                Customer.Get(Customer."No.");   // refresh record
                if Customer."Loyalty Tier" <> OldTier then
                    UpdatedCount += 1;
            end;

            trigger OnPostDataItem()
            begin
                Message('%1 customers processed. %2 tiers updated.',
                    ProcessedCount, UpdatedCount);
            end;
        }
    }

    var
        ProcessedCount: Integer;
        UpdatedCount: Integer;
}
```

---

## Pattern 6 — Custom Rendering Extension

Custom rendering extensions allow you to produce output in any format (XML, JSON, CSV, custom binary) from a report dataset.

```al
// Define the custom renderer
codeunit 50500 "CSV Report Renderer"
{
    // The renderer must implement the rendering interface
    procedure Render(
        ReportId: Integer;
        DataSet: InStream;
        LayoutStream: InStream;
        var OutStream: OutStream)
    var
        DataXml: XmlDocument;
        XmlNode: XmlNode;
        Writer: TextWriter;
        Line: Text;
    begin
        // Parse the dataset XML
        XmlDocument.ReadFrom(DataSet, DataXml);

        // Write CSV header
        OutStream.WriteText('Invoice No.,Customer,Amount,Date' + NewLine());

        // Write data rows
        foreach XmlNode in DataXml.GetRoot().GetChildNodes() do begin
            Line :=
                GetXmlValue(XmlNode, 'invoiceNo') + ',' +
                GetXmlValue(XmlNode, 'customerName') + ',' +
                GetXmlValue(XmlNode, 'amount') + ',' +
                GetXmlValue(XmlNode, 'postingDate');
            OutStream.WriteText(Line + NewLine());
        end;
    end;

    local procedure GetXmlValue(Node: XmlNode; FieldName: Text): Text
    var
        Child: XmlNode;
    begin
        if Node.SelectSingleNode(FieldName, Child) then
            exit(Child.AsXmlElement().InnerText());
        exit('');
    end;
}

// Reference in report rendering section
rendering
{
    layout(CSVLayout)
    {
        Type = Custom;
        LayoutFile = 'Reports/InvoiceExport.csv';  // template file
        Caption = 'CSV Export';
        MimeType = 'text/csv';
        CustomRenderingType = 'CSV';   // matches your renderer registration
    }
}
```

---

## Pattern 7 — Totals-Only Report (No Line Details)

Sometimes you only need header-level totals — skip printing lines entirely.

```al
report 50404 "Customer Balance Summary"
{
    dataset
    {
        dataitem(Customer; Customer)
        {
            RequestFilterFields = "No.", "Customer Posting Group";

            column(customerNo; "No.") { }
            column(customerName; Name) { }
            column(balanceLCY; "Balance (LCY)") { }
            column(outstandingOrders; "Outstanding Orders (LCY)") { }
            column(creditLimit; "Credit Limit (LCY)") { }
            column(overCreditLimit; OverCreditLimit) { }

            trigger OnPreDataItem()
            begin
                // Load FlowFields efficiently
                SetAutoCalcFields("Balance (LCY)", "Outstanding Orders (LCY)");
            end;

            trigger OnAfterGetRecord()
            begin
                OverCreditLimit := ("Balance (LCY)" + "Outstanding Orders (LCY)") > "Credit Limit (LCY)";

                // Only include customers over credit limit (if option set)
                if ShowOnlyOverLimit and not OverCreditLimit then
                    CurrReport.Skip();

                GrandTotal += "Balance (LCY)";
            end;
        }
    }

    requestpage
    {
        layout
        {
            area(Content)
            {
                group(Options)
                {
                    field(ShowOnlyOverLimitFld; ShowOnlyOverLimit)
                    {
                        ApplicationArea = All;
                        Caption = 'Only Over Credit Limit';
                    }
                }
            }
        }
    }

    var
        ShowOnlyOverLimit: Boolean;
        OverCreditLimit: Boolean;
        GrandTotal: Decimal;
}
```

---

## Pattern 8 — Temporary Table Pre-Processing

Pre-process data into a temporary table for complex sorting/grouping that cannot be done with standard AL filters.

```al
report 50405 "Top 10 Customers by Revenue"
{
    dataset
    {
        dataitem(TempCustomerRank; Customer)
        {
            UseTemporary = true;    // ← use an in-memory copy

            column(rank; Rank) { }
            column(customerNo; "No.") { }
            column(customerName; Name) { }
            column(totalRevenue; TotalRevenue) { }

            trigger OnPreDataItem()
            begin
                // Load and populate the temp table manually
                PopulateTopCustomers();
            end;
        }
    }

    var
        Rank: Integer;
        TotalRevenue: Decimal;

    local procedure PopulateTopCustomers()
    var
        TopCustomersQuery: Query "Top Customers by Sales";
        TempCustomer: Record Customer temporary;
        RankCounter: Integer;
    begin
        // Use a Query object for efficient aggregation
        TopCustomersQuery.TopNumberOfRows := 10;
        TopCustomersQuery.SetRange(PostingDate, CalcDate('<-1Y>', Today()), Today());
        TopCustomersQuery.Open();
        RankCounter := 0;

        while TopCustomersQuery.Read() do begin
            RankCounter += 1;

            TempCustomerRank.Init();
            TempCustomerRank."No." := TopCustomersQuery.CustomerNo;
            TempCustomerRank.Name := TopCustomersQuery.CustomerName;
            // Store rank and revenue in unused fields (or use TempExtension approach)
            TempCustomerRank.Insert();

            // Set report variables that will be picked up as columns
            Rank := RankCounter;
            TotalRevenue := TopCustomersQuery.TotalSalesAmount;
        end;

        TopCustomersQuery.Close();
    end;
}
```

---

## Pattern 9 — Multilingual Reports

```al
report 50406 "Multilingual Invoice"
{
    dataset
    {
        dataitem(SalesInvHeader; "Sales Invoice Header")
        {
            // Language-specific column:
            // Format the amount in the customer's language
            column(amountText; FormatAmountInCustomerLanguage(SalesInvHeader)) { }

            trigger OnAfterGetRecord()
            begin
                // Switch report language to match customer's language
                CurrReport.Language := GetCustomerLanguage("Sell-to Customer No.");
            end;
        }
    }

    labels
    {
        // These labels are automatically used in the customer's language
        // when CurrReport.Language is set
        InvoiceLbl = 'Invoice';
        TotalLbl = 'Total';
        DueDateLbl = 'Due Date';
    }

    local procedure GetCustomerLanguage(CustomerNo: Code[20]): Integer
    var
        Customer: Record Customer;
        Language: Record Language;
    begin
        if Customer.Get(CustomerNo) then
            if Customer."Language Code" <> '' then
                if Language.Get(Customer."Language Code") then
                    exit(Language."Windows Language ID");

        exit(GlobalLanguage());   // fallback to system language
    end;

    local procedure FormatAmountInCustomerLanguage(InvHeader: Record "Sales Invoice Header"): Text
    var
        CurrExchRate: Record "Currency Exchange Rate";
    begin
        if InvHeader."Currency Code" <> '' then
            exit(StrSubstNo('%1 %2',
                InvHeader."Currency Code",
                Format(InvHeader."Amount Including VAT", 0, '<Precision,2:2>')));
        exit(Format(InvHeader."Amount Including VAT", 0, '<Precision,2:2>'));
    end;
}
```

---

## Summary — Choosing the Right Pattern

| Scenario | Pattern | Key Technique |
|---|---|---|
| Invoice with VAT breakdown | Pattern 1 | `UseTemporary = true` VAT Amount Line dataitem |
| Customer report with subtotals | Pattern 2 | Nested dataitem + accumulated variables |
| Extend a standard BC report | Pattern 3 | `reportextension` with `add`/`modify` |
| Data analysis / pivot | Pattern 4 | Excel layout |
| Batch data processing | Pattern 5 | `ProcessingOnly = true` |
| Non-standard output (CSV, JSON) | Pattern 6 | Custom rendering extension |
| Aggregated header-only | Pattern 7 | Skip lines, `SetAutoCalcFields` |
| Custom sort/ranking | Pattern 8 | `UseTemporary = true` + manual population |
| Per-customer language | Pattern 9 | `CurrReport.Language` per record |

---

## Further Reading

- [Report Extensions](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-ext-object)
- [Excel Report Layouts](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-excel-layout)
- [Custom Report Rendering](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-custom-render)
- [Processing-Only Reports](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-reports-processing-only)
- [Report Layout Selection](https://learn.microsoft.com/en-us/dynamics365/business-central/ui-manage-report-layouts)
