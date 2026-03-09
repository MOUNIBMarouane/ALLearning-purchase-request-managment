# Example Projects — Real BC Extension Ideas
> **Difficulty:** Intermediate → Advanced | **Version:** BC20+ | **Platform:** Both

---

## Overview

These are complete, real-world project ideas to build as you master AL. Each project is sized to match a learning phase.

---

## Project 1 — Customer Loyalty Program [Intermediate]

**Goal:** Add a loyalty points system to BC customers.

**Objects Required:**
- `table 50000 "Loyalty Entry"` — log of point transactions
- `tableextension` on Customer — add `Loyalty Points`, `Loyalty Tier` fields
- `codeunit "Loyalty Mgt."` — add/redeem points, tier updates
- `page "Loyalty Entries"` — subpage on Customer Card
- `report "Loyalty Statement"` — RDLC report showing points history
- `permissionset` — two levels: view and admin

**Key Learning:**
- Table extensions + FlowFields
- Codeunit management pattern
- Events for tier change notifications
- RDLC report with grouping

---

## Project 2 — Custom Invoice with Company Logo [Intermediate]

**Goal:** Replace the standard sales invoice layout with a branded design.

**Objects Required:**
- `reportextension` extending `"Standard Sales - Invoice"`
- Custom RDLC layout with company logo, color header, footer with bank details
- Setup table for bank details and logo path

**Key Learning:**
- Report extensions
- RDLC layout design in Report Builder
- Company information integration
- Custom rendering

---

## Project 3 — Item Expiry Date Tracking [Intermediate]

**Goal:** Track expiry dates on item lot numbers and generate expiry reports.

**Objects Required:**
- `tableextension` on `"Lot No. Information"` — add `Expiry Date`
- `codeunit "Expiry Check Mgt."` — scan for expiring lots
- `page "Expiring Items"` — dashboard with alert
- `report "Expiry Report"` — list items expiring within N days
- Job queue entry for daily expiry checks

**Key Learning:**
- Item tracking (lot numbers)
- Job queue scheduling
- Date calculations
- Report parameters (filter by days ahead)

---

## Project 4 — External API Integration [Advanced]

**Goal:** Sync BC customers to an external CRM via REST API.

**Objects Required:**
- `table "CRM Sync Log"` — track sync status
- `codeunit "CRM API Client"` — HTTP calls (GET, POST, PATCH)
- `codeunit "CRM Sync Mgt."` — orchestrate sync process
- `setup table` — store API URL, credentials
- `page "CRM Sync Dashboard"` — show sync status
- Event subscribers on Customer insert/modify

**Key Learning:**
- HTTP client in AL
- JSON serialization/deserialization
- Isolated storage for credentials
- Event-driven sync triggers
- Error logging

---

## Project 5 — Full Printing Suite [Advanced]

**Goal:** Build a complete document printing solution with:
- Custom sales order confirmation
- Packing list
- Shipping label
- Pick list for warehouse

**Objects Required:**
- 4 report objects (one per document)
- 4 RDLC layouts
- Report selection entries for the new reports
- `pageextension` on Sales Order to add print actions
- Email-with-attachment action

**Key Learning:**
- Multiple report layouts
- Report selection configuration
- Email PDF attachment
- Print dialogs
- Barcode generation in RDLC

---

## Project 6 — AppSource-Ready Extension [Advanced]

**Goal:** Package any of the above projects as an AppSource-ready app.

**Additional Requirements:**
- Add entitlements for BC Essential and Premium licenses
- Add `.xlf` translation files for at least 2 languages
- Add full test coverage (>80%)
- Pass all AppSourceCop checks
- Create Partner Center submission package

**Key Learning:**
- AppSource compliance
- Multi-language support
- Entitlements
- AL-Go CI/CD pipeline
- Partner Center workflow

---

## Further Reading

- [BC Sample Apps on GitHub](https://github.com/microsoft/BCApps)
- [BC GitHub Samples](https://github.com/microsoft/BC-CancellableActions)
- [BC AL Samples](https://github.com/microsoft/ALAppExtensions)
