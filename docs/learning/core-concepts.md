# Core Concepts — AL Language Deep Dive
> **Difficulty:** Beginner → Intermediate | **Version:** All BC Versions | **Platform:** Both

---

## Overview

This document covers the foundational concepts of AL that every developer must know before building extensions. It covers data types, variables, control flow, all object types, triggers, and the record model.

---

## 1. Data Types

AL is strongly typed. Every variable, field, and parameter has a specific type.

### Primitive Types

| Type | Description | Example |
|---|---|---|
| `Integer` | 32-bit integer (-2,147,483,647 to 2,147,483,647) | `5`, `-100` |
| `BigInteger` | 64-bit integer | `9999999999` |
| `Decimal` | Decimal number (up to 18 decimal digits) | `3.14`, `1000.00` |
| `Boolean` | True or false | `true`, `false` |
| `Text[n]` | Fixed max-length string (max 2048) | `'Hello'` |
| `Code[n]` | Uppercase string, used for keys/codes | `'CUST-001'` |
| `Date` | Calendar date | `20240101D` |
| `Time` | Time of day | `120000T` |
| `DateTime` | Combined date+time | `CreateDateTime(Today, Time)` |
| `Duration` | Time difference in milliseconds | |
| `Char` | Single character | |
| `Byte` | Single byte (0–255) | |
| `Option` | Deprecated — use `Enum` instead | |

### Complex Types

| Type | Description |
|---|---|
| `Record` | Reference to a database table row |
| `RecordRef` | Dynamic reference to any table record |
| `FieldRef` | Reference to a field in a RecordRef |
| `Codeunit` | Reference to a codeunit instance |
| `Page` | Reference to a page object |
| `Report` | Reference to a report object |
| `Query` | Reference to a query object |
| `XmlPort` | Reference to an XMLport object |
| `List of [T]` | Generic list (like array) |
| `Dictionary of [K, V]` | Key-value map |
| `Array[n] of T` | Fixed-size array |
| `JsonObject` | JSON object |
| `JsonArray` | JSON array |
| `JsonToken` | JSON token (value, object, or array) |
| `HttpClient` | HTTP request client |
| `TextBuilder` | Efficient string builder |

---

## 2. Variables

### Declaration

```al
var
    CustomerName: Text[100];
    TotalAmount: Decimal;
    IsActive: Boolean;
    EntryDate: Date;
    CustomerRec: Record Customer;
    Counter: Integer;
    MyList: List of [Text[100]];
    MyDict: Dictionary of [Code[20], Integer];
```

### Scope Rules

| Scope | Keyword | Accessible From |
|---|---|---|
| Local | `var` inside `procedure` | That procedure only |
| Global | `var` at object level | All procedures in the object |
| Parameter | In procedure signature | That procedure only |

```al
// Object-level (global) variable
var
    GlobalCounter: Integer;   // accessible from all procedures in this object

procedure MyProcedure()
var
    LocalText: Text[100];     // only accessible inside MyProcedure
begin
    LocalText := 'Hello';
    GlobalCounter += 1;
end;
```

### Constants (Labels)

```al
var
    WelcomeMsg: Label 'Welcome to Business Central!';
    ErrorMsg: Label 'The record %1 was not found.', Comment = '%1 = record identifier';
```

---

## 3. Operators

### Arithmetic
```al
Result := A + B;      // Addition
Result := A - B;      // Subtraction
Result := A * B;      // Multiplication
Result := A / B;      // Division (Decimal result)
Result := A DIV B;    // Integer division
Result := A MOD B;    // Modulo (remainder)
```

### Comparison
```al
A = B     // Equal
A <> B    // Not equal
A < B     // Less than
A > B     // Greater than
A <= B    // Less than or equal
A >= B    // Greater than or equal
```

### Logical
```al
A AND B   // Logical AND
A OR B    // Logical OR
NOT A     // Logical NOT
```

### String Concatenation
```al
FullName := FirstName + ' ' + LastName;
```

---

## 4. Control Flow

### If / Else If / Else
```al
if Amount > 1000 then
    Message('High amount')
else if Amount > 100 then
    Message('Medium amount')
else
    Message('Low amount');
```

### Case Statement
```al
case Status of
    Status::Open:
        ProcessOpen();
    Status::Released:
        ProcessReleased();
    Status::Closed:
        Error('Cannot modify a closed record.');
    else
        Error('Unknown status: %1', Status);
end;
```

### While Loop
```al
while Counter < 10 do begin
    Counter += 1;
    // ... do work
end;
```

### Repeat Until
```al
repeat
    Counter += 1;
until Counter >= 10;
```

### For Loop
```al
for i := 1 to 10 do begin
    // executes 10 times (i = 1, 2, ..., 10)
end;

for i := 10 downto 1 do begin
    // counts down from 10 to 1
end;
```

### ForEach (on collections)
```al
var
    MyList: List of [Text[100]];
    Item: Text[100];
begin
    foreach Item in MyList do
        Message(Item);
end;
```

---

## 5. Procedures

```al
// Public procedure (accessible from other objects)
procedure CalculateTotal(Quantity: Integer; UnitPrice: Decimal): Decimal
var
    Total: Decimal;
begin
    Total := Quantity * UnitPrice;
    exit(Total);   // return value
end;

// Local procedure (only accessible within this object)
local procedure ValidateAmount(Amount: Decimal)
begin
    if Amount < 0 then
        Error('Amount cannot be negative. Current value: %1', Amount);
end;

// Internal procedure (accessible within the same extension)
internal procedure GetNextEntryNo(): Integer
var
    MyTable: Record "My Table";
begin
    MyTable.ReadIsolation := IsolationLevel::ReadUncommitted;
    if MyTable.FindLast() then
        exit(MyTable."Entry No." + 1);
    exit(1);
end;
```

---

## 6. The Record Model — Working with Database Tables

The record model is the heart of AL. Every database table is accessed through a `Record` variable.

### CRUD Operations

```al
var
    Customer: Record Customer;
begin
    // ─── CREATE ───
    Customer.Init();                      // Initialize record with default values
    Customer."No." := 'CUST-999';
    Customer.Name := 'Test Customer';
    Customer.Insert(true);                // true = run OnInsert trigger

    // ─── READ ─── (by primary key)
    if Customer.Get('CUST-001') then
        Message('Found: %1', Customer.Name)
    else
        Message('Customer not found.');

    // ─── UPDATE ───
    Customer.Get('CUST-001');
    Customer.Name := 'Updated Name';
    Customer.Modify(true);                // true = run OnModify trigger

    // ─── DELETE ───
    Customer.Get('CUST-001');
    Customer.Delete(true);                // true = run OnDelete trigger
end;
```

### Filtering and Finding Records

```al
var
    SalesLine: Record "Sales Line";
begin
    // Set filters
    SalesLine.SetRange("Document Type", SalesLine."Document Type"::Order);
    SalesLine.SetRange("Document No.", 'SO-001');
    SalesLine.SetFilter(Quantity, '>%1', 0);

    // Find all matching records
    if SalesLine.FindSet() then
        repeat
            // Process each record
            Message('Line: %1, Item: %2, Qty: %3',
                SalesLine."Line No.",
                SalesLine."No.",
                SalesLine.Quantity);
        until SalesLine.Next() = 0;

    // Find first/last
    if SalesLine.FindFirst() then
        Message('First line: %1', SalesLine."Line No.");

    if SalesLine.FindLast() then
        Message('Last line: %1', SalesLine."Line No.");

    // Count records
    Message('Total lines: %1', SalesLine.Count());
end;
```

### CalcFields (FlowFields)

```al
var
    Customer: Record Customer;
begin
    Customer.Get('CUST-001');
    Customer.CalcFields("Balance (LCY)", "Outstanding Orders (LCY)");
    Message('Balance: %1', Customer."Balance (LCY)");
end;
```

---

## 7. Object Types Deep Dive

### Table Object

```al
table 50000 "Product Category"
{
    Caption = 'Product Category';
    DataClassification = CustomerContent;
    DrillDownPageId = "Product Category List";
    LookupPageId = "Product Category List";

    fields
    {
        field(1; "Code"; Code[20])
        {
            Caption = 'Code';
            NotBlank = true;
        }
        field(2; "Description"; Text[100])
        {
            Caption = 'Description';
        }
        field(3; "Parent Code"; Code[20])
        {
            Caption = 'Parent Code';
            TableRelation = "Product Category".Code;
        }
        // FlowField: calculated, not stored
        field(4; "No. of Items"; Integer)
        {
            Caption = 'No. of Items';
            FieldClass = FlowField;
            CalcFormula = count(Item where("Item Category Code" = field(Code)));
            Editable = false;
        }
    }

    keys
    {
        key(PK; Code) { Clustered = true; }
    }

    trigger OnInsert()
    begin
        ValidateCode();
    end;

    trigger OnModify()
    begin
        ValidateCode();
    end;

    local procedure ValidateCode()
    begin
        if "Code" = '' then
            FieldError("Code", 'Code cannot be blank.');
    end;
}
```

### Table Extension

```al
tableextension 50001 "Customer Ext" extends Customer
{
    fields
    {
        field(50000; "Loyalty Points"; Integer)
        {
            Caption = 'Loyalty Points';
            DataClassification = CustomerContent;
            MinValue = 0;
        }
        field(50001; "VIP Customer"; Boolean)
        {
            Caption = 'VIP Customer';
            DataClassification = CustomerContent;
        }
    }
}
```

### Page Object

```al
page 50000 "Product Category Card"
{
    Caption = 'Product Category Card';
    PageType = Card;
    SourceTable = "Product Category";
    UsageCategory = Documents;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';
                field("Code"; Rec."Code")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the category code.';
                }
                field("Description"; Rec."Description")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the category description.';
                }
                field("No. of Items"; Rec."No. of Items")
                {
                    ApplicationArea = All;
                    ToolTip = 'Shows the number of items in this category.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ShowItems)
            {
                Caption = 'Show Items';
                ApplicationArea = All;
                Image = Item;
                trigger OnAction()
                var
                    Item: Record Item;
                    ItemList: Page "Item List";
                begin
                    Item.SetRange("Item Category Code", Rec.Code);
                    ItemList.SetTableView(Item);
                    ItemList.RunModal();
                end;
            }
        }
    }
}
```

### Codeunit Object

```al
codeunit 50000 "Loyalty Points Mgt."
{
    procedure AddPoints(CustomerNo: Code[20]; Points: Integer)
    var
        Customer: Record Customer;
    begin
        Customer.Get(CustomerNo);
        Customer."Loyalty Points" += Points;
        Customer.Modify(true);

        if Customer."Loyalty Points" >= 1000 then
            SetVIPStatus(CustomerNo, true);
    end;

    procedure RedeemPoints(CustomerNo: Code[20]; Points: Integer)
    var
        Customer: Record Customer;
    begin
        Customer.Get(CustomerNo);
        if Customer."Loyalty Points" < Points then
            Error('Insufficient loyalty points. Available: %1, Requested: %2',
                Customer."Loyalty Points", Points);

        Customer."Loyalty Points" -= Points;
        Customer.Modify(true);
    end;

    local procedure SetVIPStatus(CustomerNo: Code[20]; IsVIP: Boolean)
    var
        Customer: Record Customer;
    begin
        Customer.Get(CustomerNo);
        Customer."VIP Customer" := IsVIP;
        Customer.Modify(true);
    end;
}
```

### Report Object

```al
report 50000 "Customer Loyalty Report"
{
    Caption = 'Customer Loyalty Report';
    UsageCategory = ReportsAndAnalysis;
    ApplicationArea = All;
    DefaultRenderingLayout = RDLCLayout;

    dataset
    {
        dataitem(Customer; Customer)
        {
            RequestFilterFields = "No.", "Customer Posting Group";
            column(CustomerNo; "No.") { }
            column(CustomerName; Name) { }
            column(LoyaltyPoints; "Loyalty Points") { }
            column(VIPCustomer; "VIP Customer") { }
            column(CompanyName; CompanyName()) { }
            column(ReportDate; Today()) { }
        }
    }

    rendering
    {
        layout(RDLCLayout)
        {
            Type = RDLC;
            LayoutFile = 'Reports/CustomerLoyaltyReport.rdlc';
        }
        layout(WordLayout)
        {
            Type = Word;
            LayoutFile = 'Reports/CustomerLoyaltyReport.docx';
        }
    }
}
```

---

## 8. Triggers

Triggers are event handlers that fire automatically when specific actions happen.

### Table Triggers

| Trigger | When It Fires |
|---|---|
| `OnInsert` | Before a new record is inserted |
| `OnModify` | Before a record is modified |
| `OnDelete` | Before a record is deleted |
| `OnRename` | Before a record's primary key is changed |
| `OnValidate` | When a field's value is validated (per field) |
| `OnLookup` | When a lookup field is triggered |

### Page Triggers

| Trigger | When It Fires |
|---|---|
| `OnOpenPage` | Page opens |
| `OnClosePage` | Page closes |
| `OnAfterGetRecord` | After each record is retrieved |
| `OnNewRecord` | When a new record is created on the page |
| `OnInsertRecord` | Before record is inserted from page |
| `OnModifyRecord` | Before record is modified from page |
| `OnDeleteRecord` | Before record is deleted from page |
| `OnQueryClosePage` | Before page closes (can cancel) |

### Report Triggers

| Trigger | When It Fires |
|---|---|
| `OnPreReport` | Before the report runs |
| `OnPostReport` | After the report finishes |
| `OnPreDataItem` | Before processing each data item |
| `OnPostDataItem` | After processing each data item |
| `OnAfterGetRecord` | For each record in a data item |

---

## 9. Error Handling

```al
// Simple error (stops execution)
Error('Something went wrong: %1', ErrorDescription);

// Field-specific error
Customer.TestField("Name");        // errors if Name is empty
Customer.FieldError("Amount", 'must be positive');

// Confirm dialog
if not Confirm('Are you sure you want to delete?', false) then
    exit;

// Try function (catch errors)
if not TryInsertCustomer(Customer) then begin
    Message('Insert failed: %1', GetLastErrorText());
    ClearLastError();
end;

[TryFunction]
local procedure TryInsertCustomer(var Customer: Record Customer): Boolean
begin
    Customer.Insert(true);
end;
```

---

## Common Mistakes

| Mistake | Issue | Fix |
|---|---|---|
| `SalesLine.FindSet()` without `repeat..until` | Processes only the first record | Always use `FindSet()` with `repeat..until SalesLine.Next() = 0` |
| Calling `CalcFields` in a loop | Massive performance hit | Call outside the loop or use a `Query` object |
| Using `Option` type for new fields | Deprecated pattern, hard to extend | Use `Enum` objects instead |
| Not calling `Init()` before `Insert()` | Default values not set | Always call `Rec.Init()` before setting values |
| Modifying inside `FindSet()` without `MODIFYALL` | Lock issues | Use `FindSet(true)` for locking or use `ModifyAll` |

---

## Exercises

### Exercise 1 — Variables and Control Flow
Create a codeunit with a procedure that:
1. Accepts an integer `Score` as parameter
2. Returns a `Text` grade: A (90+), B (80–89), C (70–79), D (60–69), F (<60)
3. Uses a `case` statement

### Exercise 2 — Record Operations
Create a codeunit that:
1. Creates 5 records in your "Learning Log" table (from the Language Overview exercise)
2. Reads them back and displays them using `Message()`
3. Updates the "Notes" field on all records where Difficulty = Advanced
4. Deletes records older than 30 days

### Exercise 3 — Report Object
Create a simple report that lists all items from your Learning Log table, showing Topic, Date Studied, and Difficulty.

---

## Further Reading

- [AL Data Types](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/methods-auto/library)
- [Working with AL Tables](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-table-object)
- [Page Object Reference](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-page-object)
- [AL Codeunit](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-codeunit-object)
- [Report Object](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-object)
