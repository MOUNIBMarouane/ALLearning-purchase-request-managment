# Libraries — Key AL Libraries and System Codeunits

## Microsoft System Application Libraries

These are the most important library codeunits available in BC. Reference them in your code rather than reinventing the wheel.

| Library | Codeunit / Object | Key Functions |
|---|---|---|
| Email | `Email` codeunit | `Send()`, `OpenInEditorModally()` |
| Email Message | `Email Message` codeunit | `Create()`, `AddAttachment()`, `AddRecipient()` |
| Temp Blob | `Temp Blob` codeunit | `CreateInStream()`, `CreateOutStream()`, `HasValue()` |
| File Management | `File Management` codeunit | `ServerTempFileName()`, `DownloadToClient()` |
| Base64 Convert | `Base64 Convert` codeunit | `ToBase64()`, `FromBase64()` |
| Cryptography Mgt. | `Cryptography Management` codeunit | `GenerateHash()`, `SignData()` |
| JSON Mgt. | `JSON Management` codeunit | Helper for JSON parsing |
| Document Attachment | `Document Attachment Mgmt.` codeunit | Manage file attachments to records |
| Report Distribution | `Report Distribution Management` codeunit | Send documents via defined profiles |
| Notification | `Notification` object | Non-blocking user notifications |
| Send Notification | `Send Notification` codeunit | Action notifications |
| Environment Info | `Environment Information` codeunit | `IsSaaS()`, `IsSandbox()`, `GetApplicationVersion()` |
| Feature Management | `Feature Management Facade` codeunit | Check if BC features are enabled |
| Record Link | `Record Link Management` codeunit | Links between records |
| Word Template | `Word Template` codeunit | Generate Word documents from templates |

## Test Library Codeunits

| Library | Codeunit | Key Functions |
|---|---|---|
| Assert | `Assert` | `AreEqual()`, `IsTrue()`, `ExpectedError()` |
| Library Customer | `Library - Customer` | `CreateCustomer()`, `CreateCustomerWithAddress()` |
| Library Item | `Library - Inventory` | `CreateItem()`, `CreateItemWithUnitOfMeasureCode()` |
| Library Sales | `Library - Sales` | `CreateSalesHeader()`, `CreateSalesLine()`, `PostSalesDocument()` |
| Library Purchase | `Library - Purchase` | `CreatePurchHeader()`, `CreatePurchaseLine()` |
| Library Random | `Library - Random` | `RandInt()`, `RandDecInRange()`, `RandText()` |
| Library Utility | `Library - Utility` | `GenerateRandomXMLText()`, misc helpers |
| Library ERM | `Library - ERM` | `CreateGeneralJournalLine()`, finance helpers |

## Community Libraries (GitHub)

| Library | Purpose | Source |
|---|---|---|
| ALAppExtensions | Official Microsoft AL app extensions | https://github.com/microsoft/ALAppExtensions |
| BCApps | Microsoft BC platform apps | https://github.com/microsoft/BCApps |
| AL-Go | CI/CD framework | https://github.com/microsoft/AL-Go |
| navcontainerhelper | Container management | https://github.com/microsoft/navcontainerhelper |
