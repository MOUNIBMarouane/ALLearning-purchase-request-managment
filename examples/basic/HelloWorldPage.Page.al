// ─────────────────────────────────────────────────────
// EXAMPLE: Hello World Page Extension
// DIFFICULTY: Beginner
// CONCEPT: PageExtension — adding a field to an existing page
// BC VERSION: All
// PLATFORM: Both
// ─────────────────────────────────────────────────────
//
// EXPLANATION:
// In AL you cannot modify the base application directly.
// Instead you use a "pageextension" to add fields and actions
// to existing BC pages. This is the most basic AL object.
//
// REAL-WORLD USE CASE:
// A company wants to show a custom "VIP Customer" indicator
// on the standard Customer Card page without modifying
// Microsoft's code.
// ─────────────────────────────────────────────────────

pageextension 50000 "Hello World - Customer Card" extends "Customer Card"
{
    layout
    {
        // AddAfter places your field below an existing field
        addafter(Name)
        {
            field("VIP Customer"; Rec."VIP Customer")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies whether this customer is a VIP.';
                // Style changes the visual appearance based on value
                Style = Favorable;
                StyleExpr = Rec."VIP Customer";
            }
        }
    }

    actions
    {
        addlast(processing)
        {
            action(MarkAsVIP)
            {
                Caption = 'Mark as VIP';
                ApplicationArea = All;
                Image = Customer;
                ToolTip = 'Mark this customer as a VIP customer.';

                trigger OnAction()
                begin
                    // Direct record modification from a page action
                    Rec."VIP Customer" := true;
                    Rec.Modify(true);  // true = run OnModify trigger
                    Message('Customer %1 has been marked as VIP.', Rec.Name);
                end;
            }
        }
    }
}

// ─────────────────────────────────────────────────────
// COMMON MISTAKES:
// 1. Using Rec.Modify() without true = skips OnModify trigger
// 2. Forgetting ApplicationArea = All = field won't show
// 3. Forgetting ToolTip = AppSourceCop error
// 4. Trying to add a field to the page that doesn't exist
//    on the source table — you must add it via tableextension first
// ─────────────────────────────────────────────────────
