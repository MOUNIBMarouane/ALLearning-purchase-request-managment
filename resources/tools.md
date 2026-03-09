# Tools — AL Development Toolchain

## IDE and Extensions

| Tool | Purpose | Where to Get |
|---|---|---|
| Visual Studio Code | Primary IDE | https://code.visualstudio.com |
| AL Language Extension | AL IntelliSense, compile, publish | VSCode marketplace: `ms-dynamics-smb.al` |
| CRS AL Language Extension | Snippets, file naming, object creation | VSCode marketplace: `waldo.crs-al-language-extension` |
| AL Test Runner | Run tests in VSCode | VSCode marketplace: `ms-dynamics-smb.al-test-runner` |
| AL Code Outline | Object structure view | VSCode marketplace: `andrzejzwierzchowski.al-code-outline` |
| Git | Source control | https://git-scm.com |
| GitHub Desktop | Git GUI | https://desktop.github.com |

## BC Environment Tools

| Tool | Purpose | Where to Get |
|---|---|---|
| bccontainerhelper | PowerShell module for BC Docker | `Install-Module bccontainerhelper` |
| Docker Desktop | Run BC containers locally | https://www.docker.com/products/docker-desktop |
| BC Docker Images | Official BC container images | mcr.microsoft.com/businesscentral |
| BCArtifactUrl | Get BC artifact URLs for containers | Part of bccontainerhelper |

## Report / Layout Tools

| Tool | Purpose | Where to Get |
|---|---|---|
| SQL Server Report Builder | Design RDLC layouts | https://www.microsoft.com/en-us/download/details.aspx?id=53613 |
| Visual Studio (RDLC Designer) | Alternative RDLC design | https://visualstudio.microsoft.com |
| Microsoft Word | Design Word layouts | Microsoft 365 |
| BC Word Add-in | Map content controls to AL columns | Installed via BC |

## CI/CD and DevOps

| Tool | Purpose | Where to Get |
|---|---|---|
| AL-Go for GitHub | Official GitHub Actions CI/CD | https://github.com/microsoft/AL-Go |
| Azure DevOps | Enterprise CI/CD pipelines | https://dev.azure.com |
| GitHub Actions | CI/CD workflows | https://github.com/features/actions |
| BcContainerHelper | PowerShell CI helpers | https://github.com/microsoft/navcontainerhelper |

## Code Quality

| Tool | Purpose | Notes |
|---|---|---|
| AppSourceCop | AppSource compliance analyzer | Built into AL extension |
| PerTenantExtensionCop | PTE compliance analyzer | Built into AL extension |
| CodeCop | General AL best practices | Built into AL extension |
| UICop | UI guideline analyzer | Built into AL extension |
