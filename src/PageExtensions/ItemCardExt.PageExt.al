// File: ItemCardExt.PageExt.al

pageextension 50103 "Item Card PR Ext" extends "Item Card"
{
    layout
    {
        // Add our new fields after the Blocked field
        addafter(Blocked)
        {
            group("Purchase Requests")
            {
                Caption = 'Purchase Request Settings';

                field("Requires Extra Approval"; Rec."Requires Extra Approval")
                {
                    ApplicationArea = All;
                    ToolTip = 'Enable to require extra manager approval for purchase requests of this item.';
                }
                field("Max Request Qty"; Rec."Max Request Qty")
                {
                    ApplicationArea = All;
                    ToolTip = 'Maximum quantity that can be requested in a single request. 0 = no limit.';
                }
            }
        }
    }
}
