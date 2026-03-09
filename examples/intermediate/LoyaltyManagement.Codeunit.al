// ─────────────────────────────────────────────────────
// EXAMPLE: Management Codeunit with Events
// DIFFICULTY: Intermediate
// CONCEPT: Codeunit — business logic with Integration Events
// BC VERSION: All
// PLATFORM: Both
// ─────────────────────────────────────────────────────
//
// EXPLANATION:
// This codeunit follows the professional AL pattern:
// 1. Public API (procedures called by pages/reports)
// 2. Private implementation (local procedures)
// 3. Integration events for extensibility
// 4. Error handling with descriptive messages
//
// Every significant operation fires OnBefore/OnAfter events
// so other extensions can react to or modify behavior.
// ─────────────────────────────────────────────────────

codeunit 50010 "Loyalty Points Mgt."
{
    // ─── PUBLIC API ──────────────────────────────────

    /// <summary>
    /// Add loyalty points to a customer's balance.
    /// Fires OnBeforeAddPoints and OnAfterAddPoints events.
    /// </summary>
    procedure AddPoints(CustomerNo: Code[20]; Points: Integer)
    var
        IsHandled: Boolean;
    begin
        // Validate inputs
        if CustomerNo = '' then
            Error(CustomerNoEmptyErr);
        if Points <= 0 then
            Error(PointsMustBePositiveErr, Points);

        // Fire Before event — allows other extensions to intercept
        OnBeforeAddPoints(CustomerNo, Points, IsHandled);
        if IsHandled then exit;

        // Do the work
        DoAddPoints(CustomerNo, Points);
        UpdateTier(CustomerNo);

        // Fire After event — allows other extensions to react
        OnAfterAddPoints(CustomerNo, Points);
    end;

    /// <summary>
    /// Redeem loyalty points from a customer's balance.
    /// Errors if insufficient points.
    /// </summary>
    procedure RedeemPoints(CustomerNo: Code[20]; Points: Integer): Boolean
    var
        Customer: Record Customer;
        IsHandled: Boolean;
        Success: Boolean;
    begin
        if Points <= 0 then
            Error(PointsMustBePositiveErr, Points);

        Customer.Get(CustomerNo);
        if Customer."Loyalty Points" < Points then
            Error(InsufficientPointsErr,
                Customer."Loyalty Points", Points);

        OnBeforeRedeemPoints(CustomerNo, Points, IsHandled);
        if IsHandled then exit(false);

        DoRedeemPoints(CustomerNo, Points);
        Success := true;

        OnAfterRedeemPoints(CustomerNo, Points);
        exit(Success);
    end;

    /// <summary>
    /// Recalculate and update the loyalty tier for a customer.
    /// </summary>
    procedure UpdateTier(CustomerNo: Code[20])
    var
        Customer: Record Customer;
        NewTier: Enum "Loyalty Tier";
        OldTier: Enum "Loyalty Tier";
    begin
        Customer.Get(CustomerNo);
        OldTier := Customer."Loyalty Tier";
        NewTier := CalculateTier(Customer."Loyalty Points");

        if NewTier <> OldTier then begin
            Customer."Loyalty Tier" := NewTier;
            Customer."VIP Customer" := NewTier in
                ["Loyalty Tier"::Gold, "Loyalty Tier"::Platinum];
            Customer.Modify(true);

            OnAfterTierChanged(CustomerNo, OldTier, NewTier);
        end;
    end;

    // ─── PRIVATE IMPLEMENTATION ───────────────────────

    local procedure DoAddPoints(CustomerNo: Code[20]; Points: Integer)
    var
        Customer: Record Customer;
        Entry: Record "Loyalty Entry";
    begin
        // Update customer balance
        Customer.LockTable();              // prevent concurrent modification
        Customer.Get(CustomerNo);
        Customer."Loyalty Points" += Points;
        Customer.Modify(true);

        // Log the transaction
        Entry.Init();
        Entry."Customer No." := CustomerNo;
        Entry."Entry Type" := Entry."Entry Type"::Earned;
        Entry.Points := Points;
        Entry."Transaction Date" := Today();
        Entry."Balance After" := Customer."Loyalty Points";
        Entry.Insert(true);
    end;

    local procedure DoRedeemPoints(CustomerNo: Code[20]; Points: Integer)
    var
        Customer: Record Customer;
        Entry: Record "Loyalty Entry";
    begin
        Customer.LockTable();
        Customer.Get(CustomerNo);
        Customer."Loyalty Points" -= Points;
        Customer.Modify(true);

        Entry.Init();
        Entry."Customer No." := CustomerNo;
        Entry."Entry Type" := Entry."Entry Type"::Redeemed;
        Entry.Points := Points;
        Entry."Transaction Date" := Today();
        Entry."Balance After" := Customer."Loyalty Points";
        Entry.Insert(true);
    end;

    local procedure CalculateTier(Points: Integer): Enum "Loyalty Tier"
    begin
        if Points >= 5000 then exit("Loyalty Tier"::Platinum);
        if Points >= 2000 then exit("Loyalty Tier"::Gold);
        if Points >= 500 then exit("Loyalty Tier"::Silver);
        if Points >= 100 then exit("Loyalty Tier"::Bronze);
        exit("Loyalty Tier"::None);
    end;

    // ─── INTEGRATION EVENTS ───────────────────────────

    [IntegrationEvent(false, false)]
    local procedure OnBeforeAddPoints(
        CustomerNo: Code[20];
        var Points: Integer;
        var IsHandled: Boolean)
    begin
        // Intentionally empty — this is a hook point
    end;

    [IntegrationEvent(false, false)]
    local procedure OnAfterAddPoints(
        CustomerNo: Code[20];
        Points: Integer)
    begin
    end;

    [IntegrationEvent(false, false)]
    local procedure OnBeforeRedeemPoints(
        CustomerNo: Code[20];
        var Points: Integer;
        var IsHandled: Boolean)
    begin
    end;

    [IntegrationEvent(false, false)]
    local procedure OnAfterRedeemPoints(
        CustomerNo: Code[20];
        Points: Integer)
    begin
    end;

    [IntegrationEvent(false, false)]
    local procedure OnAfterTierChanged(
        CustomerNo: Code[20];
        OldTier: Enum "Loyalty Tier";
        NewTier: Enum "Loyalty Tier")
    begin
    end;

    // ─── ERROR LABELS ────────────────────────────────

    var
        CustomerNoEmptyErr: Label 'Customer number cannot be empty.';
        PointsMustBePositiveErr: Label 'Points must be greater than zero. Provided: %1.', Comment = '%1 = the invalid points value';
        InsufficientPointsErr: Label 'Cannot redeem %2 points. Customer only has %1 points available.', Comment = '%1 = available points, %2 = requested points';
}
