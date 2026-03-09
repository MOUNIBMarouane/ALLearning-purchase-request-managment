# Deployment — Publishing and CI/CD for AL Extensions
> **Difficulty:** Advanced | **Version:** BC20+ | **Platform:** Both

---

## Overview

This document covers the full deployment lifecycle for AL extensions — from local publishing to AppSource submission and automated CI/CD pipelines with AL-Go.

---

## 1. Extension Packaging

### Build the .app File

```bash
# VSCode: Ctrl+Shift+B → "AL: Package"
# Or via command line (requires AL compiler):
alc.exe /project:. /packagecachepath:.alpackages /out:output\MyExtension_1.0.0.0.app
```

### Version Numbering

Format: `Major.Minor.Build.Revision` (e.g., `1.0.0.0`)

| Segment | When to Increment |
|---|---|
| Major | Breaking changes to APIs/interfaces |
| Minor | New features, backward compatible |
| Build | Bug fixes, patches |
| Revision | Internal builds (usually auto-incremented by CI) |

---

## 2. Publishing to Environments

### Manual Publish (Development)

```powershell
# Publish to a Docker container
Publish-BcContainerApp `
    -containerName "bc-dev" `
    -appFile ".\output\MyExt_1.0.0.0.app" `
    -skipVerification `
    -sync `
    -install `
    -upgrade          # if already installed

# Publish to BC SaaS sandbox
Publish-BcApp `
    -bcAuthContext $authContext `
    -environment "Sandbox" `
    -appFile ".\output\MyExt_1.0.0.0.app"
```

### Per-Tenant Extension (PTE) Deployment

```powershell
# Via BC Admin Center API
$authContext = New-BcAuthContext -tenantID $tenantId -clientID $clientId -clientSecret $clientSecret

# Get environments
Get-BcEnvironments -bcAuthContext $authContext

# Publish PTE
Publish-PerTenantExtensionApps `
    -bcAuthContext $authContext `
    -environment "Production" `
    -appFiles @(".\output\MyExt_1.0.0.0.app")
```

---

## 3. Install and Upgrade Codeunits

```al
// Install codeunit — runs when extension is first installed
codeunit 50099 "MFG Install Mgt."
{
    Subtype = Install;
    Access = Internal;

    trigger OnInstallAppPerCompany()
    var
        AppInfo: ModuleInfo;
    begin
        NavApp.GetCurrentModuleInfo(AppInfo);

        // Run setup for new installs only
        if AppInfo.DataVersion = Version.Create(0, 0, 0, 0) then begin
            SetupDefaultPermissionSets();
            CreateDefaultSetupRecord();
        end;

        // Always run on any install/reinstall
        RunMigrations(AppInfo.DataVersion);
    end;

    trigger OnUpgradePerCompany()
    var
        AppInfo: ModuleInfo;
    begin
        NavApp.GetCurrentModuleInfo(AppInfo);
        RunMigrations(AppInfo.DataVersion);
    end;

    local procedure RunMigrations(FromVersion: Version)
    begin
        // Run incremental migrations based on the version being upgraded from
        if FromVersion < Version.Create(2, 0, 0, 0) then
            MigrateToV2();

        if FromVersion < Version.Create(3, 0, 0, 0) then
            MigrateToV3();
    end;

    local procedure MigrateToV2()
    var
        OldEntry: Record "MFG Old Entry";
        NewEntry: Record "MFG New Entry";
    begin
        // Copy data from old table structure to new
        if OldEntry.FindSet() then
            repeat
                NewEntry.TransferFields(OldEntry);
                NewEntry.Insert();
            until OldEntry.Next() = 0;
    end;

    local procedure CreateDefaultSetupRecord()
    var
        Setup: Record "MFG Setup";
    begin
        if Setup.Get() then exit;
        Setup.Init();
        Setup."Max Loyalty Points" := 10000;
        Setup."Points Per Dollar" := 1;
        Setup.Insert();
    end;
}
```

---

## 4. AL-Go for GitHub — Full CI/CD Pipeline

AL-Go is Microsoft's official GitHub Actions framework for AL.

### Repository Setup

```
MyALApp/
├── .github/
│   ├── workflows/
│   │   ├── CICD.yaml
│   │   ├── PublishToEnvironment.yaml
│   │   ├── CreateRelease.yaml
│   │   └── UpdateALGoSystemFiles.yaml
│   └── AL-Go-Settings.json
├── app/
│   ├── app.json
│   └── src/
├── test/
│   ├── app.json
│   └── src/
└── README.md
```

### AL-Go-Settings.json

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
  "enableUICop": false,
  "doNotRunTests": false,
  "versioningStrategy": 0,
  "keyVaultName": "MyALKeyVault",
  "environments": ["Sandbox", "Production"]
}
```

### CICD.yaml (GitHub Actions)

```yaml
name: CI/CD

on:
  push:
    branches: [ main, 'feature/**' ]
  pull_request:
    branches: [ main ]

permissions:
  contents: write
  actions: read
  pull-requests: write

jobs:
  Initialization:
    runs-on: windows-latest
    outputs:
      settings: ${{ steps.ReadSettings.outputs.SettingsJson }}
      environments: ${{ steps.ReadSettings.outputs.EnvironmentsJson }}
    steps:
      - name: Checkout
        uses: actions/checkout@v3

      - name: Read Settings
        id: ReadSettings
        uses: microsoft/AL-Go-Actions/ReadSettings@v4.0

  Build:
    needs: Initialization
    runs-on: windows-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v3

      - name: Build
        uses: microsoft/AL-Go-Actions/RunPipeline@v4.0
        with:
          settings: ${{ needs.Initialization.outputs.settings }}

      - name: Upload build artifacts
        uses: actions/upload-artifact@v3
        with:
          name: Apps
          path: output/*.app
```

---

## 5. AppSource Submission Checklist

To publish on Microsoft AppSource:

### Technical Requirements
- [ ] All objects have the registered publisher prefix
- [ ] No `DataClassification = ToBeClassified`
- [ ] All page fields have `ApplicationArea` and `ToolTip`
- [ ] No `Message()` calls in non-interactive contexts
- [ ] Entitlements defined for supported BC license types
- [ ] `AppSourceCop` analyzer passes with no errors
- [ ] Automated tests pass (min 80% of scenarios)
- [ ] Extension supports Multitenancy (no hardcoded company names)
- [ ] Upgrade codeunit handles data migration

### Business Requirements
- [ ] Privacy policy URL in `app.json`
- [ ] EULA URL in `app.json`
- [ ] Help URL in `app.json`
- [ ] Logo (300x300 PNG) in `app.json`
- [ ] Supported countries listed
- [ ] Marketing materials prepared (screenshots, video)

### Submission Steps
1. Create Partner Center account at `partner.microsoft.com`
2. Submit app via Partner Center → Marketplace Offers → Dynamics 365 Business Central
3. Upload `.app` file and fill in offer details
4. Microsoft performs automated + manual technical validation
5. Marketing/listing review
6. App goes live on AppSource

---

## 6. Deployment Environments Summary

| Environment | Audience | Deployment Method |
|---|---|---|
| Docker (local) | Developer | `Publish-BcContainerApp` |
| BC SaaS Sandbox | Developer/Tester | Admin Center or `Publish-BcApp` |
| BC SaaS Production | Customer (PTE) | Admin Center API or AL-Go |
| AppSource | All customers | Partner Center submission |

---

## Further Reading

- [Publishing Extensions](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-publish-code-customization)
- [AL-Go for GitHub](https://github.com/microsoft/AL-Go)
- [AppSource Submission](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-checklist-submission)
- [Install and Upgrade Codeunits](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-upgrading-extensions)
- [BC Admin Center API](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/administration/administration-center-api)
