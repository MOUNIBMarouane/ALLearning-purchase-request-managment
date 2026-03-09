# Ecosystem Tools — AL Development Environment
> **Difficulty:** Beginner → Intermediate | **Version:** All BC Versions | **Platform:** Both

---

## Overview

Mastering AL development requires knowing the full ecosystem of tools around the language. This document covers every tool you need — from the IDE to Docker containers, test runners, and CI/CD pipelines.

---

## 1. Visual Studio Code + AL Language Extension

**The AL Language Extension** (`ms-dynamics-smb.al`) is the primary IDE for AL development.

### Key Features
| Feature | How to Access |
|---|---|
| IntelliSense (autocomplete) | Type `.` after any object reference |
| Go to Definition | `F12` on any identifier |
| Find All References | `Shift+F12` |
| Rename Symbol | `F2` |
| Format Document | `Shift+Alt+F` |
| Publish Extension | `F5` (with debug) or `Ctrl+F5` (without) |
| Download Symbols | `F1` → `AL: Download Symbols` |
| Run Report/Page | `F1` → `AL: Open in Web Client` |
| Code Actions | `Ctrl+.` for quick fixes |

### Useful VS Code Extensions for AL Development

| Extension | Purpose |
|---|---|
| `ms-dynamics-smb.al` | AL Language (required) |
| `waldo.crs-al-language-extension` | CRS AL Language Extension (snippets, file naming) |
| `rasmus.al-formatter` | Additional AL formatting |
| `andrzejzwierzchowski.al-code-outline` | AL code structure outline |
| `eamodio.gitlens` | Enhanced Git integration |
| `streetsidesoftware.code-spell-checker` | Spell check in comments |
| `yzhang.markdown-all-in-one` | For editing documentation |

### Essential `settings.json` Configuration
```json
{
  "al.enableCodeAnalysis": true,
  "al.codeAnalyzers": [
    "${AppSourceCop}",
    "${PerTenantExtensionCop}",
    "${CodeCop}",
    "${UICop}"
  ],
  "al.incrementalBuild": true,
  "al.packageCachePath": ".alpackages",
  "al.assemblyProbingPaths": [".netpackages"],
  "editor.formatOnSave": true,
  "editor.formatOnType": true,
  "files.autoSave": "afterDelay"
}
```

---

## 2. Business Central Docker Containers

Docker containers are the fastest way to run a local BC development environment.

### bccontainerhelper (PowerShell Module)

```powershell
# Install bccontainerhelper
Install-Module bccontainerhelper -Force

# Create a BC sandbox container
New-BcContainer `
    -accept_eula `
    -containerName "bc-dev" `
    -artifactUrl (Get-BCArtifactUrl -type Sandbox -country us -version "23.0") `
    -auth UserPassword `
    -Credential (Get-Credential) `
    -updateHosts   # adds container to Windows hosts file

# List available BC versions
Get-BCArtifactUrl -type Sandbox -country us | Select-Object -Last 10

# Publish your extension to the container
Publish-BcContainerApp `
    -containerName "bc-dev" `
    -appFile ".\output\MyExtension_1.0.0.0.app" `
    -skipVerification `
    -sync `
    -install

# Run tests in the container
Run-TestsInBcContainer `
    -containerName "bc-dev" `
    -extensionId "your-extension-id"
```

### Docker Compose Alternative

```yaml
# docker-compose.yml
version: '3'
services:
  bc:
    image: mcr.microsoft.com/businesscentral/sandbox:23.0-us
    environment:
      - accept_eula=Y
      - username=admin
      - password=Password123!
    ports:
      - "8080:80"
      - "7046:7046"
      - "7049:7049"
    volumes:
      - bc-data:/bc-data
volumes:
  bc-data:
```

---

## 3. Code Analyzers

BC has built-in code analyzers that enforce quality rules.

### Available Analyzers

| Analyzer | Purpose | When to Use |
|---|---|---|
| `AppSourceCop` | AppSource submission rules | Publishing to marketplace |
| `PerTenantExtensionCop` | Per-tenant extension rules | Customer-specific apps |
| `CodeCop` | General AL best practices | Always |
| `UICop` | UI guidelines | Page and action design |

### AppSourceCop Configuration

Create `AppSourceCop.json` in your project root:
```json
{
  "mandatoryAffixes": ["MFG"],
  "mandatoryPrefix": "MFG",
  "supportedCountries": ["US", "GB", "DE"],
  "targetVersion": "23.0",
  "obsoleteTagMinAllowedMajorMinor": "20.0"
}
```

### Common Analyzer Rules to Know

| Rule ID | Description |
|---|---|
| `AA0001` | There is no matching close parenthesis |
| `AA0008` | Function calls should have parentheses |
| `AA0018` | The publisher should be used with a specific prefix |
| `AA0073` | The name must have a suffix/prefix |
| `AA0139` | Do not assign a text to a target of smaller size |
| `AS0011` | An affix is required for all new objects |

---

## 4. AL Test Runner

### Writing Tests

```al
codeunit 50900 "Loyalty Points Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;   // or Restrictive / NonRestrictive

    [Test]
    procedure TestAddPoints_AddsCorrectly()
    var
        Customer: Record Customer;
        LoyaltyMgt: Codeunit "Loyalty Points Mgt.";
        LibraryCustomer: Codeunit "Library - Customer";
    begin
        // Arrange
        LibraryCustomer.CreateCustomer(Customer);
        Customer."Loyalty Points" := 0;
        Customer.Modify();

        // Act
        LoyaltyMgt.AddPoints(Customer."No.", 100);

        // Assert
        Customer.Get(Customer."No.");
        Assert.AreEqual(100, Customer."Loyalty Points",
            'Loyalty points should be 100 after adding 100.');
    end;

    [Test]
    procedure TestRedeemPoints_InsufficientPoints_ThrowsError()
    var
        Customer: Record Customer;
        LoyaltyMgt: Codeunit "Loyalty Points Mgt.";
        LibraryCustomer: Codeunit "Library - Customer";
    begin
        // Arrange
        LibraryCustomer.CreateCustomer(Customer);
        Customer."Loyalty Points" := 50;
        Customer.Modify();

        // Act & Assert
        asserterror LoyaltyMgt.RedeemPoints(Customer."No.", 100);
        Assert.ExpectedError('Insufficient loyalty points');
    end;

    var
        Assert: Codeunit Assert;
}
```

### Test Library Codeunits (Standard BC Test Libraries)

| Codeunit | Purpose |
|---|---|
| `Library - Customer` | Create test customers |
| `Library - Item` | Create test items |
| `Library - Sales` | Create sales documents |
| `Library - Purchase` | Create purchase documents |
| `Library - Inventory` | Inventory operations |
| `Library - Random` | Generate random test data |
| `Assert` | Assert conditions in tests |

---

## 5. BCPT — Business Central Performance Toolkit

BCPT runs automated performance (load) tests against BC.

```al
// Define a BCPT test scenario
codeunit 50950 "Create Customer BCPT"
{
    Subtype = Normal;

    procedure Run(Scenario: Integer)
    var
        LibraryCustomer: Codeunit "Library - Customer";
        Customer: Record Customer;
    begin
        LibraryCustomer.CreateCustomer(Customer);
        // This runs in parallel by BCPT to measure performance
    end;
}
```

---

## 6. AL-Go for GitHub

**AL-Go** is Microsoft's official CI/CD framework for AL extensions.

### Repository Structure with AL-Go
```
MyALExtension/
├── .github/
│   ├── workflows/
│   │   ├── CICD.yaml          ← Main CI/CD pipeline
│   │   ├── PublishToEnvironment.yaml
│   │   └── CreateRelease.yaml
│   └── AL-Go-Settings.json    ← AL-Go configuration
├── app/                       ← Main extension
│   ├── app.json
│   └── src/
└── test/                      ← Test extension
    ├── app.json
    └── src/
```

### AL-Go Settings (`AL-Go-Settings.json`)
```json
{
  "type": "PTE",
  "country": "us",
  "artifact": "https://bcartifacts.azureedge.net/sandbox/23.0.0.0/us",
  "appFolders": ["app"],
  "testFolders": ["test"],
  "enableAppSourceCop": false,
  "enablePerTenantExtensionCop": true,
  "enableCodeCop": true,
  "enableUICop": true,
  "doNotRunTests": false,
  "versioningStrategy": 0
}
```

---

## 7. Key AL Language Server Features

### `app.json` — Dependency Management

```json
{
  "dependencies": [
    {
      "id": "63ca2fa4-4f03-4f2b-a480-172fef340d3f",
      "publisher": "Microsoft",
      "name": "System Application",
      "version": "20.0.0.0"
    },
    {
      "id": "437dbf0e-84ff-417a-965d-ed2bb9650972",
      "publisher": "Microsoft",
      "name": "Base Application",
      "version": "20.0.0.0"
    }
  ]
}
```

### Symbol Download & Package Cache

When you run `AL: Download Symbols`, AL downloads `.app` packages for:
- The BC Platform
- The System Application
- The Base Application
- Any listed dependencies

Packages are cached in `.alpackages/` (excluded from Git).

---

## 8. SQL Server Report Builder (for RDLC)

RDLC layouts are created with **SQL Server Report Builder** or **Visual Studio RDLC Designer**.

### Workflow
1. Create the report AL object with columns defined
2. Export the blank RDLC template from BC (`Report Layout Selection`)
3. Open in SQL Server Report Builder
4. Design the layout using the dataset fields
5. Save the `.rdlc` file back to your AL project
6. Reference it in the `rendering` section

### Report Builder Tips
- Use `Tablix` for repeating data (lines table)
- Use `Rectangle` containers for header/footer sections
- Use `=First(Fields!CompanyName.Value)` to pull single values from groups
- Add page breaks using `Tablix` group properties → `Page Break`
- Use `=IIF(RowNumber("DataSet1") MOD 2 = 0, "LightGrey", "White")` for alternating row colors

---

## Exercise

### Exercise — Full Toolchain Setup
1. Install VSCode + AL Language Extension
2. Install `bccontainerhelper` PowerShell module
3. Spin up a BC 23 sandbox container
4. Create a new AL project, download symbols, publish Hello World
5. Configure all 4 code analyzers
6. Write one test codeunit with at least 2 test procedures
7. Run the tests from the AL Test Runner panel

---

## Further Reading

- [AL Language Extension](https://marketplace.visualstudio.com/items?itemName=ms-dynamics-smb.al)
- [bccontainerhelper on GitHub](https://github.com/microsoft/navcontainerhelper)
- [AL-Go for GitHub](https://github.com/microsoft/AL-Go)
- [BC Performance Toolkit](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-bcpt-overview)
- [Testing in AL](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-testing-application)
- [AppSourceCop Rules](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/analyzers/appsourcecop)
