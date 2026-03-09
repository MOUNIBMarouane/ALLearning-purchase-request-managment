// A proper StandardDialog page for capturing the rejection reason.
// Replaces the broken Confirm()-based InputDialog in the original PRCard.
// Usage:
//   RejectDialog.LookupMode(true);
//   if RejectDialog.RunModal() = Action::LookupOK then
//       Reason := RejectDialog.GetReason();

page 50104 "PR Reject Reason Dialog"
{
    PageType = StandardDialog;
    Caption = 'Reject Purchase Request';
    ApplicationArea = All;
    // StandardDialog shows OK + Cancel buttons automatically.
    // OK maps to Action::LookupOK, Cancel to Action::LookupCancel.

    layout
    {
        area(Content)
        {
            group(ReasonGroup)
            {
                Caption = 'Please enter the reason for rejection';
                ShowCaption = true;

                field(ReasonField; RejectReason)
                {
                    ApplicationArea = All;
                    Caption = 'Rejection Reason';
                    MultiLine = true;
                    ShowCaption = false;
                    ToolTip = 'Describe why this purchase request is being rejected. This will be visible to the requester.';

                    trigger OnValidate()
                    begin
                        if StrLen(RejectReason) < 5 then
                            Error('Please provide a meaningful rejection reason (at least 5 characters).');
                    end;
                }
            }
        }
    }

    trigger OnQueryClosePage(CloseAction: Action): Boolean
    begin
        // Prevent closing with OK if reason is empty
        if CloseAction = Action::LookupOK then
            if RejectReason = '' then begin
                Message('A rejection reason is required.');
                exit(false);
            end;
        exit(true);
    end;

    var
        RejectReason: Text[250];

    /// <summary>
    /// Called after RunModal() = LookupOK to retrieve the entered reason.
    /// </summary>
    procedure GetReason(): Text[250]
    begin
        exit(RejectReason);
    end;
}
