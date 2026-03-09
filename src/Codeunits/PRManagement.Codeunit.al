codeunit 50100 "PR Management"
{
    // ─────────────────────────────────────────────────────────────────
    // PUBLIC WORKFLOW ACTIONS
    // ─────────────────────────────────────────────────────────────────

    procedure SubmitRequest(var PRHeader: Record "Purchase Request Header")
    var
        PRLine: Record "Purchase Request Line";
        PRSetup: Record "PR Setup";
        IsHandled: Boolean;
    begin
        IsHandled := false;
        OnBeforeSubmitRequest(PRHeader, IsHandled);
        if IsHandled then exit;

        PRHeader.TestField(Description);

        if PRHeader.Status <> PRHeader.Status::Draft then
            Error('Only Draft requests can be submitted. Current status: %1', PRHeader.Status);

        PRLine.SetRange("Request No.", PRHeader."No.");
        if PRLine.IsEmpty() then
            Error('Cannot submit a request with no lines. Please add at least one item.');

        PRLine.SetRange("Item No.", '');
        if not PRLine.IsEmpty() then
            Error('All lines must have an Item No. before submitting.');

        PRSetup := PRSetup.GetSetup();

        if PRSetup."Require Vendor on Lines" then begin
            PRLine.Reset();
            PRLine.SetRange("Request No.", PRHeader."No.");
            PRLine.SetRange("Vendor No.", '');
            if not PRLine.IsEmpty() then
                Error('Setup requires a Vendor No. on all lines before submitting.');
        end;

        if PRSetup."Require Justification" then begin
            PRLine.Reset();
            PRLine.SetRange("Request No.", PRHeader."No.");
            PRLine.SetRange(Justification, '');
            if not PRLine.IsEmpty() then
                Error('Setup requires a Justification on all lines before submitting.');
        end;

        // Auto-Approval when amount is below threshold
        if (PRSetup."Auto Approval Threshold" > 0) and
           (PRHeader."Total Amount" <= PRSetup."Auto Approval Threshold")
        then begin
            PRHeader.Status := PRHeader.Status::Approved;
            PRHeader."Approved By" := CopyStr(UserId(), 1, MaxStrLen(PRHeader."Approved By"));
            PRHeader."Approval Date" := Today();
            PRHeader.Modify(true);
            OnAfterApproveRequest(PRHeader);
            Message('Purchase Request %1 was automatically approved (below threshold of %2).',
                PRHeader."No.", PRSetup."Auto Approval Threshold");
            exit;
        end;

        PRHeader.Status := PRHeader.Status::Submitted;
        PRHeader.Modify(true);

        OnAfterSubmitRequest(PRHeader);
        Message('Purchase Request %1 has been submitted for approval.', PRHeader."No.");
    end;

    procedure ApproveRequest(var PRHeader: Record "Purchase Request Header")
    var
        PRSetup: Record "PR Setup";
        IsHandled: Boolean;
    begin
        IsHandled := false;
        OnBeforeApproveRequest(PRHeader, IsHandled);
        if IsHandled then exit;

        if PRHeader.Status <> PRHeader.Status::Submitted then
            Error('Only Submitted requests can be approved. Current status: %1', PRHeader.Status);

        // Self-approval guard — check the setup flag.
        // For single-user environments: set "Allow Self Approval" = TRUE in PR Setup.
        PRSetup := PRSetup.GetSetup();
        if not PRSetup."Allow Self Approval" then
            if PRHeader."Requester ID" = CopyStr(UserId(), 1, MaxStrLen(PRHeader."Requester ID")) then
                Error('You cannot approve your own request. Enable "Allow Self Approval" in PR Setup for single-user environments.');

        PRHeader.Status := PRHeader.Status::Approved;
        PRHeader."Approved By" := CopyStr(UserId(), 1, MaxStrLen(PRHeader."Approved By"));
        PRHeader."Approval Date" := Today();
        PRHeader.Modify(true);

        OnAfterApproveRequest(PRHeader);
        Message('Purchase Request %1 has been approved.', PRHeader."No.");
    end;

    procedure RejectRequest(var PRHeader: Record "Purchase Request Header"; RejectReason: Text[250])
    var
        IsHandled: Boolean;
    begin
        IsHandled := false;
        OnBeforeRejectRequest(PRHeader, RejectReason, IsHandled);
        if IsHandled then exit;

        if PRHeader.Status <> PRHeader.Status::Submitted then
            Error('Only Submitted requests can be rejected. Current status: %1', PRHeader.Status);

        if RejectReason = '' then
            Error('A rejection reason must be provided.');

        PRHeader.Status := PRHeader.Status::Rejected;
        PRHeader."Rejection Reason" := RejectReason;
        PRHeader.Modify(true);

        OnAfterRejectRequest(PRHeader);
        Message('Purchase Request %1 has been rejected.', PRHeader."No.");
    end;

    procedure ResetToDraft(var PRHeader: Record "Purchase Request Header")
    begin
        if not (PRHeader.Status in [PRHeader.Status::Submitted, PRHeader.Status::Rejected]) then
            Error('Only Submitted or Rejected requests can be reset to Draft.');

        if PRHeader."Converted to PO" then
            Error('Cannot reset a request already converted to Purchase Order %1.',
                PRHeader."Purchase Order No.");

        PRHeader.Status := PRHeader.Status::Draft;
        PRHeader."Approved By" := '';
        PRHeader."Approval Date" := 0D;
        PRHeader."Rejection Reason" := '';
        PRHeader.Modify(true);
    end;

    // ─────────────────────────────────────────────────────────────────
    // PURCHASE ORDER CREATION — one PO per vendor
    // ─────────────────────────────────────────────────────────────────

    procedure CreatePurchaseOrders(var PRHeader: Record "Purchase Request Header")
    var
        PRLine: Record "Purchase Request Line";
        VendorList: List of [Code[20]];
        VendorNo: Code[20];
        PONo: Code[20];
        CreatedMsg: Text;
        POCount: Integer;
    begin
        if PRHeader.Status <> PRHeader.Status::Approved then
            Error('Only Approved requests can be converted to Purchase Orders.');

        if PRHeader."Converted to PO" then
            Error('This request was already converted to Purchase Order %1.',
                PRHeader."Purchase Order No.");

        PRLine.SetRange("Request No.", PRHeader."No.");
        if PRLine.IsEmpty() then
            Error('No lines found on request %1.', PRHeader."No.");

        PRLine.SetRange("Item No.", '');
        if not PRLine.IsEmpty() then
            Error('All lines must have an Item No. before creating a Purchase Order.');

        PRLine.Reset();
        PRLine.SetRange("Request No.", PRHeader."No.");
        PRLine.SetRange("Vendor No.", '');
        if not PRLine.IsEmpty() then
            Error('All lines must have a Vendor No. before creating Purchase Orders.');

        // Collect unique vendors
        PRLine.Reset();
        PRLine.SetRange("Request No.", PRHeader."No.");
        if PRLine.FindSet() then
            repeat
                if not VendorList.Contains(PRLine."Vendor No.") then
                    VendorList.Add(PRLine."Vendor No.");
            until PRLine.Next() = 0;

        // One PO per vendor
        foreach VendorNo in VendorList do begin
            PONo := CreateSinglePO(PRHeader, VendorNo);
            CreatedMsg += PONo + ' ';
            POCount += 1;
        end;

        PRHeader."Converted to PO" := true;
        // Store first PO No. for quick reference
        PRHeader."Purchase Order No." := CopyStr(CreatedMsg, 1, MaxStrLen(PRHeader."Purchase Order No."));
        PRHeader.Modify(true);

        Message('%1 Purchase Order(s) created successfully:\%2', POCount, CreatedMsg);
    end;

    local procedure CreateSinglePO(PRHeader: Record "Purchase Request Header"; VendorNo: Code[20]): Code[20]
    var
        PurchHeader: Record "Purchase Header";
        PurchLine: Record "Purchase Line";
        PRLine: Record "Purchase Request Line";
        NextLineNo: Integer;
    begin
        PurchHeader.Init();
        PurchHeader."Document Type" := PurchHeader."Document Type"::Order;
        PurchHeader.Insert(true);

        PurchHeader.Validate("Buy-from Vendor No.", VendorNo);
        PurchHeader."Your Reference" := PRHeader."No.";
        if PRHeader."Need by Date" <> 0D then
            PurchHeader."Expected Receipt Date" := PRHeader."Need by Date";
        PurchHeader.Modify(true);

        NextLineNo := 10000;
        PRLine.SetRange("Request No.", PRHeader."No.");
        PRLine.SetRange("Vendor No.", VendorNo);
        if PRLine.FindSet() then
            repeat
                PurchLine.Init();
                PurchLine."Document Type" := PurchHeader."Document Type";
                PurchLine."Document No." := PurchHeader."No.";
                PurchLine."Line No." := NextLineNo;
                PurchLine.Validate(Type, PurchLine.Type::Item);
                PurchLine.Validate("No.", PRLine."Item No.");
                PurchLine.Validate(Quantity, PRLine.Quantity);
                PurchLine.Validate("Direct Unit Cost", PRLine."Unit Cost");
                if PRLine."Unit of Measure Code" <> '' then
                    PurchLine.Validate("Unit of Measure Code", PRLine."Unit of Measure Code");
                if PRLine."Requested Delivery Date" <> 0D then
                    PurchLine."Expected Receipt Date" := PRLine."Requested Delivery Date";
                PurchLine.Description := PRLine.Description;
                PurchLine.Insert(true);
                NextLineNo += 10000;
            until PRLine.Next() = 0;

        OnAfterCreatePurchaseOrder(PRHeader, PurchHeader);
        exit(PurchHeader."No.");
    end;

    // ─────────────────────────────────────────────────────────────────
    // INTEGRATION EVENTS
    // ─────────────────────────────────────────────────────────────────

    [IntegrationEvent(false, false)]
    procedure OnBeforeSubmitRequest(var PRHeader: Record "Purchase Request Header"; var IsHandled: Boolean)
    begin
    end;

    [IntegrationEvent(false, false)]
    procedure OnAfterSubmitRequest(var PRHeader: Record "Purchase Request Header")
    begin
    end;

    [IntegrationEvent(false, false)]
    procedure OnBeforeApproveRequest(var PRHeader: Record "Purchase Request Header"; var IsHandled: Boolean)
    begin
    end;

    [IntegrationEvent(false, false)]
    procedure OnAfterApproveRequest(var PRHeader: Record "Purchase Request Header")
    begin
    end;

    [IntegrationEvent(false, false)]
    procedure OnBeforeRejectRequest(var PRHeader: Record "Purchase Request Header"; var RejectReason: Text[250]; var IsHandled: Boolean)
    begin
    end;

    [IntegrationEvent(false, false)]
    procedure OnAfterRejectRequest(var PRHeader: Record "Purchase Request Header")
    begin
    end;

    [IntegrationEvent(false, false)]
    procedure OnAfterCreatePurchaseOrder(var PRHeader: Record "Purchase Request Header"; var PurchHeader: Record "Purchase Header")
    begin
    end;
}
