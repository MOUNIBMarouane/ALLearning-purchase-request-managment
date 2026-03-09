# Performance Optimization — AL and Business Central
> **Difficulty:** Advanced | **Version:** BC20+ | **Platform:** Both

---

## Overview

Performance is critical in Business Central. A poorly written AL extension can slow down an entire company's operations. This document covers every performance optimization technique available to AL developers.

---

## 1. Database Performance Fundamentals

### How BC Queries SQL Server

Every AL record operation translates to SQL:
```al
Customer.SetRange("Country/Region Code", 'US');
Customer.FindSet();
// → SELECT * FROM [Customer] WHERE [Country/Region Code] = 'US'

Customer.SetLoadFields("No.", "Name");
Customer.SetRange("Country/Region Code", 'US');
Customer.FindSet();
// → SELECT [No_], [Name] FROM [Customer] WHERE [Country/Region Code] = 'US'
// Much faster — fewer columns transferred
```

### Keys and Indexes

```al
table 50000 "Order Line"
{
    keys
    {
        key(PK; "Entry No.") { Clustered = true; }                  // primary key
        key(K1; "Order No.", "Line No.") { }                        // lookup key
        key(K2; "Item No.", "Posting Date") { }                     // search key
        key(K3; "Customer No.", "Amount")
        {
            SumIndexFields = "Amount", "Quantity";                  // SIFT key
            MaintainSiftIndex = true;
        }
    }
}
```

### SIFT (Sum Index Field Technology)

SIFT maintains pre-computed sums, avoiding full table scans for FlowFields.

```al
// FlowField using SIFT
field(100; "Total Amount"; Decimal)
{
    FieldClass = FlowField;
    CalcFormula = sum("Order Line".Amount where(
        "Customer No." = field("No."),
        "Posting Date" = field(filter("Date Filter"))));
    Editable = false;
}

// The corresponding SIFT key on "Order Line" table
key(SIFTKey; "Customer No.", "Posting Date")
{
    SumIndexFields = Amount;
    MaintainSiftIndex = true;
}
```

---

## 2. SetLoadFields — Partial Record Loading

**Always** use `SetLoadFields` when you don't need all fields:

```al
// BAD: Loads all 100+ columns from Customer table
var
    Customer: Record Customer;
begin
    Customer.FindSet();
    repeat
        Message(Customer.Name);
    until Customer.Next() = 0;
end;

// GOOD: Loads only 2 columns
var
    Customer: Record Customer;
begin
    Customer.SetLoadFields("No.", Name);
    Customer.FindSet();
    repeat
        Message(Customer.Name);
    until Customer.Next() = 0;
end;
```

---

## 3. SetAutoCalcFields — Automatic FlowField Calculation

```al
// BAD: Manual CalcFields in loop (N+1 query pattern)
Customer.FindSet();
repeat
    Customer.CalcFields("Balance (LCY)");   // one SQL query per customer!
    if Customer."Balance (LCY)" > 10000 then
        SendAlert(Customer);
until Customer.Next() = 0;

// GOOD: SetAutoCalcFields (single efficient query)
Customer.SetAutoCalcFields("Balance (LCY)");
Customer.FindSet();
repeat
    if Customer."Balance (LCY)" > 10000 then
        SendAlert(Customer);
until Customer.Next() = 0;
```

---

## 4. Using Query Objects

For complex aggregations and cross-table queries, use `Query` objects instead of nested record loops.

```al
query 50000 "Top Customers by Sales"
{
    QueryType = Normal;
    OrderBy = descending(TotalSalesAmount);
    TopNumberOfRows = 10;

    elements
    {
        dataitem(Customer; Customer)
        {
            column(CustomerNo; "No.") { }
            column(CustomerName; Name) { }

            dataitem(SalesInvoiceHeader; "Sales Invoice Header")
            {
                DataItemLink = "Sell-to Customer No." = Customer."No.";

                column(TotalSalesAmount; Amount)
                {
                    Method = Sum;
                }
                column(InvoiceCount; "No.")
                {
                    Method = Count;
                }
                filter(PostingDate; "Posting Date") { }
            }
        }
    }
}

// Use the query
procedure GetTopCustomers(FromDate: Date; ToDate: Date)
var
    TopCustomers: Query "Top Customers by Sales";
begin
    TopCustomers.SetFilter(PostingDate, '%1..%2', FromDate, ToDate);
    TopCustomers.Open();
    while TopCustomers.Read() do
        Message('Customer: %1, Total: %2',
            TopCustomers.CustomerName,
            TopCustomers.TotalSalesAmount);
    TopCustomers.Close();
end;
```

---

## 5. Read Isolation Levels

```al
// For read-only operations, use ReadCommitted or ReadUncommitted
// to avoid locking and improve throughput
Customer.ReadIsolation := IsolationLevel::ReadCommitted;
Customer.FindSet();

// For reporting (dirty reads acceptable)
SalesLine.ReadIsolation := IsolationLevel::ReadUncommitted;
SalesLine.FindSet();

// For write operations (default, serializable-like)
// No need to set explicitly — this is the default
```

---

## 6. Temporary Tables

Use temporary tables for in-memory processing:

```al
var
    TempCustomer: Record Customer temporary;   // in-memory, no database I/O
begin
    // Fill from DB once
    Customer.FindSet();
    repeat
        TempCustomer := Customer;
        TempCustomer.Insert();
    until Customer.Next() = 0;

    // Process in-memory (very fast)
    TempCustomer.SetRange("Country/Region Code", 'US');
    TempCustomer.FindSet();
    // ...
end;
```

---

## 7. Report Performance

```al
// BAD: Individual record reads inside report loop
dataitem(SalesHeader; "Sales Header")
{
    trigger OnAfterGetRecord()
    var
        Customer: Record Customer;
    begin
        Customer.Get("Sell-to Customer No.");   // DB read per header!
        CustomerEmail := Customer."E-Mail";
    end;
}

// GOOD: Use a joined column via DataItemLink
dataitem(Customer; Customer)
{
    DataItemLink = "No." = field("Sell-to Customer No.");
    column(CustomerEmail; "E-Mail") { }
}

// GOOD alternative: SetLoadFields + single Get in OnPreDataItem
dataitem(SalesHeader; "Sales Header")
{
    trigger OnPreDataItem()
    begin
        CustomerLookup.SetLoadFields("No.", "E-Mail");
    end;
}
```

---

## 8. BCPT — Measuring Performance

The **Business Central Performance Toolkit** runs load tests to identify bottlenecks.

```al
// Create a BCPT test suite via page "BCPT Suite"
// Each scenario is a codeunit that runs repeatedly under load

codeunit 50950 "Post Invoice BCPT"
{
    procedure Run(Scenario: Integer)
    var
        SalesHeader: Record "Sales Header";
        LibrarySales: Codeunit "Library - Sales";
        SalesPost: Codeunit "Sales-Post";
    begin
        // Create and post a test invoice
        LibrarySales.CreateSalesInvoice(SalesHeader);
        SalesPost.Run(SalesHeader);
    end;
}
```

---

## 9. Performance Checklist

| Area | Rule |
|---|---|
| Field loading | Always use `SetLoadFields` when not using all fields |
| FlowFields in loops | Use `SetAutoCalcFields` instead of `CalcFields` in loop |
| Large result sets | Use `Query` objects for aggregations |
| Filtering | Always filter with `SetRange`/`SetFilter` before `FindSet` |
| Transactions | Never `Commit` inside a loop |
| Temp tables | Use for intermediate processing (avoid re-reading DB) |
| Locking | Use `ReadIsolation := ReadCommitted` for read-only loops |
| Report datasets | Avoid cross-dataitem record reads; use `DataItemLink` |
| Keys | Add keys for all common filter/sort patterns |
| SIFT | Define `SumIndexFields` for FlowFields with `Sum` CalcFormula |

---

## Further Reading

- [AL Performance Guide](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/performance/performance-developer)
- [SetLoadFields](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/methods-auto/record/record-setloadfields-method)
- [Query Objects](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-query-object)
- [BCPT Overview](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-bcpt-overview)
- [Database Locking](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/performance/performance-work-perf-problem)
