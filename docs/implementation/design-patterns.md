# Design Patterns — Proven AL Extension Patterns
> **Difficulty:** Advanced | **Version:** BC20+ | **Platform:** Both

---

## Overview

These are the recurring design patterns used by experienced AL developers. Mastering them will make your extensions extensible, maintainable, and professional.

---

## 1. Publisher-Subscriber Pattern (Events)

**Problem:** You want other extensions to react to your events without modifying your code.

```al
// Publisher: defines the hooks
codeunit 50010 "Order Events"
{
    [IntegrationEvent(false, false)]
    procedure OnBeforeCreateOrder(var SalesHeader: Record "Sales Header"; var IsHandled: Boolean)
    begin end;

    [IntegrationEvent(false, false)]
    procedure OnAfterCreateOrder(var SalesHeader: Record "Sales Header")
    begin end;
}

// Core logic: calls events at key points
codeunit 50011 "Order Mgt."
{
    procedure CreateOrder(CustomerNo: Code[20]): Code[20]
    var
        SalesHeader: Record "Sales Header";
        IsHandled: Boolean;
        Events: Codeunit "Order Events";
    begin
        SalesHeader.Init();
        SalesHeader."Document Type" := SalesHeader."Document Type"::Order;
        SalesHeader."Sell-to Customer No." := CustomerNo;

        Events.OnBeforeCreateOrder(SalesHeader, IsHandled);
        if not IsHandled then
            SalesHeader.Insert(true);

        Events.OnAfterCreateOrder(SalesHeader);
        exit(SalesHeader."No.");
    end;
}

// Subscriber in a DIFFERENT extension
codeunit 50100 "Warehouse Order Subscriber"
{
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Order Events",
        'OnAfterCreateOrder', '', false, false)]
    local procedure CreateWarehouseRequest(var SalesHeader: Record "Sales Header")
    begin
        CreateWarehousePickRequest(SalesHeader);
    end;
}
```

---

## 2. Strategy Pattern (Interfaces)

**Problem:** You have multiple algorithms for the same operation and want to swap them dynamically.

```al
// Define the contract
interface "IPricingStrategy"
{
    procedure GetPrice(ItemNo: Code[20]; Quantity: Decimal): Decimal;
}

// Multiple implementations
codeunit 50200 "Standard Pricing" implements "IPricingStrategy"
{
    procedure GetPrice(ItemNo: Code[20]; Quantity: Decimal): Decimal
    var
        Item: Record Item;
    begin
        Item.Get(ItemNo);
        exit(Item."Unit Price");
    end;
}

codeunit 50201 "Volume Pricing" implements "IPricingStrategy"
{
    procedure GetPrice(ItemNo: Code[20]; Quantity: Decimal): Decimal
    var
        Item: Record Item;
        BasePrice: Decimal;
    begin
        Item.Get(ItemNo);
        BasePrice := Item."Unit Price";
        if Quantity >= 100 then exit(BasePrice * 0.85);
        if Quantity >= 50 then exit(BasePrice * 0.90);
        if Quantity >= 10 then exit(BasePrice * 0.95);
        exit(BasePrice);
    end;
}

// Enum binds values to implementations
enum 50200 "Pricing Strategy" implements "IPricingStrategy"
{
    Extensible = true;
    value(0; Standard)
    {
        Implementation = "IPricingStrategy" = "Standard Pricing";
    }
    value(1; Volume)
    {
        Implementation = "IPricingStrategy" = "Volume Pricing";
    }
}

// Usage: polymorphic dispatch
procedure CalculateLinePrice(Strategy: Enum "Pricing Strategy"; ItemNo: Code[20]; Qty: Decimal): Decimal
var
    Calc: Interface "IPricingStrategy";
begin
    Calc := Strategy;
    exit(Calc.GetPrice(ItemNo, Qty));
end;
```

---

## 3. Repository Pattern (Data Access Abstraction)

**Problem:** Concentrate all data access logic for a table in one place.

```al
codeunit 50300 "Customer Repository"
{
    procedure GetByNo(CustomerNo: Code[20]; var Customer: Record Customer): Boolean
    begin
        exit(Customer.Get(CustomerNo));
    end;

    procedure FindActive(var Customer: Record Customer)
    begin
        Customer.SetRange(Blocked, Customer.Blocked::" ");
        Customer.SetLoadFields("No.", Name, "E-Mail", "Balance (LCY)");
    end;

    procedure FindVIP(var Customer: Record Customer)
    begin
        Customer.SetRange("VIP Customer", true);
        Customer.SetRange(Blocked, Customer.Blocked::" ");
    end;

    procedure GetBalance(CustomerNo: Code[20]): Decimal
    var
        Customer: Record Customer;
    begin
        Customer.SetLoadFields("No.");
        Customer.Get(CustomerNo);
        Customer.CalcFields("Balance (LCY)");
        exit(Customer."Balance (LCY)");
    end;

    procedure Save(var Customer: Record Customer)
    begin
        if Customer."No." = '' then
            Customer.Insert(true)
        else
            Customer.Modify(true);
    end;
}
```

---

## 4. Facade Pattern (Simplifying Complex APIs)

**Problem:** You have complex multi-step operations that should be called with one line.

```al
codeunit 50400 "Sales Order Facade"
{
    // One call creates a complete order with lines
    procedure CreateOrderWithLines(
        CustomerNo: Code[20];
        var OrderLines: Record "Temp Order Line" temporary): Code[20]
    var
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        LibrarySales: Codeunit "Sales-Header Mgt.";
        OrderNo: Code[20];
    begin
        // Create header
        SalesHeader.Init();
        SalesHeader."Document Type" := SalesHeader."Document Type"::Order;
        SalesHeader.Validate("Sell-to Customer No.", CustomerNo);
        SalesHeader.Insert(true);

        // Create lines from temp table
        OrderLines.Reset();
        if OrderLines.FindSet() then
            repeat
                SalesLine.Init();
                SalesLine."Document Type" := SalesHeader."Document Type";
                SalesLine."Document No." := SalesHeader."No.";
                SalesLine."Line No." := GetNextLineNo(SalesHeader."No.");
                SalesLine.Validate(Type, SalesLine.Type::Item);
                SalesLine.Validate("No.", OrderLines."Item No.");
                SalesLine.Validate(Quantity, OrderLines.Quantity);
                SalesLine.Insert(true);
            until OrderLines.Next() = 0;

        exit(SalesHeader."No.");
    end;
}
```

---

## 5. Observer Pattern via Manual EventSubscriberInstance

For test scenarios or conditional subscriptions:

```al
codeunit 50500 "Conditional Subscriber"
{
    EventSubscriberInstance = Manual;   // not auto-registered; must be bound manually

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Order Events",
        'OnAfterCreateOrder', '', false, false)]
    local procedure HandleOrderCreated(var SalesHeader: Record "Sales Header")
    begin
        // Only active when explicitly bound
        LogOrderCreation(SalesHeader."No.");
    end;
}

// Bind/unbind programmatically
procedure ProcessWithLogging(CustomerNo: Code[20])
var
    OrderMgt: Codeunit "Order Mgt.";
    LogSubscriber: Codeunit "Conditional Subscriber";
begin
    BindSubscription(LogSubscriber);    // activate logging
    OrderMgt.CreateOrder(CustomerNo);
    UnbindSubscription(LogSubscriber);  // deactivate after use
end;
```

---

## 6. Setup Table Pattern

Every extension module should have a setup table for configuration:

```al
table 50001 "MFG Loyalty Setup"
{
    Caption = 'Loyalty Setup';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
            DataClassification = CustomerContent;
        }
        field(2; "Max Points Per Year"; Integer)
        {
            Caption = 'Max Points Per Year';
            DataClassification = CustomerContent;
            MinValue = 0;
        }
        field(3; "VIP Threshold"; Integer)
        {
            Caption = 'VIP Threshold';
            DataClassification = CustomerContent;
        }
        field(4; "Email On Tier Change"; Boolean)
        {
            Caption = 'Email On Tier Change';
            DataClassification = CustomerContent;
        }
    }

    keys
    {
        key(PK; "Primary Key") { Clustered = true; }
    }

    procedure GetSetup(): Record "MFG Loyalty Setup"
    var
        Setup: Record "MFG Loyalty Setup";
    begin
        if not Setup.Get() then
            Error('Loyalty Setup has not been configured. Please open the Loyalty Setup page.');
        exit(Setup);
    end;
}
```

---

## Further Reading

- [AL Design Patterns (community)](https://github.com/microsoft/BCApps)
- [Integration Events](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-integration-event-example)
- [AL Interfaces](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-interfaces-in-al)
