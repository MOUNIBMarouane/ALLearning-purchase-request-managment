// ─────────────────────────────────────────────────────
// EXAMPLE: Basic Report — Customer Loyalty Summary
// DIFFICULTY: Intermediate
// CONCEPT: Report object with dataset, request page, and RDLC layout
// BC VERSION: All
// PLATFORM: Both
// ─────────────────────────────────────────────────────
//
// EXPLANATION:
// This report demonstrates the full anatomy of an AL report:
// - Dataset with a single dataitem (Customer)
// - Columns exposed to the RDLC layout
// - A request page with filter options
// - Both RDLC and Word layout references
// - A label section for translated captions
// - Calculated columns using procedures
//
// REAL-WORLD USE CASE:
// Print or export a list of all customers showing their
// loyalty points balance, tier, and last activity date.
// Useful for marketing campaigns targeting loyalty members.
// ─────────────────────────────────────────────────────

report 50010 "Customer Loyalty Summary"
{
    Caption = 'Customer Loyalty Summary';
    UsageCategory = ReportsAndAnalysis;
    ApplicationArea = All;
    DefaultRenderingLayout = RDLCLayout;

    // ─── DATASET ─────────────────────────────────────
    dataset
    {
        dataitem(Customer; Customer)
        {
            // Default filters shown on request page
            RequestFilterFields = "No.", "Customer Posting Group", "Loyalty Tier";

            // Only show customers who have joined the loyalty program
            DataItemTableView = where("Loyalty Join Date" = filter(<> ''));

            // ─── Customer columns ───
            column(CustomerNo; "No.") { }
            column(CustomerName; Name) { }
            column(CustomerEmail; "E-Mail") { }
            column(LoyaltyPoints; "Loyalty Points") { }
            column(LoyaltyTier; Format("Loyalty Tier")) { }    // Format() converts enum to text
            column(VIPCustomer; "VIP Customer") { }
            column(JoinDate; "Loyalty Join Date") { }
            column(BalanceLCY; "Balance (LCY)") { }

            // ─── Calculated columns ───
            column(TierLabel; GetTierLabel(Customer."Loyalty Tier")) { }
            column(PointsToNextTier; CalculatePointsToNextTier(Customer."Loyalty Points")) { }

            // ─── Report header columns (same value for every row) ───
            column(CompanyNameHeader; CompanyName()) { }
            column(PrintedByHeader; UserId()) { }
            column(PrintDateHeader; Format(Today(), 0, '<Day,2>/<Month,2>/<Year4>')) { }

            // ─── Label columns ───
            column(ReportTitleCaption; ReportTitleLbl) { }
            column(CustomerNoCaption; Customer.FieldCaption("No.")) { }
            column(NameCaption; Customer.FieldCaption(Name)) { }
            column(LoyaltyPointsCaption; Customer.FieldCaption("Loyalty Points")) { }
            column(TierCaption; TierLbl) { }

            trigger OnPreDataItem()
            begin
                // Calculate grand totals before processing
                TotalCustomers := 0;
                TotalPoints := 0;
            end;

            trigger OnAfterGetRecord()
            begin
                // Accumulate totals
                TotalCustomers += 1;
                TotalPoints += "Loyalty Points";

                // Skip customers with zero points if ShowOnlyWithPoints is checked
                if ShowOnlyWithPoints and ("Loyalty Points" = 0) then
                    CurrReport.Skip();   // skip this record in output
            end;

            trigger OnPostDataItem()
            begin
                // After all records: totals are available for layout footer
            end;
        }
    }

    // ─── REQUEST PAGE ────────────────────────────────
    requestpage
    {
        SaveValues = true;   // remember last settings per user

        layout
        {
            area(Content)
            {
                group(Options)
                {
                    Caption = 'Options';

                    field(ShowOnlyWithPointsField; ShowOnlyWithPoints)
                    {
                        ApplicationArea = All;
                        Caption = 'Only Customers With Points';
                        ToolTip = 'Show only customers who have earned at least 1 loyalty point.';
                    }

                    field(MinPointsField; MinPoints)
                    {
                        ApplicationArea = All;
                        Caption = 'Minimum Points';
                        ToolTip = 'Show only customers with at least this many points.';
                        MinValue = 0;
                    }
                }
            }
        }
    }

    // ─── RENDERING (LAYOUTS) ─────────────────────────
    rendering
    {
        layout(RDLCLayout)
        {
            Type = RDLC;
            LayoutFile = 'Reports/CustomerLoyaltySummary.rdlc';
            Caption = 'Customer Loyalty Summary (RDLC)';
        }
        layout(WordLayout)
        {
            Type = Word;
            LayoutFile = 'Reports/CustomerLoyaltySummary.docx';
            Caption = 'Customer Loyalty Summary (Word)';
        }
    }

    // ─── LABELS ──────────────────────────────────────
    labels
    {
        ReportTitleLbl = 'Customer Loyalty Summary';
        TierLbl = 'Tier';
        PointsLbl = 'Points';
        TotalLbl = 'Total';
        PageLbl = 'Page';
    }

    // ─── VARIABLES ───────────────────────────────────
    var
        ShowOnlyWithPoints: Boolean;
        MinPoints: Integer;
        TotalCustomers: Integer;
        TotalPoints: Integer;

    // ─── LOCAL PROCEDURES ────────────────────────────

    local procedure GetTierLabel(Tier: Enum "Loyalty Tier"): Text
    begin
        case Tier of
            "Loyalty Tier"::Platinum:
                exit('⭐ Platinum');
            "Loyalty Tier"::Gold:
                exit('🥇 Gold');
            "Loyalty Tier"::Silver:
                exit('🥈 Silver');
            "Loyalty Tier"::Bronze:
                exit('🥉 Bronze');
            else
                exit('Standard');
        end;
    end;

    local procedure CalculatePointsToNextTier(CurrentPoints: Integer): Integer
    begin
        if CurrentPoints < 100 then exit(100 - CurrentPoints);
        if CurrentPoints < 500 then exit(500 - CurrentPoints);
        if CurrentPoints < 2000 then exit(2000 - CurrentPoints);
        if CurrentPoints < 5000 then exit(5000 - CurrentPoints);
        exit(0);   // already Platinum
    end;
}

// ─────────────────────────────────────────────────────
// RDLC LAYOUT NOTES:
// After building this report, export a blank RDLC from BC:
//   Report Layout Selection → Select Report → Edit Layout
//
// In SQL Server Report Builder:
// - Add a Tablix bound to Customer_Customer dataset
// - Add columns: CustomerNo, CustomerName, LoyaltyPoints, TierLabel
// - Add a group header with CompanyNameHeader
// - Add a group footer with TotalCustomers, TotalPoints
//
// COMMON MISTAKES:
// 1. Column names with spaces break RDLC field binding
//    → Always use camelCase: "customerName" not "Customer Name"
// 2. Forgetting CurrReport.Skip() only works in OnAfterGetRecord
// 3. RequestFilterFields shown on request page, not just filters
//    → The user can clear them; validate in OnPreDataItem if critical
// ─────────────────────────────────────────────────────
