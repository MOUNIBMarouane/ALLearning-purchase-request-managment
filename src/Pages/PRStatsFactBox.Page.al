page 50105 "PR Stats FactBox"
{
    PageType = CardPart;
    SourceTable = "Purchase Request Header";
    Caption = 'Request Details';
    RefreshOnActivate = true;

    layout
    {
        area(Content)
        {
            field(StatusDisplay; Rec.Status)
            {
                ApplicationArea = All;
                Caption = 'Status';
                Editable = false;
                StyleExpr = StatusStyle;
                ToolTip = 'Current status of the request.';
            }
            field(TotalAmountDisplay; Rec."Total Amount")
            {
                ApplicationArea = All;
                Caption = 'Total Amount';
                Editable = false;
                Style = Strong;
                ToolTip = 'Total value of all lines on this request.';
            }
            field(LineCount; LineCount)
            {
                ApplicationArea = All;
                Caption = 'No. of Lines';
                Editable = false;
                ToolTip = 'Number of lines on this request.';
            }
            field(ApprovedByDisplay; Rec."Approved By")
            {
                ApplicationArea = All;
                Caption = 'Approved By';
                Editable = false;
                ToolTip = 'User who approved this request.';
                Visible = IsApproved;
            }
            field(ApprovalDateDisplay; Rec."Approval Date")
            {
                ApplicationArea = All;
                Caption = 'Approval Date';
                Editable = false;
                ToolTip = 'Date the request was approved.';
                Visible = IsApproved;
            }
            field(ConvertedToPODisplay; Rec."Converted to PO")
            {
                ApplicationArea = All;
                Caption = 'Purchase Order Created';
                Editable = false;
                ToolTip = 'Indicates whether a Purchase Order was created from this request.';
            }
            field(PONoDisplay; Rec."Purchase Order No.")
            {
                ApplicationArea = All;
                Caption = 'Purchase Order No.';
                Editable = false;
                ToolTip = 'The Purchase Order(s) created from this request.';
                Visible = Rec."Converted to PO";
            }
        }
    }

    var
        LineCount: Integer;
        StatusStyle: Text[50];
        IsApproved: Boolean;

    trigger OnAfterGetRecord()
    var
        PRLine: Record "Purchase Request Line";
    begin
        PRLine.SetRange("Request No.", Rec."No.");
        LineCount := PRLine.Count();

        IsApproved := Rec.Status in ["PR Status"::Approved, "PR Status"::Rejected];

        case Rec.Status of
            "PR Status"::Draft:      StatusStyle := 'Standard';
            "PR Status"::Submitted:  StatusStyle := 'Ambiguous';
            "PR Status"::Approved:   StatusStyle := 'Favorable';
            "PR Status"::Rejected:   StatusStyle := 'Unfavorable';
        end;
    end;
}
