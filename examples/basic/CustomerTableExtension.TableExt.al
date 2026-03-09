// ─────────────────────────────────────────────────────
// EXAMPLE: Customer Table Extension
// DIFFICULTY: Beginner
// CONCEPT: TableExtension — adding fields to an existing table
// BC VERSION: All
// PLATFORM: Both
// ─────────────────────────────────────────────────────
//
// EXPLANATION:
// To add new fields to a BC standard table (like Customer),
// you use a "tableextension". This adds your fields to the
// existing SQL table without modifying Microsoft's schema.
//
// The fields you add here are available:
// - In AL code via: Customer."My Field"
// - In page extensions via: Rec."My Field"
// - In reports via: Customer."My Field" column
//
// REAL-WORLD USE CASE:
// A company wants to track loyalty program data
// (points balance, VIP status, tier) on each customer.
// ─────────────────────────────────────────────────────

tableextension 50001 "Customer Loyalty Ext" extends Customer
{
    fields
    {
        // ─── Loyalty Points ───
        field(50000; "Loyalty Points"; Integer)
        {
            Caption = 'Loyalty Points';
            DataClassification = CustomerContent;   // REQUIRED for compliance
            MinValue = 0;                           // enforced at DB level
            ToolTip = 'Shows the current loyalty point balance for this customer.';
        }

        // ─── VIP Status ───
        field(50001; "VIP Customer"; Boolean)
        {
            Caption = 'VIP Customer';
            DataClassification = CustomerContent;
            ToolTip = 'Indicates whether this customer is in the VIP tier.';
        }

        // ─── Loyalty Tier (using Enum) ───
        field(50002; "Loyalty Tier"; Enum "Loyalty Tier")
        {
            Caption = 'Loyalty Tier';
            DataClassification = CustomerContent;
            ToolTip = 'Specifies the customer loyalty tier based on accumulated points.';
        }

        // ─── Date Joined Loyalty Program ───
        field(50003; "Loyalty Join Date"; Date)
        {
            Caption = 'Loyalty Join Date';
            DataClassification = CustomerContent;
            ToolTip = 'Specifies the date this customer joined the loyalty program.';

            // OnValidate fires when this field is updated
            trigger OnValidate()
            begin
                // Cannot backdate more than 1 year
                if "Loyalty Join Date" < CalcDate('<-1Y>', Today()) then
                    FieldError("Loyalty Join Date",
                        'Cannot be more than one year in the past.');
            end;
        }
    }
}

// ─────────────────────────────────────────────────────
// IMPORTANT NOTES:
// - Field numbers 50000+ avoid conflicts with Microsoft base app
// - DataClassification is REQUIRED — never omit it
// - Using Enum type (instead of Option) allows other extensions
//   to add values to the enum without modifying this code
// - MinValue/MaxValue are enforced by the database layer
// ─────────────────────────────────────────────────────
