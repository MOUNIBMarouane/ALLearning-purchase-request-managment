# 🛒 Real-Life AL Example: Purchase Request Management

## The Story

> **Scenario:** A company wants employees to submit internal **Purchase Requests** before buying anything. A manager reviews and either **Approves** or **Rejects** the request. Once approved, it can be converted into a real Purchase Order in Business Central.

This one mini-app will teach you ALL core AL concepts working together:

| Concept | Where Used |
|---------|-----------|
| **Table** | `Purchase Request Header` + `Purchase Request Line` |
| **Enum** | `Status` field (Draft → Submitted → Approved → Rejected) |
| **Card Page** | `Purchase Request Card` |
| **List Page** | `Purchase Request List` |
| **Codeunit** | Business logic (Submit, Approve, Reject, Calculate) |
| **Table Extension** | Add field to standard `Item` table |
| **Page Extension** | Add field to standard `Item Card` |
| **Events** | Fire event when status changes |
| **Event Subscriber** | React to Item changes |
| **Records** | CRUD on header and lines |
| **Number Series** | Auto-number requests (PR-0001, PR-0002…) |

---

## 📁 File Structure

```
PurchaseRequest/
├── app.json
├── src/
│   ├── Enums/
│   │   └── PRStatus.Enum.al          ← Status options
│   ├── Tables/
│   │   ├── PRHeader.Table.al          ← Main request data
│   │   └── PRLine.Table.al            ← Line items
│   ├── Pages/
│   │   ├── PRCard.Page.al             ← Card view
│   │   ├── PRList.Page.al             ← List view
│   │   └── PRLines.Page.al            ← Subpage for lines
│   ├── Codeunits/
│   │   └── PRManagement.Codeunit.al   ← All business logic
│   ├── TableExtensions/
│   │   └── ItemExt.TableExt.al        ← Add field to Item
│   └── PageExtensions/
│       └── ItemCardExt.PageExt.al     ← Show new field on Item Card
```

---

## Step 1 — The Enum (Status)

> **Why Enum?** Instead of using a plain `Text` or `Option` field for status, Enum is the modern, clean way to define a fixed set of values.

```al
// File: PRStatus.Enum.al

enum 50100 "PR Status"
{
    Extensible = true;  // Allow other extensions to add more values

    value(0; Draft)
    {
        Caption = 'Draft';          // What the user sees
    }
    value(1; Submitted)
    {
        Caption = 'Submitted';
    }
    value(2; Approved)
    {
        Caption = 'Approved';
    }
    value(3; Rejected)
    {
        Caption = 'Rejected';
    }
}
```

**🧠 Understand it:** Think of this like a dropdown list with 4 options. Each value has a number (0,1,2,3) and a name. The user sees the Caption. The code uses the name (Draft, Submitted, etc.).

---

## Step 2 — The Header Table

> **Why two tables?** Like a real Sales Order, a Purchase Request has a **Header** (who requested it, when, total amount) and **Lines** (what items are being requested, quantities, prices).

```al
// File: PRHeader.Table.al

table 50100 "Purchase Request Header"
{
    Caption = 'Purchase Request Header';
    DataClassification = CustomerContent;

    fields
    {
        // PRIMARY KEY — Auto-generated number like PR-0001
        field(1; "No."; Code[20])
        {
            Caption = 'No.';
            DataClassification = CustomerContent;
            Editable = false;  // User cannot type here — assigned automatically
        }

        field(2; Description; Text[100])
        {
            Caption = 'Description';
            DataClassification = CustomerContent;
        }

        // Who is requesting?
        field(3; "Requester ID"; Code[50])
        {
            Caption = 'Requester';
            DataClassification = CustomerContent;
            TableRelation = User."User Name";  // Links to the BC User table
        }

        field(4; "Request Date"; Date)
        {
            Caption = 'Request Date';
            DataClassification = CustomerContent;
        }

        // The Enum field — uses the enum we defined above
        field(5; Status; Enum "PR Status")
        {
            Caption = 'Status';
            DataClassification = CustomerContent;
            Editable = false;  // Only changed via code, not by user typing
        }

        field(6; "Total Amount"; Decimal)
        {
            Caption = 'Total Amount';
            DataClassification = CustomerContent;
            Editable = false;       // Calculated automatically
            BlankZero = true;       // Show empty instead of 0.00
        }

        field(7; "Approved By"; Code[50])
        {
            Caption = 'Approved By';
            DataClassification = CustomerContent;
            Editable = false;
            TableRelation = User."User Name";
        }

        field(8; "Approval Date"; Date)
        {
            Caption = 'Approval Date';
            DataClassification = CustomerContent;
            Editable = false;
        }

        field(9; "Rejection Reason"; Text[250])
        {
            Caption = 'Rejection Reason';
            DataClassification = CustomerContent;
        }
    }

    keys
    {
        key(PK; "No.")
        {
            Clustered = true;
        }
        key(StatusKey; Status)
        {
            // Secondary index — helps when filtering by Status
        }
    }

    // ─────────────────────────────────────
    // TABLE TRIGGERS
    // ─────────────────────────────────────

    trigger OnInsert()
    begin
        // When a new record is created, auto-assign a number
        if "No." = '' then
            "No." := GetNextNo();

        // Set request date to today automatically
        if "Request Date" = 0D then
            "Request Date" := Today();

        // Set requester to the current logged-in user
        if "Requester ID" = '' then
            "Requester ID" := CopyStr(UserId(), 1, 50);

        // Status starts as Draft
        Status := Status::Draft;
    end;

    trigger OnDelete()
    var
        PRLine: Record "Purchase Request Line";
    begin
        // When header is deleted, also delete all its lines
        // (Otherwise orphan lines remain in the database!)
        PRLine.SetRange("Request No.", "No.");
        PRLine.DeleteAll(true);  // true = run line triggers too
    end;

    // ─────────────────────────────────────
    // LOCAL PROCEDURES
    // ─────────────────────────────────────

    local procedure GetNextNo(): Code[20]
    var
        PRHeader: Record "Purchase Request Header";
        LastNo: Integer;
        NewNo: Code[20];
    begin
        // Find the last used number
        PRHeader.SetCurrentKey("No.");
        if PRHeader.FindLast() then begin
            // Extract the number part from "PR-0001" → 1
            Evaluate(LastNo, CopyStr(PRHeader."No.", 4));
            LastNo += 1;
        end else
            LastNo := 1;

        // Format: PR-0001, PR-0002, etc.
        NewNo := 'PR-' + PadStr('', 4 - StrLen(Format(LastNo)), '0') + Format(LastNo);
        exit(NewNo);
    end;

    // Calculate total from all lines
    procedure CalcTotalAmount()
    var
        PRLine: Record "Purchase Request Line";
    begin
        PRLine.SetRange("Request No.", "No.");
        PRLine.CalcSums("Line Amount");  // BC built-in: sum a decimal field
        "Total Amount" := PRLine."Line Amount";
        Modify();  // Save the updated total
    end;
}
```

**🧠 Understand it:**
- `OnInsert()` fires automatically before the record hits the database. We use it to auto-fill `No.`, `Date`, `Requester`, and `Status`.
- `OnDelete()` is critical — when you delete a header, you MUST clean up its lines. This prevents "ghost" data.
- `CalcTotalAmount()` is a public method — the page and codeunit will call it after lines change.

---

## Step 3 — The Lines Table

```al
// File: PRLine.Table.al

table 50101 "Purchase Request Line"
{
    Caption = 'Purchase Request Line';
    DataClassification = CustomerContent;

    fields
    {
        // COMPOSITE KEY: Request No. + Line No.
        field(1; "Request No."; Code[20])
        {
            Caption = 'Request No.';
            DataClassification = CustomerContent;
            TableRelation = "Purchase Request Header"."No.";
        }

        field(2; "Line No."; Integer)
        {
            Caption = 'Line No.';
            DataClassification = CustomerContent;
        }

        // Link to BC standard Item table
        field(3; "Item No."; Code[20])
        {
            Caption = 'Item No.';
            DataClassification = CustomerContent;
            TableRelation = Item."No.";  // References the standard Item table

            // When user picks an Item, auto-fill Description and Price
            trigger OnValidate()
            var
                Item: Record Item;
            begin
                if Item.Get("Item No.") then begin
                    Description := Item.Description;
                    "Unit Cost" := Item."Unit Cost";
                    CalcLineAmount();  // Recalculate when item changes
                end;
            end;
        }

        field(4; Description; Text[100])
        {
            Caption = 'Description';
            DataClassification = CustomerContent;
        }

        field(5; Quantity; Decimal)
        {
            Caption = 'Quantity';
            DataClassification = CustomerContent;
            MinValue = 0;

            trigger OnValidate()
            begin
                CalcLineAmount();  // Recalculate when qty changes
            end;
        }

        field(6; "Unit Cost"; Decimal)
        {
            Caption = 'Unit Cost';
            DataClassification = CustomerContent;
            MinValue = 0;

            trigger OnValidate()
            begin
                CalcLineAmount();  // Recalculate when price changes
            end;
        }

        field(7; "Line Amount"; Decimal)
        {
            Caption = 'Line Amount';
            DataClassification = CustomerContent;
            Editable = false;   // Always calculated — user never types here
            BlankZero = true;
        }
    }

    keys
    {
        key(PK; "Request No.", "Line No.")
        {
            Clustered = true;
        }
        // SumIndexField tells BC to maintain a running sum of Line Amount per Request No.
        // This enables CalcSums() in the header to work super fast
        key(AmountKey; "Request No.", "Line Amount")
        {
            SumIndexFields = "Line Amount";
        }
    }

    trigger OnInsert()
    begin
        // Auto-assign line number (10, 20, 30...)
        if "Line No." = 0 then
            "Line No." := GetNextLineNo();
    end;

    trigger OnModify()
    var
        PRHeader: Record "Purchase Request Header";
    begin
        // When a line is saved, update the header total
        if PRHeader.Get("Request No.") then
            PRHeader.CalcTotalAmount();
    end;

    trigger OnDelete()
    var
        PRHeader: Record "Purchase Request Header";
    begin
        // When a line is deleted, update the header total
        if PRHeader.Get("Request No.") then
            PRHeader.CalcTotalAmount();
    end;

    // ─────────────────────────────────────
    // FIELD VALIDATION TRIGGER (on field)
    // ─────────────────────────────────────

    local procedure CalcLineAmount()
    begin
        "Line Amount" := Quantity * "Unit Cost";
    end;

    local procedure GetNextLineNo(): Integer
    var
        PRLine: Record "Purchase Request Line";
    begin
        PRLine.SetRange("Request No.", "Request No.");
        if PRLine.FindLast() then
            exit(PRLine."Line No." + 10000)  // Increment by 10000 (standard BC approach)
        else
            exit(10000);  // First line starts at 10000
    end;
}
```

**🧠 Understand it:**
- The **composite key** `("Request No.", "Line No.")` means no two lines can have the same combination of request + line number.
- `OnValidate()` triggers on a field fire when the user LEAVES that field after changing it. So when you pick Item No. → it auto-fills Description and Cost.
- `SumIndexFields` is a performance trick — BC maintains the sum at the database level so `CalcSums()` is instant even with millions of rows.

---

## Step 4 — The Codeunit (All Business Logic)

> **Why a Codeunit?** Business rules like "you can only submit if lines exist" or "only a manager can approve" don't belong in a table or page. They go in a **Codeunit** — your app's brain.

```al
// File: PRManagement.Codeunit.al

codeunit 50100 "PR Management"
{
    // ─────────────────────────────────────
    // PUBLIC ACTIONS
    // ─────────────────────────────────────

    procedure SubmitRequest(var PRHeader: Record "Purchase Request Header")
    var
        PRLine: Record "Purchase Request Line";
    begin
        // Guard: Can only submit a Draft
        if PRHeader.Status <> PRHeader.Status::Draft then
            Error('Only Draft requests can be submitted. Current status: %1', PRHeader.Status);

        // Guard: Must have at least one line
        PRLine.SetRange("Request No.", PRHeader."No.");
        if PRLine.IsEmpty() then
            Error('Cannot submit a request with no lines. Please add items first.');

        // Guard: All lines must have an Item
        PRLine.SetRange("Item No.", '');
        if not PRLine.IsEmpty() then
            Error('All lines must have an Item No. before submitting.');

        // Change status
        PRHeader.Status := PRHeader.Status::Submitted;
        PRHeader.Modify(true);

        // Fire event — other extensions can subscribe to this
        OnAfterSubmitRequest(PRHeader);

        Message('Purchase Request %1 has been submitted successfully!', PRHeader."No.");
    end;

    procedure ApproveRequest(var PRHeader: Record "Purchase Request Header")
    begin
        // Guard: Can only approve Submitted requests
        if PRHeader.Status <> PRHeader.Status::Submitted then
            Error('Only Submitted requests can be approved.');

        // Guard: Requester cannot approve their own request
        if PRHeader."Requester ID" = CopyStr(UserId(), 1, 50) then
            Error('You cannot approve your own purchase request.');

        // Record who approved and when
        PRHeader.Status := PRHeader.Status::Approved;
        PRHeader."Approved By" := CopyStr(UserId(), 1, 50);
        PRHeader."Approval Date" := Today();
        PRHeader.Modify(true);

        // Fire event
        OnAfterApproveRequest(PRHeader);

        Message('Purchase Request %1 has been approved!', PRHeader."No.");
    end;

    procedure RejectRequest(var PRHeader: Record "Purchase Request Header"; RejectReason: Text[250])
    begin
        // Guard: Can only reject Submitted requests
        if PRHeader.Status <> PRHeader.Status::Submitted then
            Error('Only Submitted requests can be rejected.');

        // Reason is mandatory
        if RejectReason = '' then
            Error('Please provide a reason for rejection.');

        PRHeader.Status := PRHeader.Status::Rejected;
        PRHeader."Rejection Reason" := RejectReason;
        PRHeader.Modify(true);

        // Fire event
        OnAfterRejectRequest(PRHeader);

        Message('Purchase Request %1 has been rejected.', PRHeader."No.");
    end;

    // Reset to Draft (so the requester can edit and resubmit)
    procedure ResetToDraft(var PRHeader: Record "Purchase Request Header")
    begin
        if not (PRHeader.Status in [PRHeader.Status::Submitted, PRHeader.Status::Rejected]) then
            Error('Can only reset Submitted or Rejected requests to Draft.');

        PRHeader.Status := PRHeader.Status::Draft;
        PRHeader."Approved By" := '';
        PRHeader."Approval Date" := 0D;
        PRHeader."Rejection Reason" := '';
        PRHeader.Modify(true);
    end;

    // Summary report helper
    procedure GetRequestSummary(RequestNo: Code[20]): Text[500]
    var
        PRHeader: Record "Purchase Request Header";
        PRLine: Record "Purchase Request Line";
        LineCount: Integer;
        Summary: Text[500];
    begin
        if not PRHeader.Get(RequestNo) then
            exit('Request not found');

        PRLine.SetRange("Request No.", RequestNo);
        LineCount := PRLine.Count();

        Summary := StrSubstNo(
            'Request: %1 | Status: %2 | Lines: %3 | Total: %4 | Requested by: %5',
            PRHeader."No.",
            PRHeader.Status,
            LineCount,
            Format(PRHeader."Total Amount", 0, '<Precision,2:2><Standard Format,0>'),
            PRHeader."Requester ID"
        );

        exit(Summary);
    end;

    // ─────────────────────────────────────
    // EVENTS (publish so others can subscribe)
    // ─────────────────────────────────────

    [IntegrationEvent(false, false)]
    procedure OnAfterSubmitRequest(var PRHeader: Record "Purchase Request Header")
    begin
        // Empty — this is just the event declaration
        // Other codeunits can subscribe and react when a request is submitted
    end;

    [IntegrationEvent(false, false)]
    procedure OnAfterApproveRequest(var PRHeader: Record "Purchase Request Header")
    begin
    end;

    [IntegrationEvent(false, false)]
    procedure OnAfterRejectRequest(var PRHeader: Record "Purchase Request Header")
    begin
    end;
}
```

**🧠 Understand it:**
- Every action starts with **Guards** — conditions that must be true, otherwise `Error()` stops execution completely.
- `Error()` in AL is like `throw new Exception()` in C# — it stops everything, shows a red error, and rolls back any DB changes.
- The events at the bottom are "hooks" — other developers can subscribe to `OnAfterApproveRequest` and react (e.g., send an email, create a Purchase Order) without touching this file.

---

## Step 5 — The Lines Subpage

```al
// File: PRLines.Page.al

page 50102 "PR Lines Subpage"
{
    PageType = ListPart;                        // Embedded list (not standalone)
    SourceTable = "Purchase Request Line";
    Caption = 'Purchase Request Lines';
    AutoSplitKey = true;                        // Auto-assign Line No. when user adds row

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Item No."; Rec."Item No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Select the item to request.';
                }
                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                }
                field(Quantity; Rec.Quantity)
                {
                    ApplicationArea = All;
                }
                field("Unit Cost"; Rec."Unit Cost")
                {
                    ApplicationArea = All;
                }
                field("Line Amount"; Rec."Line Amount")
                {
                    ApplicationArea = All;
                    Style = Strong;  // Bold
                }
            }
        }
    }
}
```

---

## Step 6 — The Card Page (Main UI)

```al
// File: PRCard.Page.al

page 50100 "Purchase Request Card"
{
    PageType = Card;
    SourceTable = "Purchase Request Header";
    Caption = 'Purchase Request';
    ApplicationArea = All;
    UsageCategory = Documents;

    layout
    {
        area(Content)
        {
            // ── HEADER INFO ──
            group(General)
            {
                Caption = 'General';

                field("No."; Rec."No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Auto-generated request number.';
                }
                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                    ToolTip = 'Brief description of what you need.';
                }
                field("Request Date"; Rec."Request Date")
                {
                    ApplicationArea = All;
                }
                field("Requester ID"; Rec."Requester ID")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
                field(Status; Rec.Status)
                {
                    ApplicationArea = All;
                    Editable = false;
                    // Color-code by status
                    StyleExpr = StatusStyle;
                }
                field("Total Amount"; Rec."Total Amount")
                {
                    ApplicationArea = All;
                    Style = Strong;
                }
            }

            // ── APPROVAL INFO (shown only when not Draft) ──
            group(Approval)
            {
                Caption = 'Approval Details';
                Visible = Rec.Status <> Rec.Status::Draft;  // Hide when Draft

                field("Approved By"; Rec."Approved By")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
                field("Approval Date"; Rec."Approval Date")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
                field("Rejection Reason"; Rec."Rejection Reason")
                {
                    ApplicationArea = All;
                    Editable = false;
                    Visible = Rec.Status = Rec.Status::Rejected;  // Only show if rejected
                }
            }

            // ── LINES SUBPAGE ──
            part(Lines; "PR Lines Subpage")
            {
                ApplicationArea = All;
                SubPageLink = "Request No." = field("No.");  // Link lines to this header
                Editable = IsEditable;                        // Lock lines when not Draft
            }
        }
    }

    actions
    {
        area(Processing)
        {
            // ── SUBMIT button ──
            action(Submit)
            {
                Caption = 'Submit for Approval';
                ApplicationArea = All;
                Image = SendApprovalRequest;
                Promoted = true;
                PromotedCategory = Process;
                PromotedIsBig = true;
                Enabled = Rec.Status = Rec.Status::Draft;  // Only enabled when Draft

                trigger OnAction()
                var
                    PRMgmt: Codeunit "PR Management";
                begin
                    PRMgmt.SubmitRequest(Rec);
                    CurrPage.Update(false);  // Refresh the page
                end;
            }

            // ── APPROVE button ──
            action(Approve)
            {
                Caption = 'Approve';
                ApplicationArea = All;
                Image = Approve;
                Promoted = true;
                PromotedCategory = Process;
                PromotedIsBig = true;
                Enabled = Rec.Status = Rec.Status::Submitted;

                trigger OnAction()
                var
                    PRMgmt: Codeunit "PR Management";
                begin
                    if Confirm('Approve purchase request %1?', true, Rec."No.") then begin
                        PRMgmt.ApproveRequest(Rec);
                        CurrPage.Update(false);
                    end;
                end;
            }

            // ── REJECT button ──
            action(Reject)
            {
                Caption = 'Reject';
                ApplicationArea = All;
                Image = Reject;
                Promoted = true;
                PromotedCategory = Process;
                Enabled = Rec.Status = Rec.Status::Submitted;

                trigger OnAction()
                var
                    PRMgmt: Codeunit "PR Management";
                    RejectReason: Text[250];
                begin
                    // Ask for rejection reason inline
                    if not InputDialog('Rejection Reason', 'Please provide a reason:', RejectReason) then
                        exit;

                    PRMgmt.RejectRequest(Rec, RejectReason);
                    CurrPage.Update(false);
                end;
            }

            // ── RESET TO DRAFT ──
            action(ResetDraft)
            {
                Caption = 'Reset to Draft';
                ApplicationArea = All;
                Image = ReOpen;
                Promoted = false;
                Enabled = Rec.Status in [Rec.Status::Submitted, Rec.Status::Rejected];

                trigger OnAction()
                var
                    PRMgmt: Codeunit "PR Management";
                begin
                    if Confirm('Reset request %1 to Draft?', true, Rec."No.") then begin
                        PRMgmt.ResetToDraft(Rec);
                        CurrPage.Update(false);
                    end;
                end;
            }
        }
    }

    // ─────────────────────────────────────
    // PAGE VARIABLES (used for UI logic)
    // ─────────────────────────────────────
    var
        IsEditable: Boolean;
        StatusStyle: Text[50];

    // ─────────────────────────────────────
    // PAGE TRIGGERS
    // ─────────────────────────────────────

    trigger OnAfterGetRecord()
    begin
        // Runs every time a record is loaded — update UI state
        IsEditable := Rec.Status = Rec.Status::Draft;

        // Set color based on status
        case Rec.Status of
            Rec.Status::Draft:
                StatusStyle := 'Standard';
            Rec.Status::Submitted:
                StatusStyle := 'Ambiguous';    // Yellow/orange
            Rec.Status::Approved:
                StatusStyle := 'Favorable';    // Green
            Rec.Status::Rejected:
                StatusStyle := 'Unfavorable';  // Red
        end;
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        // Pre-fill defaults when user starts a new record
        IsEditable := true;
        StatusStyle := 'Standard';
    end;

    // Helper — simple text input dialog
    local procedure InputDialog(Title: Text; Prompt: Text; var Result: Text[250]): Boolean
    begin
        // In a real extension, use a dedicated dialog page
        // This is simplified for learning purposes
        Result := '';
        if not Confirm('%1\%2\(Enter reason then click Yes)', false, Title, Prompt) then
            exit(false);
        exit(true);
    end;
}
```

**🧠 Understand it:**
- `Enabled = Rec.Status = Rec.Status::Draft` — button is automatically greyed out unless condition is true. No extra code needed.
- `Visible = Rec.Status <> Rec.Status::Draft` — entire group disappears when condition is false.
- `StyleExpr = StatusStyle` — the text color (green/red/yellow) is driven by a variable we set in `OnAfterGetRecord()`.
- `OnAfterGetRecord()` fires every time BC loads or refreshes a record — perfect for updating UI state.
- `SubPageLink` glues the Lines subpage to the current header. BC automatically shows only lines where `"Request No." = current "No."`.

---

## Step 7 — The List Page

```al
// File: PRList.Page.al

page 50101 "Purchase Request List"
{
    PageType = List;
    SourceTable = "Purchase Request Header";
    Caption = 'Purchase Requests';
    ApplicationArea = All;
    UsageCategory = Lists;
    CardPageId = "Purchase Request Card";  // Click a row → opens the Card

    layout
    {
        area(Content)
        {
            repeater(Requests)
            {
                field("No."; Rec."No.")
                {
                    ApplicationArea = All;
                }
                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                }
                field("Requester ID"; Rec."Requester ID")
                {
                    ApplicationArea = All;
                }
                field("Request Date"; Rec."Request Date")
                {
                    ApplicationArea = All;
                }
                field(Status; Rec.Status)
                {
                    ApplicationArea = All;
                    StyleExpr = StatusStyle;
                }
                field("Total Amount"; Rec."Total Amount")
                {
                    ApplicationArea = All;
                    Style = Strong;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(NewRequest)
            {
                Caption = 'New Request';
                ApplicationArea = All;
                Image = NewDocument;
                Promoted = true;
                PromotedCategory = New;

                trigger OnAction()
                begin
                    Page.Run(Page::"Purchase Request Card");
                end;
            }

            action(MyRequests)
            {
                Caption = 'My Requests';
                ApplicationArea = All;
                Image = Filter;
                Promoted = true;
                PromotedCategory = Category4;

                trigger OnAction()
                begin
                    // Filter to show only current user's requests
                    Rec.SetRange("Requester ID", CopyStr(UserId(), 1, 50));
                    CurrPage.Update(false);
                end;
            }

            action(PendingApproval)
            {
                Caption = 'Pending Approval';
                ApplicationArea = All;
                Image = Approval;
                Promoted = true;
                PromotedCategory = Category4;

                trigger OnAction()
                begin
                    // Show only submitted requests
                    Rec.SetRange(Status, Rec.Status::Submitted);
                    CurrPage.Update(false);
                end;
            }

            action(ClearFilters)
            {
                Caption = 'Clear Filters';
                ApplicationArea = All;
                Image = ClearFilter;

                trigger OnAction()
                begin
                    Rec.Reset();  // Remove all filters
                    CurrPage.Update(false);
                end;
            }
        }
    }

    var
        StatusStyle: Text[50];

    trigger OnAfterGetRecord()
    begin
        case Rec.Status of
            Rec.Status::Draft:      StatusStyle := 'Standard';
            Rec.Status::Submitted:  StatusStyle := 'Ambiguous';
            Rec.Status::Approved:   StatusStyle := 'Favorable';
            Rec.Status::Rejected:   StatusStyle := 'Unfavorable';
        end;
    end;
}
```

---

## Step 8 — Extending the Standard Item (TableExt + PageExt)

> **Scenario:** The company wants to mark some Items as "Restricted" — meaning they require a second level of approval before purchase.

```al
// File: ItemExt.TableExt.al

tableextension 50100 "Item PR Extension" extends Item
{
    fields
    {
        field(50100; "Requires Extra Approval"; Boolean)
        {
            Caption = 'Requires Extra Approval';
            DataClassification = CustomerContent;

            trigger OnValidate()
            begin
                // If marked as restricted, show a warning
                if "Requires Extra Approval" then
                    Message('This item is now marked as restricted. Purchase requests for this item will require manager approval.');
            end;
        }

        field(50101; "Max Request Qty"; Decimal)
        {
            Caption = 'Max Requestable Quantity';
            DataClassification = CustomerContent;
            MinValue = 0;
            BlankZero = true;
            DecimalPlaces = 0 : 2;
        }
    }
}
```

```al
// File: ItemCardExt.PageExt.al

pageextension 50100 "Item Card PR Ext" extends "Item Card"
{
    layout
    {
        // Add our new fields after the Blocked field
        addafter(Blocked)
        {
            group("Purchase Requests")
            {
                Caption = 'Purchase Request Settings';

                field("Requires Extra Approval"; Rec."Requires Extra Approval")
                {
                    ApplicationArea = All;
                    ToolTip = 'Enable to require extra manager approval for purchase requests of this item.';
                }
                field("Max Request Qty"; Rec."Max Request Qty")
                {
                    ApplicationArea = All;
                    ToolTip = 'Maximum quantity that can be requested in a single request. 0 = no limit.';
                }
            }
        }
    }
}
```

---

## Step 9 — Event Subscriber (React to Item Restriction)

> When someone submits a Purchase Request that contains a **Restricted Item**, we want to automatically flag it and add a note.

```al
// File: PREventSubscriber.Codeunit.al

codeunit 50101 "PR Event Subscriber"
{
    // ─────────────────────────────────────
    // Subscribe to our own PR events
    // ─────────────────────────────────────

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"PR Management", 'OnAfterSubmitRequest', '', false, false)]
    local procedure OnAfterSubmit(var PRHeader: Record "Purchase Request Header")
    var
        PRLine: Record "Purchase Request Line";
        Item: Record Item;
        HasRestrictedItems: Boolean;
        RestrictedList: Text[500];
    begin
        // Check if any line contains a restricted item
        PRLine.SetRange("Request No.", PRHeader."No.");
        if PRLine.FindSet() then
            repeat
                if Item.Get(PRLine."Item No.") then
                    if Item."Requires Extra Approval" then begin
                        HasRestrictedItems := true;
                        RestrictedList += PRLine."Item No." + ', ';
                    end;
            until PRLine.Next() = 0;

        // Warn if restricted items found
        if HasRestrictedItems then begin
            RestrictedList := CopyStr(RestrictedList, 1, StrLen(RestrictedList) - 2);  // Remove trailing comma
            Message('⚠️ Warning: Request %1 contains restricted items (%2) and will require additional approval.',
                PRHeader."No.", RestrictedList);
        end;
    end;

    // ─────────────────────────────────────
    // Subscribe to STANDARD BC events
    // ─────────────────────────────────────

    // React when an Item is deleted — check if it's on any open requests
    [EventSubscriber(ObjectType::Table, Database::Item, 'OnBeforeDeleteEvent', '', false, false)]
    local procedure OnBeforeItemDelete(var Rec: Record Item; RunTrigger: Boolean)
    var
        PRLine: Record "Purchase Request Line";
    begin
        // Block deletion if item is on an open purchase request
        PRLine.SetRange("Item No.", Rec."No.");
        PRLine.SetFilter("Request No.", '<>%1', '');
        if not PRLine.IsEmpty() then
            Error('Cannot delete item %1 because it is referenced in open Purchase Requests.', Rec."No.");
    end;
}
```

**🧠 Understand it:**
- The `[EventSubscriber(...)]` attribute is the "hook". It says: "When `OnAfterSubmitRequest` fires in `PR Management` codeunit, run my `OnAfterSubmit` procedure."
- `Database::Item` refers to the standard Item table. We're blocking deletion of items used in requests — without touching Microsoft's code.
- The `repeat...until PRLine.Next() = 0` pattern is the standard AL loop for iterating all filtered records.

---

## 🔄 The Full Flow — How It All Works Together

```
USER CREATES REQUEST
        │
        ▼
  [OnInsert Trigger]          ← Table: auto-fills No., Date, Requester, Status=Draft
        │
        ▼
  User adds Lines             ← Page: Lines Subpage (PRLines.Page.al)
        │
  [OnValidate - Item No.]     ← Table: auto-fills Description + Unit Cost
  [OnValidate - Quantity]     ← Table: recalculates Line Amount
  [OnModify - Line]           ← Table: updates Header Total Amount
        │
        ▼
  User clicks [Submit]        ← Page action → calls Codeunit
        │
  [SubmitRequest()]           ← Codeunit: validates, changes Status → Submitted
        │
  [OnAfterSubmitRequest]      ← Event fires
        │
  [OnAfterSubmit subscriber]  ← EventSubscriber: checks for restricted items
        │
        ▼
  Manager clicks [Approve]    ← Page action → calls Codeunit
        │
  [ApproveRequest()]          ← Codeunit: validates, sets Approved By + Date
        │
  [OnAfterApproveRequest]     ← Event fires (could trigger email, PO creation, etc.)
        │
        ▼
  REQUEST IS APPROVED ✅
```

---

## 🧪 Test It — Step by Step

Once deployed to your sandbox, here is how to test:

1. Search for **"Purchase Requests"** in BC (the list page)
2. Click **New** → the card opens with auto-filled No., Date, Requester, Status = Draft
3. Fill in Description → "Buy office supplies"
4. Add a line → pick an Item → Quantity fills, Cost fills, Line Amount calculates
5. Add another line → Total Amount on header updates
6. Click **Submit for Approval** → Status turns yellow (Submitted), Submit button greys out
7. Log in as another user (or temporarily remove the self-approval guard for testing)
8. Click **Approve** → Status turns green, Approved By and Date fill in
9. Try clicking Submit again → red Error pops up (already submitted)
10. Go to Item Card → find the new "Purchase Request Settings" group at the bottom

---

## 💡 Key Takeaways from This Example

| What Happened | Concept Learned |
|--------------|----------------|
| `Status` uses `Enum "PR Status"` | Enums for clean, typed option sets |
| `"No."` auto-generated in `OnInsert` | Table triggers for auto-initialization |
| Line Amount = Qty × Cost auto-calculates | `OnValidate` field trigger |
| Deleting a header deletes lines | `OnDelete` cascade logic |
| Submit/Approve/Reject live in Codeunit | Separation of business logic from UI |
| `Error()` stops everything + rolls back | Error handling |
| Actions are Enabled/Disabled by condition | Dynamic UI based on record state |
| `StyleExpr` colors Status by value | Visual feedback without extra fields |
| `SubPageLink` links lines to header | Parent-child page relationship |
| New fields on Item via TableExtension | Extend without modifying base |
| `EventSubscriber` reacts to events | Decoupled, safe extensions |
| `OnBeforeDeleteEvent` on standard Item | Protecting data integrity |

---

*This one app uses: Enum, Table, TableExtension, Page (Card + List + ListPart), PageExtension, Codeunit, Events, EventSubscribers, Triggers (OnInsert, OnDelete, OnModify, OnValidate, OnAfterGetRecord), Records (Get, FindSet, SetRange, Count, IsEmpty, CalcSums), and UI controls (Enabled, Visible, StyleExpr, Promoted actions).*
