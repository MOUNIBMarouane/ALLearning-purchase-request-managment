# Project Architecture — Structuring Real AL Extensions
> **Difficulty:** Advanced | **Version:** All BC Versions | **Platform:** Both

---

## Overview

A well-structured AL extension is maintainable, testable, extensible, and AppSource-ready. This document defines the architectural blueprint for professional BC extension development.

---

## Recommended Folder Structure

```
MyExtension/
│
├── app.json                          ← Manifest: publisher, version, dependencies
├── AppSourceCop.json                 ← AppSourceCop rules (prefix, countries)
├── .vscode/
│   └── launch.json                   ← BC server connection config
│
├── src/
│   ├── Tables/
│   │   ├── MFGLoyaltyEntry.Table.al
│   │   └── MFGSetup.Table.al
│   │
│   ├── TableExtensions/
│   │   └── CustomerExt.TableExt.al
│   │
│   ├── Enums/
│   │   └── MFGLoyaltyTier.Enum.al
│   │
│   ├── Interfaces/
│   │   └── IDiscountCalc.Interface.al
│   │
│   ├── Codeunits/
│   │   ├── MFGLoyaltyMgt.Codeunit.al       ← Business logic
│   │   ├── MFGLoyaltyEvents.Codeunit.al    ← Event publishers
│   │   ├── MFGLoyaltySubs.Codeunit.al      ← Event subscribers
│   │   └── MFGInstall.Codeunit.al          ← Install/upgrade
│   │
│   ├── Pages/
│   │   ├── MFGLoyaltyCard.Page.al
│   │   ├── MFGLoyaltyList.Page.al
│   │   └── MFGSetupCard.Page.al
│   │
│   ├── PageExtensions/
│   │   └── CustomerCardExt.PageExt.al
│   │
│   ├── Reports/
│   │   ├── MFGLoyaltyStatement.Report.al
│   │   ├── MFGLoyaltyStatement.rdlc
│   │   └── MFGLoyaltyStatement.docx
│   │
│   ├── Queries/
│   │   └── MFGTopCustomers.Query.al
│   │
│   └── Permissions/
│       ├── MFGLoyaltyAdmin.PermSet.al
│       └── MFGLoyaltyView.PermSet.al
│
├── test/                             ← Separate test extension
│   ├── app.json                      ← Depends on both BaseApp and your main app
│   └── src/
│       ├── MFGLoyaltyTests.Codeunit.al
│       └── MFGLoyaltyTestHelper.Codeunit.al
│
└── .github/
    ├── workflows/CICD.yaml
    └── AL-Go-Settings.json
```

---

## Layered Architecture

```
┌───────────────────────────────────────────┐
│              Presentation Layer            │
│   Pages, PageExtensions, Reports          │
│   (UI only — no business logic here)      │
└──────────────────┬────────────────────────┘
                   │
┌──────────────────▼────────────────────────┐
│             Business Logic Layer          │
│   Codeunits (Mgt., Events, Subscribers)   │
│   (All logic, validations, workflows)     │
└──────────────────┬────────────────────────┘
                   │
┌──────────────────▼────────────────────────┐
│               Data Layer                  │
│   Tables, TableExtensions, Enums          │
│   (Data model + field validation only)    │
└───────────────────────────────────────────┘
```

### Rules per Layer

**Presentation Layer (Pages)**
- No business logic — call codeunit procedures
- `OnAction` triggers call management codeunits
- `OnAfterGetRecord` for display-only calculations only

**Business Logic Layer (Codeunits)**
- One codeunit per functional area (e.g., `LoyaltyMgt`, `LoyaltyReporting`)
- Expose `IntegrationEvent` hooks on every non-trivial operation
- Keep procedures single-responsibility

**Data Layer (Tables)**
- Field validation in `OnValidate` triggers
- Call codeunits for complex validations
- No cross-table dependencies in triggers (use events instead)

---

## The Management Codeunit Pattern

Every functional area should have a management codeunit:

```al
codeunit 50000 "MFG Loyalty Mgt."
{
    // PUBLIC API — called by pages and other codeunits
    procedure AddPoints(CustomerNo: Code[20]; Points: Integer)
    var
        IsHandled: Boolean;
    begin
        IsHandled := false;
        Events.OnBeforeAddPoints(CustomerNo, Points, IsHandled);
        if IsHandled then exit;

        ValidatePoints(Points);
        DoAddPoints(CustomerNo, Points);

        Events.OnAfterAddPoints(CustomerNo, Points);
    end;

    procedure RedeemPoints(CustomerNo: Code[20]; Points: Integer)
    begin
        ValidateRedemption(CustomerNo, Points);
        DoRedeemPoints(CustomerNo, Points);
    end;

    // PRIVATE implementation
    local procedure DoAddPoints(CustomerNo: Code[20]; Points: Integer)
    var
        Customer: Record Customer;
    begin
        Customer.LockTable();
        Customer.Get(CustomerNo);
        Customer."Loyalty Points" += Points;
        Customer.Modify(true);
    end;

    local procedure ValidatePoints(Points: Integer)
    begin
        if Points <= 0 then
            Error('Points must be greater than zero. Got: %1', Points);
    end;

    local procedure ValidateRedemption(CustomerNo: Code[20]; Points: Integer)
    var
        Customer: Record Customer;
    begin
        Customer.Get(CustomerNo);
        if Customer."Loyalty Points" < Points then
            Error('Cannot redeem %1 points. Available: %2', Points, Customer."Loyalty Points");
    end;

    var
        Events: Codeunit "MFG Loyalty Events";
}
```

---

## app.json Architecture Decisions

```json
{
  "id": "UNIQUE-GUID-HERE",
  "name": "MFG Loyalty Management",
  "publisher": "MyManufacturer",
  "version": "1.0.0.0",
  "target": "Cloud",                        ← "Cloud" for SaaS/AppSource
  "runtime": "12.0",
  "application": "23.0.0.0",              ← Minimum BC version required
  "platform": "23.0.0.0",
  "idRanges": [{ "from": 50000, "to": 50099 }],
  "resourceExposurePolicy": {
    "allowDebugging": true,               ← Allow downstream debugging
    "allowDownloadingSource": false,      ← Protect source code
    "includeSourceInSymbolFile": false
  },
  "features": ["TranslationFile"],        ← Enable .xlf translation files
  "suppressWarnings": [],
  "dependencies": [
    {
      "id": "63ca2fa4-4f03-4f2b-a480-172fef340d3f",
      "publisher": "Microsoft",
      "name": "System Application",
      "version": "23.0.0.0"
    },
    {
      "id": "437dbf0e-84ff-417a-965d-ed2bb9650972",
      "publisher": "Microsoft",
      "name": "Base Application",
      "version": "23.0.0.0"
    }
  ]
}
```

---

## Extension vs. Per-Tenant vs. AppSource

| Decision Factor | PTE (Per-Tenant) | AppSource App |
|---|---|---|
| Audience | Single customer | Multiple customers |
| AppSourceCop | Not required | Required |
| Entitlements | Not required | Required |
| Object ID range | 50000–99999 | Registered range |
| Testing requirement | Recommended | Required |
| Upgrade codeunit | Recommended | Required |
| Multi-language | Optional | Required |

---

## Further Reading

- [AL Project Setup](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-get-started)
- [App Architecture Best Practices](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-extension-moving-tips)
- [AppSource Technical Checklist](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-checklist-submission)
