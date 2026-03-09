page 50101 "Purchase Request List"
{
    PageType = List;
    SourceTable = "Purchase Request Header";
    Caption = 'Purchase Requests';
    ApplicationArea = All;
    UsageCategory = Lists;
    CardPageId = "Purchase Request Card";

    layout
    {
        area(Content)
        {
            repeater(Requests)
            {
                field("No."; Rec."No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Request number.';
                }
                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                    ToolTip = 'Description of the purchase request.';
                }
                field(Priority; Rec.Priority)
                {
                    ApplicationArea = All;
                    ToolTip = 'Priority level of the request.';
                }
                field("Requester ID"; Rec."Requester ID")
                {
                    ApplicationArea = All;
                    ToolTip = 'User who created the request.';
                }
                field(Department; Rec.Department)
                {
                    ApplicationArea = All;
                    ToolTip = 'Department making the request.';
                }
                field("Request Date"; Rec."Request Date")
                {
                    ApplicationArea = All;
                    ToolTip = 'Date the request was created.';
                }
                field("Need by Date"; Rec."Need by Date")
                {
                    ApplicationArea = All;
                    ToolTip = 'Date by which the items are needed.';
                }
                field(Status; Rec.Status)
                {
                    ApplicationArea = All;
                    StyleExpr = RowStyle;
                    ToolTip = 'Current status of the request.';
                }
                field("Total Amount"; Rec."Total Amount")
                {
                    ApplicationArea = All;
                    Style = Strong;
                    ToolTip = 'Total value of all lines.';
                }
                field("Converted to PO"; Rec."Converted to PO")
                {
                    ApplicationArea = All;
                    ToolTip = 'Indicates whether a Purchase Order has been created from this request.';
                }
            }
        }

        area(FactBoxes)
        {
            part(PRStatsFB; "PR Stats FactBox")
            {
                ApplicationArea = All;
                SubPageLink = "No." = field("No.");
            }
            systempart(Links; Links) { ApplicationArea = All; }
            systempart(Notes; Notes) { ApplicationArea = All; }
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
                ToolTip = 'Create a new purchase request.';

                trigger OnAction()
                begin
                    Page.Run(Page::"Purchase Request Card");
                end;
            }

            action(MyRequests)
            {
                Caption = 'My Requests';
                ApplicationArea = All;
                Image = PersonInCharge;
                Promoted = true;
                PromotedCategory = Category4;
                ToolTip = 'Filter to show only your own requests.';

                trigger OnAction()
                begin
                    Rec.SetRange("Requester ID", CopyStr(UserId(), 1, MaxStrLen(Rec."Requester ID")));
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
                ToolTip = 'Show only requests waiting for approval.';

                trigger OnAction()
                begin
                    Rec.SetRange(Status, "PR Status"::Submitted);
                    CurrPage.Update(false);
                end;
            }

            action(ApprovedRequests)
            {
                Caption = 'Approved';
                ApplicationArea = All;
                Image = Confirm;
                Promoted = true;
                PromotedCategory = Category4;
                ToolTip = 'Show only approved requests.';

                trigger OnAction()
                begin
                    Rec.SetRange(Status, "PR Status"::Approved);
                    CurrPage.Update(false);
                end;
            }

            action(ClearFilters)
            {
                Caption = 'Show All';
                ApplicationArea = All;
                Image = ClearFilter;
                Promoted = true;
                PromotedCategory = Category4;
                ToolTip = 'Remove all active filters and show all requests.';

                trigger OnAction()
                begin
                    Rec.Reset();
                    CurrPage.Update(false);
                end;
            }
        }

        area(Navigation)
        {
            action(PRSetupAction)
            {
                Caption = 'Setup';
                ApplicationArea = All;
                Image = Setup;
                RunObject = page "PR Setup Card";
                ToolTip = 'Configure Purchase Request approval rules and defaults.';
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
                ToolTip = 'Print the selected purchase request.';

                trigger OnAction()
                var
                    PRHeader: Record "Purchase Request Header";
                begin
                    PRHeader.SetRange("No.", Rec."No.");
                    Report.Run(Report::"Purchase Request", true, false, PRHeader);
                end;
            }
        }
    }

    var
        RowStyle: Text[50];

    trigger OnAfterGetRecord()
    begin
        case Rec.Status of
            "PR Status"::Draft:      RowStyle := 'Standard';
            "PR Status"::Submitted:  RowStyle := 'Ambiguous';
            "PR Status"::Approved:   RowStyle := 'Favorable';
            "PR Status"::Rejected:   RowStyle := 'Unfavorable';
        end;
    end;
}
