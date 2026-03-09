# AL Language — Professional Learning & Implementation Workspace

> A structured, mentor-driven workspace for mastering the **AL programming language** for Microsoft Dynamics 365 Business Central — including reports, printing, and production extension development.

---

## What Is This Workspace?

This repository is your complete guide to learning and implementing AL — from your first `Table` object to production-grade report printing, API integrations, and AppSource-ready extensions.

It is designed to be used alongside **Claude AI** (configured as a Senior AL Developer and Mentor) and follows a structured learning path from beginner to advanced.

---

## Who Is This For?

| Profile | How to Use This Workspace |
|---|---|
| Beginner to AL | Start at `docs/learning/language-overview.md` |
| NAV/C/AL developer migrating to AL | Start at `docs/learning/core-concepts.md` |
| Developer focused on reports/printing | Go to `docs/learning/advanced-topics.md` → Reports section |
| Senior dev building production extensions | Go to `docs/implementation/` |

---

## Workspace Structure

```
ALLearningPath/
│
├── .claude/
│   ├── settings.json          # Claude AI configuration
│   └── rules.md               # Claude behavior rules
│
├── docs/
│   ├── learning/              # Core learning documentation (start here)
│   │   ├── language-overview.md
│   │   ├── core-concepts.md
│   │   ├── syntax-guide.md
│   │   ├── advanced-topics.md
│   │   ├── ecosystem-tools.md
│   │   ├── best-practices.md
│   │   ├── performance.md
│   │   ├── security.md
│   │   ├── testing.md
│   │   └── deployment.md
│   │
│   └── implementation/        # Real project guidance
│       ├── project-architecture.md
│       ├── design-patterns.md
│       ├── example-projects.md
│       └── code-structure.md
│
├── examples/
│   ├── basic/                 # Foundational AL examples
│   ├── intermediate/          # Extension patterns, events, reports
│   └── advanced/              # Complex reports, APIs, integrations
│
├── resources/
│   ├── books.md
│   ├── courses.md
│   ├── official-documentation.md
│   ├── libraries.md
│   ├── frameworks.md
│   └── tools.md
│
├── CLAUDE.md                  # Claude AI instructions and rules
└── README.md                  # This file
```

---

## Learning Path

Follow this order for the best learning experience:

### Phase 1 — Foundation (Weeks 1–2)
1. [Language Overview](docs/learning/language-overview.md) — What AL is, BC architecture, extension model
2. [Core Concepts](docs/learning/core-concepts.md) — Objects, data types, variables, scope
3. [Syntax Guide](docs/learning/syntax-guide.md) — Complete AL syntax reference with examples

### Phase 2 — Intermediate (Weeks 3–5)
4. [Ecosystem Tools](docs/learning/ecosystem-tools.md) — VSCode, Docker, test runners, analyzers
5. [Best Practices](docs/learning/best-practices.md) — Code quality, naming, patterns
6. [Testing](docs/learning/testing.md) — AL test framework, test codeunits

### Phase 3 — Advanced (Weeks 6–9)
7. [Advanced Topics](docs/learning/advanced-topics.md) — Reports, APIs, events, interfaces, printing
8. [Performance](docs/learning/performance.md) — SIFT, partial records, query optimization
9. [Security](docs/learning/security.md) — Permissions, entitlements, data classification

### Phase 4 — Production (Weeks 10–12)
10. [Deployment](docs/learning/deployment.md) — CI/CD, AppSource, container deployment
11. [Project Architecture](docs/implementation/project-architecture.md)
12. [Design Patterns](docs/implementation/design-patterns.md)

---

## Reports & Printing Quick Start

If you are specifically focused on **AL printing and report development**, here is your accelerated path:

1. Read [Core Concepts — Report Object](docs/learning/core-concepts.md#report-object)
2. Study [Advanced Topics — Reports & Printing](docs/learning/advanced-topics.md)
3. Practice with [Intermediate Examples — Basic Report](examples/intermediate/)
4. Build with [Advanced Examples — Invoice Report](examples/advanced/)

---

## Environment Setup

### Prerequisites
- Visual Studio Code
- AL Language Extension (`ms-dynamics-smb.al`)
- Business Central Docker container OR BC SaaS sandbox tenant
- .NET SDK (for RDLC layout design)
- SQL Server Report Builder (for RDLC layouts)

### Quick Setup
```bash
# 1. Install VSCode AL Extension
# Search "AL Language" in VSCode Extensions marketplace

# 2. Pull BC Docker container (requires bccontainerhelper)
Install-Module bccontainerhelper -Force
New-BcContainer -accept_eula -containerName "bc-dev" -artifactUrl (Get-BCArtifactUrl -type Sandbox -country us)

# 3. Clone this workspace and open in VSCode
# F1 -> AL: Go! (to initialize a new AL project)
```

---

## Key Resources

| Resource | URL |
|---|---|
| Official AL Docs | https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/ |
| AL Language Reference | https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/methods-auto/library |
| BC GitHub Samples | https://github.com/microsoft/BCApps |
| Community Forum | https://community.dynamics.com/forums/thread/ |
| AL-Go for GitHub | https://github.com/microsoft/AL-Go |

---

## Contributing to This Workspace

When you learn something new:
1. Add it to the relevant documentation file
2. Add a code example in the appropriate `/examples/` folder
3. Update the resources section if you found a good reference

> This workspace grows with you. The more you contribute to the docs, the better your learning sticks.
