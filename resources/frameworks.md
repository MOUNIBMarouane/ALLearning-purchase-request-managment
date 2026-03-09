# Frameworks — AL Extension Frameworks and Patterns

## Microsoft Frameworks Built Into BC

| Framework | Description | Where to Learn |
|---|---|---|
| System Application | Foundation layer: Email, Json, Base64, Cryptography, etc. | https://github.com/microsoft/BCApps/tree/main/src/System%20Application |
| Business Foundation | Core BC business objects | Part of Base Application |
| AL Test Framework | Test codeunits, assert library, handler functions | https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-testing-application |
| BCPT (Performance Toolkit) | Load testing framework | https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-bcpt-overview |
| Feature Management | Feature flags for incremental rollout | https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-feature-management |
| Word Template Framework | Generate Word documents | https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-word-templates |
| Document Sending Profiles | Control how printed docs are output | Built into BC |
| Report Selection | Map report IDs to document types | Built into BC |
| Job Queue | Schedule background tasks | https://learn.microsoft.com/en-us/dynamics365/business-central/admin-job-queues-schedule-tasks |
| Change Log | Track record modifications | Built into BC |
| Notification Framework | Non-blocking user notifications | https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-notifications-developing |

## AL Design Frameworks (Patterns)

| Pattern | Where Documented |
|---|---|
| Publisher-Subscriber (Events) | docs/learning/advanced-topics.md |
| Strategy (Interfaces + Enums) | docs/learning/advanced-topics.md |
| Management Codeunit Pattern | docs/implementation/design-patterns.md |
| Setup Table Pattern | docs/implementation/design-patterns.md |
| Repository Pattern | docs/implementation/design-patterns.md |
| IsHandled Pattern | docs/learning/best-practices.md |
| Facade Pattern | docs/implementation/design-patterns.md |
