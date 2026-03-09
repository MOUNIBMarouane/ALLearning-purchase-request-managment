// ─────────────────────────────────────────────────────
// EXAMPLE: Enum Definition
// DIFFICULTY: Beginner
// CONCEPT: Enum — defining a named set of values
// BC VERSION: All
// PLATFORM: Both
// ─────────────────────────────────────────────────────
//
// EXPLANATION:
// Enums replace the old "Option" type in AL.
// Advantages over Option:
// - Can be extended by other extensions (Extensible = true)
// - Have their own object with captions and properties
// - Support interface bindings (for strategy pattern)
// - Cleaner to use in case statements
//
// REAL-WORLD USE CASE:
// Define loyalty tiers for a customer loyalty program.
// ─────────────────────────────────────────────────────

enum 50001 "Loyalty Tier"
{
    Extensible = true;   // allows other extensions to add values!
    Caption = 'Loyalty Tier';

    value(0; None)
    {
        Caption = 'None';
    }
    value(1; Bronze)
    {
        Caption = 'Bronze';
    }
    value(2; Silver)
    {
        Caption = 'Silver';
    }
    value(3; Gold)
    {
        Caption = 'Gold';
    }
    value(4; Platinum)
    {
        Caption = 'Platinum';
    }
}

// ─────────────────────────────────────────────────────
// HOW TO USE IN CODE:
//
// var
//     Tier: Enum "Loyalty Tier";
// begin
//     Tier := "Loyalty Tier"::Gold;
//
//     case Tier of
//         "Loyalty Tier"::Gold,
//         "Loyalty Tier"::Platinum:
//             ApplyPremiumDiscount();
//         "Loyalty Tier"::Silver:
//             ApplyStandardDiscount();
//         else
//             // no discount
//     end;
// end;
// ─────────────────────────────────────────────────────
