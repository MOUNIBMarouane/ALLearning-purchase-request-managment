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
            group(General)
            {
                Caption = 'General';

                field("No."; Rec."No.")
                {
                    ApplicationArea = All;
                    Importance = Promoted;
                    ToolTip = 'Auto-generated request number.';
                }
                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                    Importance = Promoted;
                    ShowMandatory = true;
                    ToolTip = 'Brief description of this purchase request.';
                }
                field(Status; Rec.Status)
                {
                    ApplicationArea = All;
                    Editable = false;
                    Importance = Promoted;
                    StyleExpr = StatusStyle;
                    ToolTip = 'Current workflow status of the request.';
                }
                field(Priority; Rec.Priority)
                {
                    ApplicationArea = All;
                    Editable = IsEditable;
                    ToolTip = 'Priority level for this request.';
                }
                field("Requester ID"; Rec."Requester ID")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'The user who created this request.';
                }
                field("Request Date"; Rec."Request Date")
                {
                    ApplicationArea = All;
                    Editable = IsEditable;
                    ToolTip = 'Date the request was created.';
                }
                field("Need by Date"; Rec."Need by Date")
                {
                    ApplicationArea = All;
                    Editable = IsEditable;
                    ToolTip = 'Date by which the items are needed.';
                }
                field(Department; Rec.Department)
                {
                    ApplicationArea = All;
                    Editable = IsEditable;
                    ToolTip = 'Department that is making this purchase request.';
                }
                field("Total Amount"; Rec."Total Amount")
                {
                    ApplicationArea = All;
                    Style = Strong;
                    ToolTip = 'Calculated total of all line amounts.';
                }
            }

            group(ApprovalDetails)
            {
                Caption = 'Approval Details';
                Visible = ShowApprovalGroup;

                field("Approved By"; Rec."Approved By")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'User who approved this request.';
                }
                field("Approval Date"; Rec."Approval Date")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Date the request was approved.';
                }
                field("Rejection Reason"; Rec."Rejection Reason")
                {
                    ApplicationArea = All;
                    Editable = false;
                    MultiLine = true;
                    Visible = ShowRejectionReason;
                    ToolTip = 'Reason provided when the request was rejected.';
                }
            }

            group(POReference)
            {
                Caption = 'Purchase Order';
                Visible = Rec."Converted to PO";

                field("Purchase Order No."; Rec."Purchase Order No.")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'The Purchase Order number(s) created from this request.';
                }
            }

            part(Lines; "PR Lines Subpage")
            {
                ApplicationArea = All;
                SubPageLink = "Request No." = field("No.");
                Editable = IsEditable;
                UpdatePropagation = Both;
            }
        }

        area(FactBoxes)
        {
            systempart(Links; Links) { ApplicationArea = All; }
            systempart(Notes; Notes) { ApplicationArea = All; }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Submit)
            {
                Caption = 'Submit for Approval';
                ApplicationArea = All;
                Image = SendApprovalRequest;
                Promoted = true;
                PromotedCategory = Process;
                PromotedIsBig = true;
                Enabled = IsEditable;
                ToolTip = 'Submit this request for approval. Status changes from Draft to Submitted.';

                trigger OnAction()
                var
                    PRMgmt: Codeunit "PR Management";
                begin
                    if not Confirm('Submit Purchase Request %1 for approval?', true, Rec."No.") then
                        exit;
                    PRMgmt.SubmitRequest(Rec);
                    CurrPage.Update(false);
                end;
            }

            action(Approve)
            {
                Caption = 'Approve';
                ApplicationArea = All;
                Image = Approve;
                Promoted = true;
                PromotedCategory = Process;
                PromotedIsBig = true;
                Enabled = CanApprove;
                ToolTip = 'Approve this purchase request.';

                trigger OnAction()
                var
                    PRMgmt: Codeunit "PR Management";
                begin
                    if not Confirm('Approve Purchase Request %1?\Total Amount: %2',
                            true, Rec."No.", Rec."Total Amount") then
                        exit;
                    PRMgmt.ApproveRequest(Rec);
                    CurrPage.Update(false);
                end;
            }

            action(Reject)
            {
                Caption = 'Reject';
                ApplicationArea = All;
                Image = Reject;
                Promoted = true;
                PromotedCategory = Process;
                PromotedIsBig = true;
                Enabled = CanApprove;
                ToolTip = 'Reject this purchase request. A reason is required.';

                trigger OnAction()
                var
                    PRMgmt: Codeunit "PR Management";
                    RejectDialog: Page "PR Reject Reason Dialog";
                    RejectReason: Text[250];
                begin
                    RejectDialog.LookupMode(true);
                    if RejectDialog.RunModal() <> Action::LookupOK then
                        exit;
                    RejectReason := RejectDialog.GetReason();
                    if RejectReason = '' then exit;
                    PRMgmt.RejectRequest(Rec, RejectReason);
                    CurrPage.Update(false);
                end;
            }

            action(ResetToDraft)
            {
                Caption = 'Reset to Draft';
                ApplicationArea = All;
                Image = ReOpen;
                Promoted = true;
                PromotedCategory = Process;
                Enabled = CanReset;
                ToolTip = 'Return this request to Draft so it can be edited and resubmitted.';

                trigger OnAction()
                var
                    PRMgmt: Codeunit "PR Management";
                begin
                    if not Confirm('Reset Purchase Request %1 back to Draft?', false, Rec."No.") then
                        exit;
                    PRMgmt.ResetToDraft(Rec);
                    CurrPage.Update(false);
                end;
            }

            action(CreatePurchaseOrder)
            {
                Caption = 'Create Purchase Order';
                ApplicationArea = All;
                Image = NewOrder;
                Promoted = true;
                PromotedCategory = Process;
                PromotedIsBig = true;
                Enabled = CanCreatePO;
                ToolTip = 'Convert this approved request into Purchase Orders (one per unique vendor on the lines).';

                trigger OnAction()
                var
                    PRMgmt: Codeunit "PR Management";
                begin
                    if not Confirm(
                        'Create Purchase Order(s) from request %1?\One PO will be created per unique Vendor on the lines.',
                        true, Rec."No.") then
                        exit;
                    PRMgmt.CreatePurchaseOrders(Rec);
                    CurrPage.Update(false);
                end;
            }
        }

        area(Reporting)
        {
            action(PrintRequest)
            {
                Caption = 'Print';
                ApplicationArea = All;
                Image = Print;
                Promoted = true;
                PromotedCategory = Report;
                ToolTip = 'Print this purchase request.';

                trigger OnAction()
                var
                    PRHeaderToPrint: Record "Purchase Request Header";
                begin
                    PRHeaderToPrint.SetRange("No.", Rec."No.");
                    Report.Run(Report::"Purchase Request", true, false, PRHeaderToPrint);
                end;
            }
        }

        area(Navigation)
        {
            action(OpenPurchaseOrder)
            {
                Caption = 'View Purchase Order';
                ApplicationArea = All;
                Image = Order;
                Enabled = Rec."Converted to PO";
                ToolTip = 'Open the Purchase Order created from this request.';

                trigger OnAction()
                var
                    PurchHeader: Record "Purchase Header";
                begin
                    PurchHeader.SetRange("Document Type", PurchHeader."Document Type"::Order);
                    PurchHeader.SetRange("Your Reference", Rec."No.");
                    if not PurchHeader.IsEmpty() then
                        Page.Run(Page::"Purchase Order List", PurchHeader)
                    else
                        Message('No Purchase Orders found for request %1.', Rec."No.");
                end;
            }

            action(PRSetupAction)
            {
                Caption = 'Setup';
                ApplicationArea = All;
                Image = Setup;
                RunObject = page "PR Setup Card";
                ToolTip = 'Configure Purchase Request approval rules and defaults.';
            }
        }
    }

    var
        StatusStyle: Text[50];
        IsEditable: Boolean;
        CanApprove: Boolean;
        CanReset: Boolean;
        CanCreatePO: Boolean;
        ShowApprovalGroup: Boolean;
        ShowRejectionReason: Boolean;

    trigger OnAfterGetRecord()
    begin
        RefreshState();
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    var
        PRSetup: Record "PR Setup";
    begin
        PRSetup := PRSetup.GetSetup();
        if PRSetup."Default Department" <> '' then
            Rec.Department := PRSetup."Default Department";
        RefreshState();
    end;

    trigger OnOpenPage()
    begin
        RefreshState();
    end;

    local procedure RefreshState()
    begin
        IsEditable := Rec.Status = "PR Status"::Draft;
        CanApprove := Rec.Status = "PR Status"::Submitted;
        CanReset := Rec.Status in ["PR Status"::Submitted, "PR Status"::Rejected];
        CanCreatePO := (Rec.Status = "PR Status"::Approved) and (not Rec."Converted to PO");
        ShowApprovalGroup := Rec.Status <> "PR Status"::Draft;
        ShowRejectionReason := Rec.Status = "PR Status"::Rejected;

        case Rec.Status of
            "PR Status"::Draft:      StatusStyle := 'Standard';
            "PR Status"::Submitted:  StatusStyle := 'Ambiguous';
            "PR Status"::Approved:   StatusStyle := 'Favorable';
            "PR Status"::Rejected:   StatusStyle := 'Unfavorable';
        end;
    end;
}
