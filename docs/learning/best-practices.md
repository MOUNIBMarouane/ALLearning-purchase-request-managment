# Best Practices — Professional AL Development
> **Difficulty:** Intermediate → Advanced | **Version:** All BC Versions | **Platform:** Both

---

## Overview

This document captures the industry-standard best practices for writing production-quality AL code. Following these patterns is required for AppSource certification and professional BC development.

---

## 1. Naming Conventions

### Objects
```al
// Tables: singular noun, no abbreviations
table 50000 "Customer Loyalty Entry"      // GOOD
table 50000 "CustLoyEnt"                  // BAD

// Codeunits: describe what it does
codeunit 50010 "Customer Loyalty Mgt."    // GOOD — Management suffix
codeunit 50011 "Customer Loyalty Events"  // GOOD — Events publisher
codeunit 50012 "Customer Loyalty Install" // GOOD — Install codeunit

// Pages: reflect the table/usage
page 50020 "Customer Loyalty Entries"    // list page
page 50021 "Customer Loyalty Entry Card" // card page

// Reports: describe the output
report 50030 "Customer Loyalty Statement"

// Enums: describe the value domain
enum 50040 "Loyalty Tier"

// Prefix rule (required for AppSource)
// All custom objects must start with your registered prefix
table 50000 "MFG Customer Loyalty Entry"  // MFG = your prefix
```

### Fields and Variables
```al
// Field names: title case, descriptive
field(1; "Entry No."; Integer) { }           // GOOD
field(2; "Customer No."; Code[20]) { }       // GOOD
field(3; "Loyalty Pts"; Integer) { }         // BAD — abbreviated

// Variables: PascalCase for parameters and globals
procedure Process(CustomerNo: Code[20]; Amount: Decimal)
var
    Customer: Record Customer;               // record = type name
    LoyaltyMgt: Codeunit "Loyalty Mgt.";

// Local variables: camelCase
var
    totalAmount: Decimal;
    isProcessed: Boolean;
    lineCount: Integer;
```

---

## 2. Object Design Rules

### Separation of Concerns
```al
// BAD: Business logic inside table trigger
table 50000 "Sales Order"
{
    trigger OnInsert()
    var
        InventoryMgt: Codeunit "Inventory Management";
        EmailMgt: Codeunit "Email Management";
    begin
        // 30 lines of logic directly in trigger
        InventoryMgt.ReserveStock(Rec);
        EmailMgt.SendOrderConfirmation(Rec);
    end;
}

// GOOD: Table trigger calls a codeunit
table 50000 "Sales Order"
{
    trigger OnInsert()
    var
        SalesOrderMgt: Codeunit "Sales Order Mgt.";
    begin
        SalesOrderMgt.OnInsertSalesOrder(Rec);
    end;
}

// The codeunit handles the logic
codeunit 50000 "Sales Order Mgt."
{
    procedure OnInsertSalesOrder(var SalesOrder: Record "Sales Order")
    begin
        ReserveStock(SalesOrder);
        SendConfirmation(SalesOrder);
    end;
}
```

### Use IsHandled Pattern for Extensibility
```al
procedure ProcessPayment(var SalesHeader: Record "Sales Header")
var
    IsHandled: Boolean;
begin
    IsHandled := false;
    OnBeforeProcessPayment(SalesHeader, IsHandled);
    if IsHandled then exit;

    // default payment processing
    DoDefaultProcessPayment(SalesHeader);

    OnAfterProcessPayment(SalesHeader);
end;

[IntegrationEvent(false, false)]
local procedure OnBeforeProcessPayment(
    var SalesHeader: Record "Sales Header";
    var IsHandled: Boolean)
begin
end;

[IntegrationEvent(false, false)]
local procedure OnAfterProcessPayment(
    var SalesHeader: Record "Sales Header")
begin
end;
```

---

## 3. Record Handling Best Practices

```al
// ALWAYS initialize before insert
Customer.Init();                    // sets default values
Customer."No." := GetNextNo();
Customer.Insert(true);              // true = run OnInsert trigger

// ALWAYS use Get() and check return value
if not Customer.Get(CustomerNo) then
    Error('Customer %1 does not exist.', CustomerNo);

// Use SetLoadFields for partial record reads (performance)
Customer.SetLoadFields("No.", "Name", "Balance (LCY)");
if Customer.FindSet() then
    repeat
        // Only Name and Balance loaded — faster
    until Customer.Next() = 0;

// Lock records when you intend to modify in the same transaction
Customer.LockTable();
Customer.Get(CustomerNo);
Customer.Balance += Amount;
Customer.Modify();

// Use FindSet() correctly
SalesLine.SetRange("Document No.", OrderNo);
if SalesLine.FindSet() then
    repeat
        ProcessLine(SalesLine);
    until SalesLine.Next() = 0;

// ModifyAll for bulk updates (much faster than loop + Modify)
SalesLine.SetRange("Document No.", OrderNo);
SalesLine.ModifyAll("Status", SalesLine.Status::Released, true);

// DeleteAll for bulk deletes
TempEntry.SetRange("Batch No.", BatchNo);
TempEntry.DeleteAll(true);
```

---

## 4. Error Handling Patterns

```al
// User-facing validation errors — use Error()
procedure ValidateAmount(Amount: Decimal)
begin
    if Amount <= 0 then
        Error('Amount must be greater than zero. Current value: %1.', Amount);
end;

// Field validation — use TestField() or FieldError()
procedure ValidateHeader(SalesHeader: Record "Sales Header")
begin
    SalesHeader.TestField("Sell-to Customer No.");      // errors if empty
    SalesHeader.TestField("Posting Date");
    if SalesHeader.Amount <= 0 then
        SalesHeader.FieldError(Amount, 'must be greater than zero');
end;

// Confirmation dialogs
procedure DeleteEntries()
begin
    if not Confirm('This will delete all entries. Are you sure?', false) then
        exit;
    // proceed with delete
end;

// Graceful error recovery with TryFunction
[TryFunction]
local procedure TrySendEmail(EmailMessage: Codeunit "Email Message"): Boolean
var
    Email: Codeunit Email;
begin
    Email.Send(EmailMessage, Enum::"Email Scenario"::Default);
end;

procedure SendEmailSafely(EmailMessage: Codeunit "Email Message")
begin
    if not TrySendEmail(EmailMessage) then
        LogError(StrSubstNo('Email failed: %1', GetLastErrorText()));
end;
```

---

## 5. Performance Best Practices

```al
// BAD: CalcFields inside a loop
Customer.FindSet();
repeat
    Customer.CalcFields("Balance (LCY)");   // N database calls
until Customer.Next() = 0;

// GOOD: Use SetAutoCalcFields once
Customer.SetAutoCalcFields("Balance (LCY)");
Customer.FindSet();
repeat
    // Balance is auto-calculated efficiently
until Customer.Next() = 0;

// Use partial records when you don't need all fields
Customer.SetLoadFields("No.", "Name");    // only load what you need
Customer.FindSet();

// Use Count() instead of FindSet for counting
TotalRecords := Customer.Count();

// Use SetRange/SetFilter before FindSet
// GOOD
SalesLine.SetRange("Document No.", HeaderNo);
SalesLine.SetRange("Type", SalesLine.Type::Item);
SalesLine.FindSet();

// BAD
SalesLine.FindSet();
repeat
    if (SalesLine."Document No." = HeaderNo) and
       (SalesLine.Type = SalesLine.Type::Item) then
        // filter in AL code = slow
until SalesLine.Next() = 0;

// Commit rarely — large transactions are OK
// BAD: Commit in a loop
for i := 1 to 1000 do begin
    InsertEntry(i);
    Commit();     // 1000 database transactions!
end;

// GOOD: Single transaction
for i := 1 to 1000 do
    InsertEntry(i);
Commit();         // 1 transaction
```

---

## 6. Security Best Practices

```al
// Always declare DataClassification on table fields
field(1; "Customer Name"; Text[100])
{
    DataClassification = CustomerContent;    // REQUIRED
}

field(2; "SSN"; Text[20])
{
    DataClassification = EndUserIdentifiableInformation;  // PII!
}

// Use permission sets (not direct permission grants)
permissionset 50000 "MFG LOYALTY"
{
    Assignable = true;
    Caption = 'Loyalty Management';
    Permissions =
        tabledata "Customer Loyalty Entry" = RIMD,
        codeunit "Customer Loyalty Mgt." = X;
}

// Validate user input before using in queries
procedure SearchCustomer(SearchText: Text)
var
    Customer: Record Customer;
begin
    // Safe: SetFilter handles special characters
    Customer.SetFilter(Name, '@*' + SearchText + '*');
    Customer.FindSet();
end;

// Never store passwords in plain text
// Use the isolated storage for sensitive data
procedure StoreApiKey(ServiceName: Text; ApiKey: Text)
var
    IsolatedStorage: Codeunit "Isolated Storage";
begin
    IsolatedStorage.Set(ServiceName, ApiKey, DataScope::Company);
end;

procedure GetApiKey(ServiceName: Text): Text
var
    IsolatedStorage: Codeunit "Isolated Storage";
    ApiKey: Text;
begin
    if IsolatedStorage.Get(ServiceName, DataScope::Company, ApiKey) then
        exit(ApiKey);
    Error('API key not configured for service: %1', ServiceName);
end;
```

---

## 7. Upgrade and Obsolescence Patterns

```al
// Mark deprecated fields — never delete immediately
field(5; "Old Field Name"; Text[50])
{
    ObsoleteState = Pending;
    ObsoleteReason = 'Use "New Field Name" instead.';
    ObsoleteTag = '23.0';
    DataClassification = CustomerContent;
}

// After one major version, move to Removed
field(5; "Old Field Name"; Text[50])
{
    ObsoleteState = Removed;
    ObsoleteReason = 'Replaced by "New Field Name" in version 23.0.';
    ObsoleteTag = '24.0';
}

// Install/Upgrade codeunit
codeunit 50099 "MFG Install"
{
    Subtype = Install;

    trigger OnInstallAppPerCompany()
    begin
        SetupDefaultData();
    end;

    trigger OnUpgradePerCompany()
    begin
        MigrateOldData();
    end;
}
```

---

## 8. Code Review Checklist

Before merging any AL code, verify:

- [ ] All objects have the required publisher prefix
- [ ] All table fields have `DataClassification`
- [ ] No business logic in table triggers (use codeunits)
- [ ] All public procedures have `ToolTip` on page fields
- [ ] All page fields have `ApplicationArea`
- [ ] No `Message()` or `Confirm()` calls in non-interactive code paths
- [ ] All record loops use `FindSet()`+`repeat..until`
- [ ] `CalcFields` not called inside loops
- [ ] `Commit()` not called inside loops
- [ ] All new features have `IntegrationEvent` hooks
- [ ] Tests cover the happy path and at least one error path
- [ ] No hardcoded strings — use `Label` variables
- [ ] All sensitive data uses `IsolatedStorage` or proper encryption

---

## Further Reading

- [AL Best Practices](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-best-practices-checklist)
- [AppSource Technical Validation](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-checklist-submission)
- [DataClassification Reference](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-data-classification)
- [Performance in AL](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/performance/performance-developer)
