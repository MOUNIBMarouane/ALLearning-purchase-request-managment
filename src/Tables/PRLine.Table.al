table 50101 "Purchase Request Line"
{
    Caption = 'Purchase Request Line';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Request No."; Code[20])
        {
            Caption = 'Request No.';
            DataClassification = CustomerContent;
            TableRelation = "Purchase Request Header"."No.";
            Editable = false;
        }
        field(2; "Line No."; Integer)
        {
            Caption = 'Line No.';
            DataClassification = CustomerContent;
            Editable = false;
        }
        field(3; "Item No."; Code[20])
        {
            Caption = 'Item No.';
            DataClassification = CustomerContent;
            TableRelation = Item."No." where(Blocked = const(false));

            trigger OnValidate()
            var
                Item: Record Item;
            begin
                if "Item No." = '' then begin
                    Clear(Description);
                    Clear("Unit Cost");
                    Clear("Unit of Measure Code");
                    exit;
                end;

                Item.Get("Item No.");
                Description := Item.Description;
                "Unit Cost" := Item."Unit Cost";
                "Unit of Measure Code" := Item."Base Unit of Measure";

                if (Item."Max Request Qty" > 0) and (Quantity > Item."Max Request Qty") then
                    Error('Item %1 has a maximum requestable quantity of %2.',
                        "Item No.", Item."Max Request Qty");

                CalcLineAmount();
            end;
        }
        field(4; Description; Text[100])
        {
            Caption = 'Description';
            DataClassification = CustomerContent;
        }
        field(5; Quantity; Decimal)
        {
            Caption = 'Quantity';
            DataClassification = CustomerContent;
            MinValue = 0;
            DecimalPlaces = 0 : 5;

            trigger OnValidate()
            var
                Item: Record Item;
            begin
                if "Item No." <> '' then begin
                    Item.SetLoadFields("No.", "Max Request Qty");
                    if Item.Get("Item No.") then
                        if (Item."Max Request Qty" > 0) and (Quantity > Item."Max Request Qty") then
                            Error('Item %1 has a maximum requestable quantity of %2.',
                                "Item No.", Item."Max Request Qty");
                end;
                CalcLineAmount();
            end;
        }
        field(6; "Unit Cost"; Decimal)
        {
            Caption = 'Unit Cost';
            DataClassification = CustomerContent;
            MinValue = 0;
            AutoFormatType = 2;
            BlankZero = true;

            trigger OnValidate()
            begin
                CalcLineAmount();
            end;
        }
        field(7; "Line Amount"; Decimal)
        {
            Caption = 'Line Amount';
            DataClassification = CustomerContent;
            Editable = false;
            BlankZero = true;
            AutoFormatType = 1;
        }
        field(8; "Vendor No."; Code[20])
        {
            Caption = 'Vendor No.';
            DataClassification = CustomerContent;
            TableRelation = Vendor."No." where(Blocked = const(" "));

            trigger OnValidate()
            var
                Vendor: Record Vendor;
            begin
                if "Vendor No." = '' then begin
                    Clear("Vendor Name");
                    exit;
                end;
                Vendor.Get("Vendor No.");
                "Vendor Name" := Vendor.Name;
            end;
        }
        field(9; "Vendor Name"; Text[100])
        {
            Caption = 'Vendor Name';
            DataClassification = CustomerContent;
            Editable = false;
        }
        field(10; "Unit of Measure Code"; Code[10])
        {
            Caption = 'Unit of Measure';
            DataClassification = CustomerContent;
            TableRelation = "Item Unit of Measure".Code where("Item No." = field("Item No."));
        }
        field(11; "Requested Delivery Date"; Date)
        {
            Caption = 'Requested Delivery Date';
            DataClassification = CustomerContent;
        }
        field(12; Justification; Text[250])
        {
            Caption = 'Justification';
            DataClassification = CustomerContent;
        }
    }

    keys
    {
        key(PK; "Request No.", "Line No.")
        {
            Clustered = true;
        }
        key(AmountKey; "Request No.", "Line Amount")
        {
            SumIndexFields = "Line Amount";
        }
        key(VendorKey; "Vendor No.", "Request No.")
        {
            // Used when grouping lines by vendor during PO creation
        }
    }

    trigger OnInsert()
    begin
        if "Line No." = 0 then
            "Line No." := GetNextLineNo();
    end;

    trigger OnModify()
    begin
        UpdateHeaderTotal();
    end;

    trigger OnDelete()
    begin
        UpdateHeaderTotal();
    end;

    local procedure CalcLineAmount()
    begin
        "Line Amount" := Quantity * "Unit Cost";
    end;

    local procedure GetNextLineNo(): Integer
    var
        PRLine: Record "Purchase Request Line";
    begin
        PRLine.SetRange("Request No.", "Request No.");
        if PRLine.FindLast() then
            exit(PRLine."Line No." + 10000)
        else
            exit(10000);
    end;

    local procedure UpdateHeaderTotal()
    var
        PRHeader: Record "Purchase Request Header";
    begin
        if "Request No." = '' then exit;
        if PRHeader.Get("Request No.") then
            PRHeader.CalcTotalAmount();
    end;
}
