# Testing — AL Automated Testing Framework
> **Difficulty:** Intermediate → Advanced | **Version:** All BC Versions | **Platform:** Both

---

## Overview

Business Central has a built-in automated testing framework. AL tests are written as codeunits with `Subtype = Test`. This document covers the full testing approach — from unit tests to integration tests and UI tests.

---

## 1. Test Codeunit Structure

```al
codeunit 50900 "Customer Loyalty Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;  // run with full permissions (no restrictions)

    // Runs ONCE before all tests in this codeunit
    [TestInitialize]
    procedure Initialize()
    var
        CustomerLoyaltyEntry: Record "Customer Loyalty Entry";
    begin
        CustomerLoyaltyEntry.DeleteAll();   // clean slate
        CreateTestData();
    end;

    // Runs ONCE after all tests in this codeunit
    [TestFinalize]
    procedure Finalize()
    begin
        // cleanup if needed
    end;

    // Individual test method
    [Test]
    procedure TestAddPoints_Valid_AddsToBalance()
    var
        Customer: Record Customer;
        LoyaltyMgt: Codeunit "Loyalty Points Mgt.";
    begin
        // Arrange
        CreateTestCustomer(Customer, 0);

        // Act
        LoyaltyMgt.AddPoints(Customer."No.", 150);

        // Assert
        Customer.Get(Customer."No.");
        LibraryAssert.AreEqual(150, Customer."Loyalty Points",
            'Expected 150 loyalty points after adding 150 to a zero-balance account.');
    end;

    [Test]
    procedure TestRedeemPoints_Insufficient_RaisesError()
    var
        Customer: Record Customer;
        LoyaltyMgt: Codeunit "Loyalty Points Mgt.";
    begin
        // Arrange
        CreateTestCustomer(Customer, 50);

        // Act & Assert: expect an error
        asserterror LoyaltyMgt.RedeemPoints(Customer."No.", 100);

        // Verify the error message content
        LibraryAssert.ExpectedError('Insufficient loyalty points');
    end;

    // --- Helper procedures ---

    local procedure CreateTestCustomer(var Customer: Record Customer; InitialPoints: Integer)
    begin
        LibraryCustomer.CreateCustomer(Customer);
        Customer."Loyalty Points" := InitialPoints;
        Customer.Modify();
    end;

    local procedure CreateTestData()
    begin
        // setup any shared test data
    end;

    var
        LibraryAssert: Codeunit Assert;
        LibraryCustomer: Codeunit "Library - Customer";
}
```

---

## 2. Test Permissions

| Permission Mode | What It Tests |
|---|---|
| `Disabled` | No permission check — tests business logic only |
| `Restrictive` | Runs with restricted permissions — tests permission handling |
| `NonRestrictive` | Runs with all permissions but logs permission calls |

---

## 3. The AAA Pattern (Arrange, Act, Assert)

Always structure tests using **Arrange → Act → Assert**:

```al
[Test]
procedure TestCalculateDiscount_VIPCustomer_Gets25Percent()
var
    Customer: Record Customer;
    DiscountCalc: Codeunit "Discount Calculator";
    DiscountAmount: Decimal;
begin
    // ── ARRANGE ──
    // Set up test data (using library codeunits)
    LibraryCustomer.CreateCustomer(Customer);
    Customer."VIP Customer" := true;
    Customer.Modify();

    // ── ACT ──
    // Call the function under test
    DiscountAmount := DiscountCalc.CalculateDiscount(Customer."No.", 1000);

    // ── ASSERT ──
    // Verify the expected outcome
    LibraryAssert.AreEqual(250, DiscountAmount,
        'VIP customer should receive 25% (250) discount on 1000.');
end;
```

---

## 4. Assert Methods

```al
var
    Assert: Codeunit Assert;
begin
    // Equality
    Assert.AreEqual(Expected, Actual, 'Failure message');
    Assert.AreNotEqual(NotExpected, Actual, 'Failure message');

    // Boolean
    Assert.IsTrue(Condition, 'Failure message');
    Assert.IsFalse(Condition, 'Failure message');

    // Null/Empty
    Assert.IsNull(Value, 'Failure message');
    Assert.IsNotNull(Value, 'Failure message');

    // Error checking
    asserterror SomeProcedureThatShouldFail();
    Assert.ExpectedError('partial error message');   // checks GetLastErrorText()
    Assert.ExpectedErrorCode('TestValidation');

    // Table record existence
    Assert.RecordIsEmpty(SomeRecord);
    Assert.RecordIsNotEmpty(SomeRecord);
    Assert.RecordCount(SomeRecord, ExpectedCount);
end;
```

---

## 5. Standard Test Library Codeunits

Use these instead of manually creating test data:

```al
// Customers
LibraryCustomer.CreateCustomer(Customer);
LibraryCustomer.CreateCustomerWithAddress(Customer);
LibraryCustomer.CreateCustomerPostingGroup(PostingGroup);

// Items
LibraryInventory.CreateItem(Item);
LibraryInventory.CreateItemWithUnitOfMeasureCode(Item, UoMCode);
LibraryInventory.CreateTrackedItem(Item, '', '', ItemTrackingCode);

// Sales
LibrarySales.CreateSalesHeader(SalesHeader, "Document Type"::Order, CustomerNo);
LibrarySales.CreateSalesLine(SalesLine, SalesHeader, Type::Item, ItemNo, Qty);
LibrarySales.PostSalesDocument(SalesHeader, Ship, Invoice);

// Purchase
LibraryPurchase.CreatePurchHeader(PurchHeader, "Document Type"::Order, VendorNo);
LibraryPurchase.CreatePurchaseLine(PurchLine, PurchHeader, Type::Item, ItemNo, Qty);

// Random data
LibraryRandom.RandInt(100);         // random integer 1..100
LibraryRandom.RandDecInRange(1, 100, 2);  // random decimal 1.00..100.00
LibraryRandom.RandText(50);         // random text, max 50 chars
LibraryRandom.RandCode(10);         // random code, max 10 chars
```

---

## 6. Mock Patterns with Events

When you need to intercept behavior in tests, use event subscribers:

```al
// Test codeunit intercepts external HTTP calls
codeunit 50905 "Mock HTTP Tests"
{
    Subtype = Test;

    [Test]
    procedure TestSyncWithExternalService_Success()
    var
        SyncMgt: Codeunit "External Sync Mgt.";
    begin
        // The event subscriber below will intercept the HTTP call
        BindSubscription(MockHttpHandler);

        SyncMgt.SyncCustomers();

        Assert.AreEqual(1, MockHttpHandler.CallCount, 'Should have made 1 HTTP call.');
    end;

    var
        MockHttpHandler: Codeunit "Mock HTTP Handler";
        Assert: Codeunit Assert;
}

// Mock handler that intercepts HTTP events
codeunit 50906 "Mock HTTP Handler"
{
    EventSubscriberInstance = Manual;

    var
        CallCountVar: Integer;

    procedure CallCount(): Integer
    begin
        exit(CallCountVar);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"External Sync Mgt.",
        'OnBeforeSendRequest', '', false, false)]
    local procedure InterceptHttpCall(
        var Url: Text;
        var ResponseBody: Text;
        var IsHandled: Boolean)
    begin
        CallCountVar += 1;
        ResponseBody := '{"status":"ok","synced":5}';
        IsHandled := true;   // prevent actual HTTP call
    end;
}
```

---

## 7. UI Handler Tests

For tests involving pages and dialogs, use handler functions:

```al
[Test]
[HandlerFunctions('ConfirmHandlerYes,MessageHandler')]
procedure TestDeleteCustomer_WithConfirm_Deletes()
var
    Customer: Record Customer;
    CustomerCard: TestPage "Customer Card";
begin
    LibraryCustomer.CreateCustomer(Customer);
    CustomerCard.OpenEdit();
    CustomerCard.GoToRecord(Customer);
    CustomerCard.Delete.Invoke();   // triggers Confirm dialog → handled by ConfirmHandlerYes

    Assert.IsFalse(Customer.Get(Customer."No."), 'Customer should be deleted.');
end;

// Confirm handler — automatically answers 'Yes'
[ConfirmHandler]
procedure ConfirmHandlerYes(Question: Text[1024]; var Reply: Boolean)
begin
    Reply := true;
end;

// Message handler — silently dismisses messages
[MessageHandler]
procedure MessageHandler(Message: Text[1024])
begin
    // ignore message in test
end;

// Modal page handler
[ModalPageHandler]
procedure ItemLookupHandler(var ItemLookup: TestPage "Item Lookup")
begin
    ItemLookup.First();
    ItemLookup.OK().Invoke();
end;
```

---

## 8. Test Coverage Strategy

| Test Level | What to Test | Priority |
|---|---|---|
| Unit | Individual procedures in codeunits | High |
| Integration | Workflows across multiple objects | High |
| UI | Page actions and field interactions | Medium |
| Performance | BCPT scenarios under load | Medium |
| Error | All error/validation paths | High |

### Test Coverage Checklist
- [ ] Happy path for every public procedure
- [ ] All validation/error conditions
- [ ] Boundary values (0, max, negative)
- [ ] Multi-company scenarios (if applicable)
- [ ] Permission-restricted scenarios
- [ ] Upgrade/migration code paths

---

## Further Reading

- [Testing in AL](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-testing-application)
- [Test Codeunit](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-test-codeunit)
- [AL Test Runner Extension](https://marketplace.visualstudio.com/items?itemName=ms-dynamics-smb.al-test-runner)
- [Handler Functions](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-creating-handler-functions)
