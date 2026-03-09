# Security — AL Extension Security Model
> **Difficulty:** Intermediate → Advanced | **Version:** BC20+ | **Platform:** Both

---

## Overview

Security in Business Central is multi-layered. AL developers must understand the permission model, data classification, entitlements, and secure coding patterns to build safe, AppSource-compliant extensions.

---

## 1. Permission Sets

### Defining a Permission Set

```al
permissionset 50000 "MFG LOYALTY ADMIN"
{
    Assignable = true;
    Caption = 'Loyalty Management - Admin';

    Permissions =
        // Table data permissions: R=Read I=Insert M=Modify D=Delete
        tabledata "Customer Loyalty Entry" = RIMD,
        tabledata Customer = RM,              // Read + Modify only

        // Object permissions: X=Execute
        table "Customer Loyalty Entry" = X,
        codeunit "Customer Loyalty Mgt." = X,
        page "Customer Loyalty Entries" = X,
        report "Customer Loyalty Statement" = X;
}

permissionset 50001 "MFG LOYALTY VIEW"
{
    Assignable = true;
    Caption = 'Loyalty Management - View Only';
    IncludedPermissionSets = "MFG LOYALTY ADMIN";   // extend from admin set

    Permissions =
        tabledata "Customer Loyalty Entry" = R;   // override to read-only
}
```

### Permission Set Extensions

```al
// Extend an existing Microsoft permission set
permissionsetextension 50002 "MFG D365 BUS FULL ACCESS Ext"
    extends "D365 BUS FULL ACCESS"
{
    Permissions =
        tabledata "Customer Loyalty Entry" = RIMD,
        codeunit "Customer Loyalty Mgt." = X;
}
```

---

## 2. Entitlements (SaaS / AppSource)

For AppSource apps, **Entitlements** control which BC license types can access your objects.

```al
entitlement "MFG Loyalty - Essential"
{
    Type = PerUserServicePlan;
    Id = 'XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX';  // BC Essential plan ID
    ObjectEntitlements =
        permissionset "MFG LOYALTY ADMIN" = X;
}

entitlement "MFG Loyalty - Premium"
{
    Type = PerUserServicePlan;
    Id = 'YYYYYYYY-YYYY-YYYY-YYYY-YYYYYYYYYYYY';  // BC Premium plan ID
    ObjectEntitlements =
        permissionset "MFG LOYALTY ADMIN" = X;
}
```

---

## 3. Data Classification

**All table fields must have a DataClassification**. This is required for GDPR compliance and AppSource submission.

```al
table 50000 "Customer Loyalty Entry"
{
    DataClassification = CustomerContent;  // default for the whole table

    fields
    {
        field(1; "Entry No."; Integer)
        {
            DataClassification = CustomerContent;
        }
        field(2; "Customer No."; Code[20])
        {
            // Customer number = end-user identifier
            DataClassification = EndUserIdentifiableInformation;
        }
        field(3; "Customer Name"; Text[100])
        {
            DataClassification = EndUserIdentifiableInformation;
        }
        field(4; "Points"; Integer)
        {
            DataClassification = CustomerContent;
        }
        field(5; "IP Address"; Text[50])
        {
            DataClassification = EndUserPseudonymousIdentifiers;
        }
        field(6; "Internal Notes"; Text[2048])
        {
            DataClassification = SystemMetadata;  // internal only, not exported
        }
    }
}
```

### Data Classification Values

| Classification | When to Use |
|---|---|
| `CustomerContent` | Business data created by the customer (orders, invoices, amounts) |
| `EndUserIdentifiableInformation` | Directly identifies a person (name, email, phone) |
| `EndUserPseudonymousIdentifiers` | Indirectly identifies (user IDs, session tokens) |
| `AccountData` | Subscription and billing information |
| `OrganizationIdentifiableInformation` | Identifies the company (company name, address) |
| `SystemMetadata` | Technical metadata (system-generated, not user data) |
| `ToBeClassified` | Temporary — must be resolved before AppSource |

---

## 4. Isolated Storage (Secure Key/Secret Storage)

Never store API keys, passwords, or secrets in AL table fields. Use **Isolated Storage**.

```al
codeunit 50100 "MFG Secret Store"
{
    procedure SaveApiKey(KeyName: Text; KeyValue: Text)
    begin
        if IsolatedStorage.Contains(KeyName, DataScope::Company) then
            IsolatedStorage.Delete(KeyName, DataScope::Company);
        IsolatedStorage.Set(KeyName, KeyValue, DataScope::Company);
    end;

    procedure GetApiKey(KeyName: Text): Text
    var
        KeyValue: Text;
    begin
        if not IsolatedStorage.Get(KeyName, DataScope::Company, KeyValue) then
            Error('Secret "%1" is not configured. Please set it in the setup page.', KeyName);
        exit(KeyValue);
    end;

    procedure DeleteApiKey(KeyName: Text)
    begin
        if IsolatedStorage.Contains(KeyName, DataScope::Company) then
            IsolatedStorage.Delete(KeyName, DataScope::Company);
    end;
}
```

---

## 5. Input Validation

```al
// SAFE: Use SetFilter (BC handles escaping internally)
procedure SearchByName(SearchTerm: Text)
var
    Customer: Record Customer;
begin
    Customer.SetFilter(Name, '@*%1*', SearchTerm);   // safe filter
    Customer.FindSet();
end;

// SAFE: Validate text length before storing
procedure SaveNote(Note: Text)
var
    Entry: Record "My Entry";
begin
    if StrLen(Note) > 2048 then
        Error('Note cannot exceed 2048 characters.');
    Entry.Notes := CopyStr(Note, 1, MaxStrLen(Entry.Notes));
    Entry.Insert();
end;

// SAFE: Validate numeric ranges
procedure SetDiscount(Discount: Decimal)
begin
    if (Discount < 0) or (Discount > 100) then
        Error('Discount must be between 0 and 100. Value: %1', Discount);
end;
```

---

## 6. HTTP Security (External Calls)

```al
// Always validate HTTPS for external calls
procedure CallExternalService(Url: Text)
var
    Client: HttpClient;
    Response: HttpResponseMessage;
begin
    if not Url.StartsWith('https://') then
        Error('Only HTTPS connections are allowed.');

    Client.Get(Url, Response);

    if not Response.IsSuccessStatusCode() then
        Error('External service error: %1 - %2',
            Response.HttpStatusCode(),
            Response.ReasonPhrase());
end;

// Use NavAppSettings or IsolatedStorage for base URLs — never hardcode
procedure GetServiceUrl(): Text
var
    Setup: Record "MFG Integration Setup";
begin
    if not Setup.Get() then
        Error('Integration setup not configured.');
    Setup.TestField("Service URL");
    exit(Setup."Service URL");
end;
```

---

## 7. Security Checklist

Before publishing or delivering any AL extension:

- [ ] All table fields have `DataClassification` set (no `ToBeClassified`)
- [ ] No plain-text passwords or API keys in table fields
- [ ] Secrets stored in `IsolatedStorage`
- [ ] Permission sets defined for all user roles
- [ ] Entitlements defined (for AppSource apps)
- [ ] HTTP calls use HTTPS only
- [ ] Input lengths validated before storing
- [ ] No direct SQL execution (not possible in AL, but verify no DotNet SQL calls)
- [ ] No sensitive data in error messages shown to users
- [ ] `DataClassification` on all temporary table fields too

---

## Further Reading

- [Permissions in AL](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-permissions-on-database-objects)
- [Permission Sets](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-permissionset-object)
- [DataClassification](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-data-classification)
- [Isolated Storage](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-isolated-storage)
- [Entitlements](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-entitlement-object)
