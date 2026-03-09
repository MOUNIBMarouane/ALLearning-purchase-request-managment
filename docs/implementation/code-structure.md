# Code Structure — File Naming and Organization Standards
> **Difficulty:** Intermediate | **Version:** All BC Versions | **Platform:** Both

---

## File Naming Convention

Use the CRS AL Language Extension naming standard (accepted community standard):

```
ObjectType ObjectId ObjectName.ObjectType.al
```

### Examples

| Object | File Name |
|---|---|
| `table 50000 "MFG Loyalty Entry"` | `MFGLoyaltyEntry.Table.al` |
| `tableextension 50001 "Customer Ext"` | `CustomerExt.TableExt.al` |
| `page 50010 "MFG Loyalty Card"` | `MFGLoyaltyCard.Page.al` |
| `pageextension 50011 "Customer Card Ext"` | `CustomerCardExt.PageExt.al` |
| `codeunit 50020 "MFG Loyalty Mgt."` | `MFGLoyaltyMgt.Codeunit.al` |
| `report 50030 "MFG Loyalty Statement"` | `MFGLoyaltyStatement.Report.al` |
| `enum 50040 "MFG Loyalty Tier"` | `MFGLoyaltyTier.Enum.al` |
| `interface "IDiscountCalc"` | `IDiscountCalc.Interface.al` |
| `permissionset 50050 "MFG LOYALTY"` | `MFGLoyalty.PermSet.al` |
| `query 50060 "MFG Top Customers"` | `MFGTopCustomers.Query.al` |

---

## Object ID Allocation

Organize ID ranges to avoid conflicts:

```
50000–50099 : Core tables and enums
50100–50199 : Table extensions
50200–50299 : Pages and page extensions
50300–50399 : Codeunits (management)
50400–50499 : Codeunits (events and subscribers)
50500–50599 : Reports
50600–50699 : Queries
50700–50799 : XMLports
50800–50899 : Permissions and entitlements
50900–50999 : Tests (in test extension)
```

---

## Object Internal Structure Order

Within each AL file, maintain this order for readability:

```al
// 1. Object declaration
codeunit 50300 "MFG Loyalty Mgt."
{
    // 2. Object properties
    Access = Public;

    // 3. Triggers (if applicable)
    trigger OnRun()
    begin
    end;

    // 4. Public procedures (the API)
    procedure AddPoints() ... end;
    procedure RedeemPoints() ... end;

    // 5. Internal procedures
    internal procedure GetTier() ... end;

    // 6. Local (private) procedures
    local procedure Validate() ... end;
    local procedure DoSomething() ... end;

    // 7. Event publishers
    [IntegrationEvent(false, false)]
    local procedure OnBeforeAddPoints() ... end;

    // 8. Event subscribers
    [EventSubscriber(...)]
    local procedure HandleSomething() ... end;

    // 9. Variables
    var
        MyVar: Integer;

    // 10. Labels
    var
        SomeLabel: Label 'Some text';
}
```

---

## Source Control Conventions

### Branch Strategy
```
main            ← production-ready code
├── develop     ← integration branch
│   ├── feature/loyalty-points
│   ├── feature/custom-invoice
│   └── bugfix/report-decimal-format
└── release/v2.0
```

### Commit Message Format
```
[TYPE] Short description (50 chars max)

[FEAT]  Add loyalty points to customer card
[FIX]   Correct decimal formatting in invoice report
[REFAC] Move validation logic from table to codeunit
[TEST]  Add test coverage for point redemption
[DOCS]  Update deployment documentation
[PERF]  Replace CalcFields loop with SetAutoCalcFields
```

---

## Further Reading

- [CRS AL Language Extension](https://marketplace.visualstudio.com/items?itemName=waldo.crs-al-language-extension)
- [AL File Naming Conventions](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-extension-moving-tips)
