# Language Overview — AL for Business Central
> **Difficulty:** Beginner | **Version:** All BC Versions | **Platform:** Both

---

## Overview

**AL** (Application Language) is the programming language used to build extensions for **Microsoft Dynamics 365 Business Central** — Microsoft's enterprise resource planning (ERP) system. AL replaced the older **C/AL** language when Business Central moved to a modern, extension-based architecture.

AL is:
- Strongly typed
- Object-oriented in structure (though not a classical OOP language)
- Event-driven
- Compiled and run on the Business Central server
- Tightly integrated with the BC database model (SQL Server)

---

## What Is Business Central?

Business Central (BC) is a cloud-first ERP system used by small and medium businesses worldwide for:
- Finance and accounting
- Sales and purchasing
- Inventory and warehousing
- Manufacturing
- Human resources
- Reporting and printing documents

BC runs on **Microsoft Azure** (SaaS) or on **on-premises** servers. Developers extend BC using **AL extensions**.

---

## The Extension Model

Unlike the old C/AL model where you directly modified base application code, AL uses an **extension model**:

```
[Base Application] ← your extension adds to this, never modifies it
      ↑
[Your AL Extension]  (.app file deployed on top of BC)
```

This means:
- You never touch Microsoft's base code
- Your extension is a separate `.app` package
- Multiple extensions can coexist without conflicts
- Microsoft can update BC without breaking your customization

### Extension Layering

```
AppSource Apps        (published to Microsoft AppSource marketplace)
      ↑
Per-Tenant Extensions (customer-specific customizations)
      ↑
Microsoft Base App    (the core BC application)
      ↑
Platform (Runtime)    (the BC server, compiler, database layer)
```

---

## AL vs C/AL — Key Differences

| Feature | C/AL (Old) | AL (Modern) |
|---|---|---|
| Editing style | Direct modification | Extension objects |
| IDE | Dynamics NAV Designer | Visual Studio Code |
| Deployment | FOB files | .app packages |
| Source control | Difficult | Full Git support |
| Cloud support | No | Yes (SaaS) |
| API support | Limited | Full REST API support |
| Testing | Manual | Automated test framework |
| AppSource | No | Yes |

---

## Business Central Architecture

```
┌─────────────────────────────────────┐
│         Client (Web Browser)        │
│         (BC Web Client)             │
└──────────────┬──────────────────────┘
               │ HTTPS
┌──────────────▼──────────────────────┐
│      Business Central Server        │
│   (NST - NAS Service Tier)          │
│   Runs AL code, business logic      │
└──────────────┬──────────────────────┘
               │ SQL
┌──────────────▼──────────────────────┐
│         SQL Server Database         │
│   (BC tables, data storage)         │
└─────────────────────────────────────┘
```

AL code runs on the **Business Central Server** (middle tier). It never runs directly in the browser or database.

---

## AL Object Types

Every piece of AL code is organized into **objects**. There are 9 fundamental object types:

| Object | Purpose |
|---|---|
| `table` | Defines database tables (data model) |
| `tableextension` | Extends an existing table with new fields |
| `page` | Defines UI pages (forms, lists, cards) |
| `pageextension` | Adds/modifies fields on existing pages |
| `codeunit` | Contains business logic (procedures/functions) |
| `report` | Generates printed documents and exports |
| `query` | Defines optimized database queries |
| `xmlport` | Handles XML/CSV import/export |
| `enum` | Defines named value sets (like enumerations) |
| `interface` | Defines contracts for polymorphic patterns |
| `permissionset` | Defines security permission groups |

---

## The AL Project Structure

A typical AL extension project looks like:

```
MyExtension/
├── app.json               ← Project manifest (publisher, version, dependencies)
├── .vscode/
│   └── launch.json        ← BC server connection settings
├── src/
│   ├── Tables/
│   │   └── MyTable.Table.al
│   ├── Pages/
│   │   └── MyPage.Page.al
│   ├── Codeunits/
│   │   └── MyLogic.Codeunit.al
│   ├── Reports/
│   │   ├── MyReport.Report.al
│   │   └── MyReport.rdlc        ← RDLC layout file
│   └── Enums/
│       └── MyEnum.Enum.al
└── test/
    └── MyTests.Codeunit.al
```

### The `app.json` File

```json
{
  "id": "d0e6a2f1-1234-5678-abcd-ef0123456789",
  "name": "My AL Extension",
  "publisher": "MyCompany",
  "version": "1.0.0.0",
  "brief": "Brief description",
  "description": "Detailed description",
  "privacyStatement": "https://mycompany.com/privacy",
  "EULA": "https://mycompany.com/eula",
  "help": "https://mycompany.com/help",
  "url": "https://mycompany.com",
  "logo": "./logo.png",
  "dependencies": [
    {
      "id": "63ca2fa4-4f03-4f2b-a480-172fef340d3f",
      "publisher": "Microsoft",
      "name": "System Application",
      "version": "20.0.0.0"
    }
  ],
  "runtime": "12.0",
  "application": "23.0.0.0",
  "platform": "23.0.0.0",
  "idRanges": [{ "from": 50000, "to": 59999 }],
  "target": "Cloud"
}
```

---

## Development Environment Setup

### Step 1: Install Prerequisites
1. [Visual Studio Code](https://code.visualstudio.com/)
2. AL Language Extension: search `ms-dynamics-smb.al` in VSCode marketplace
3. Business Central Docker container (for local development) OR BC SaaS sandbox

### Step 2: Create a New AL Project
1. Press `F1` in VSCode
2. Type `AL: Go!`
3. Select your BC version and server URL
4. VSCode generates a starter project with `app.json` and `HelloWorld.al`

### Step 3: Connect to Business Central
Edit `.vscode/launch.json`:
```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "type": "al",
      "request": "launch",
      "name": "My BC Sandbox",
      "server": "https://my-bc-sandbox.businesscentral.dynamics.com",
      "serverInstance": "BC",
      "authentication": "UserPassword",
      "startupObjectType": "Page",
      "startupObjectId": 22
    }
  ]
}
```

### Step 4: Download Symbols
Press `F1` → `AL: Download Symbols` to get BC base app definitions.

### Step 5: Publish
Press `F5` to compile and publish your extension to the connected BC instance.

---

## Your First AL Object

```al
// CONCEPT: Basic Table Definition
// DIFFICULTY: Beginner
// PLATFORM: Both

table 50000 "My First Table"
{
    Caption = 'My First Table';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            AutoIncrement = true;
        }
        field(2; "Description"; Text[100])
        {
            Caption = 'Description';
        }
        field(3; "Amount"; Decimal)
        {
            Caption = 'Amount';
        }
        field(4; "Created Date"; Date)
        {
            Caption = 'Created Date';
        }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
    }
}
```

---

## Common Mistakes for Beginners

| Mistake | Why It's Wrong | Correct Approach |
|---|---|---|
| Modifying base app objects directly | You cannot do this in AL | Use `tableextension` or `pageextension` |
| Using field numbers below 50000 | Reserved for Microsoft base app | Always use 50000–59999 range |
| Forgetting `DataClassification` | Required for AppSource compliance | Always declare it on every field |
| Not using the publisher prefix | Name collisions with other apps | Always prefix custom objects |
| Writing logic in table triggers for complex operations | Performance and testability issues | Move logic to codeunits |

---

## Exercise

### Exercise 1 — Environment Setup
1. Install VSCode and the AL Language Extension
2. Create a new AL project targeting BC Sandbox
3. Verify you can download symbols
4. Publish the default "Hello World" page extension

### Exercise 2 — Your First Table
1. Create a table named `[YourPrefix] Learning Log` with fields:
   - `Entry No.` (Integer, AutoIncrement)
   - `Topic` (Text[100])
   - `Notes` (Text[2048])
   - `Date Studied` (Date)
   - `Difficulty` (Option: Beginner,Intermediate,Advanced)
2. Add a primary key on `Entry No.`
3. Publish to your BC instance

---

## Further Reading

- [AL Development Environment](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-dev-overview)
- [Get Started with AL](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-get-started)
- [AL Language Extension for VS Code](https://marketplace.visualstudio.com/items?itemName=ms-dynamics-smb.al)
- [Business Central Developer Documentation](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/)
