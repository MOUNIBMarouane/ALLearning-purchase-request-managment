// File: ItemExt.TableExt.al

tableextension 50100 "Item PR Extension" extends Item
{
    fields
    {
        field(50100; "Requires Extra Approval"; Boolean)
        {
            Caption = 'Requires Extra Approval';
            DataClassification = CustomerContent;

            trigger OnValidate()
            begin
                // If marked as restricted, show a warning
                if "Requires Extra Approval" then
                    Message('This item is now marked as restricted. Purchase requests for this item will require manager approval.');
            end;
        }

        field(50101; "Max Request Qty"; Decimal)
        {
            Caption = 'Max Requestable Quantity';
            DataClassification = CustomerContent;
            MinValue = 0;
            BlankZero = true;
            DecimalPlaces = 0 : 2;
        }
    }
}
