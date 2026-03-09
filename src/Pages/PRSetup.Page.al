page 50103 "PR Setup Card"
{
    PageType = Card;
    SourceTable = "PR Setup";
    Caption = 'Purchase Request Setup';
    ApplicationArea = All;
    UsageCategory = Administration;
    // This page is accessible from Tell Me ("Purchase Request Setup")
    // and from the PR List page via the Setup action.

    layout
    {
        area(Content)
        {
            group(Approval)
            {
                Caption = 'Approval Settings';

                field("Allow Self Approval"; Rec."Allow Self Approval")
                {
                    ApplicationArea = All;
                    ToolTip = 'Enable this for single-user environments where the same person creates and approves requests. Disable in multi-user environments to enforce approval separation.';
                }
                field("Auto Approval Threshold"; Rec."Auto Approval Threshold")
                {
                    ApplicationArea = All;
                    ToolTip = 'Requests with a Total Amount below this value are automatically approved when submitted. Set to 0 to require manual approval for all requests.';
                }
            }
            group(Defaults)
            {
                Caption = 'Defaults & Validation';

                field("Default Department"; Rec."Default Department")
                {
                    ApplicationArea = All;
                    ToolTip = 'Default department automatically filled on new purchase requests.';
                }
                field("Require Justification"; Rec."Require Justification")
                {
                    ApplicationArea = All;
                    ToolTip = 'When enabled, each request line must have a Justification text before the request can be submitted.';
                }
                field("Require Vendor on Lines"; Rec."Require Vendor on Lines")
                {
                    ApplicationArea = All;
                    ToolTip = 'When enabled, each request line must have a Vendor No. before the request can be submitted.';
                }
            }
        }
    }

    trigger OnOpenPage()
    var
        PRSetup: Record "PR Setup";
    begin
        // Ensure the setup record exists when the page opens
        if not Rec.Get() then begin
            PRSetup := PRSetup.GetSetup();
            Rec := PRSetup;
        end;
    end;
}
