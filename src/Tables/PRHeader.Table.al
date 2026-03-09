table 50100 "Purchase Request Header"
{
    Caption = 'Purchase Request Header';
    DataClassification = CustomerContent;
    DrillDownPageId = "Purchase Request List";
    LookupPageId = "Purchase Request List";

    fields
    {
        field(1; "No."; Code[20])
        {
            Caption = 'No.';
            DataClassification = CustomerContent;
            Editable = false;
        }
        field(2; Description; Text[100])
        {
            Caption = 'Description';
            DataClassification = CustomerContent;

            trigger OnValidate()
            begin
                if Description = '' then
                    Error('Description cannot be empty.');
            end;
        }
        field(3; "Requester ID"; Code[50])
        {
            Caption = 'Requester';
            DataClassification = EndUserIdentifiableInformation;
            TableRelation = User."User Name";
            ValidateTableRelation = false; // Some BC setups don't expose all users
        }
        field(4; "Request Date"; Date)
        {
            Caption = 'Request Date';
            DataClassification = CustomerContent;
        }
        field(5; Status; Enum "PR Status")
        {
            Caption = 'Status';
            DataClassification = CustomerContent;
            Editable = false;
        }
        field(6; "Total Amount"; Decimal)
        {
            Caption = 'Total Amount';
            DataClassification = CustomerContent;
            Editable = false;
            BlankZero = true;
            AutoFormatType = 1; // Amount format
        }
        field(7; "Approved By"; Code[50])
        {
            Caption = 'Approved By';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
            TableRelation = User."User Name";
            ValidateTableRelation = false;
        }
        field(8; "Approval Date"; Date)
        {
            Caption = 'Approval Date';
            DataClassification = CustomerContent;
            Editable = false;
        }
        field(9; "Rejection Reason"; Text[250])
        {
            Caption = 'Rejection Reason';
            DataClassification = CustomerContent;
            Editable = false;
        }
        // ── NEW FIELDS ────────────────────────────────────────────
        field(10; "Need by Date"; Date)
        {
            Caption = 'Need by Date';
            DataClassification = CustomerContent;

            trigger OnValidate()
            begin
                if ("Need by Date" <> 0D) and ("Need by Date" < Today()) then
                    Error('Need by Date cannot be in the past.');
            end;
        }
        field(11; Department; Text[50])
        {
            Caption = 'Department';
            DataClassification = CustomerContent;
        }
        field(12; "Converted to PO"; Boolean)
        {
            Caption = 'Converted to PO';
            DataClassification = CustomerContent;
            Editable = false;
        }
        field(13; "Purchase Order No."; Code[20])
        {
            Caption = 'Purchase Order No.';
            DataClassification = CustomerContent;
            Editable = false;
            TableRelation = "Purchase Header"."No." where("Document Type" = const(Order));
        }
        field(14; "Priority"; Enum "PR Priority")
        {
            Caption = 'Priority';
            DataClassification = CustomerContent;
        }
    }

    keys
    {
        key(PK; "No.")
        {
            Clustered = true;
        }
        key(StatusKey; Status, "Request Date")
        {
            // Used by the list page filters
        }
        key(RequesterKey; "Requester ID", Status)
        {
            // Used by "My Requests" filter
        }
    }

    trigger OnInsert()
    begin
        if "No." = '' then
            "No." := GetNextNo();

        if "Request Date" = 0D then
            "Request Date" := Today();

        if "Requester ID" = '' then
            "Requester ID" := CopyStr(UserId(), 1, MaxStrLen("Requester ID"));

        Status := Status::Draft;
    end;

    trigger OnDelete()
    var
        PRLine: Record "Purchase Request Line";
    begin
        if Status = Status::Approved then
            Error('Cannot delete an approved Purchase Request.');

        PRLine.SetRange("Request No.", "No.");
        PRLine.DeleteAll(true);
    end;

    // ── PROCEDURES ───────────────────────────────────────────────────

    /// <summary>
    /// Recalculate Total Amount from all lines and save.
    /// Called by PRLine triggers after any change.
    /// </summary>
    procedure CalcTotalAmount()
    var
        PRLine: Record "Purchase Request Line";
    begin
        PRLine.SetRange("Request No.", "No.");
        PRLine.CalcSums("Line Amount");
        "Total Amount" := PRLine."Line Amount";
        Modify(false); // false = do NOT run OnModify trigger (avoids recursion)
    end;

    /// <summary>
    /// Returns true if the header has at least one line with a valid item.
    /// </summary>
    procedure HasValidLines(): Boolean
    var
        PRLine: Record "Purchase Request Line";
    begin
        PRLine.SetRange("Request No.", "No.");
        PRLine.SetFilter("Item No.", '<>%1', '');
        exit(not PRLine.IsEmpty());
    end;

    // ── PRIVATE ──────────────────────────────────────────────────────

    local procedure GetNextNo(): Code[20]
    var
        PRHeader: Record "Purchase Request Header";
        LastNo: Integer;
        NewNo: Code[20];
    begin
        // LockTable prevents two simultaneous inserts from getting the same number
        PRHeader.LockTable();
        PRHeader.SetCurrentKey("No.");
        if PRHeader.FindLast() then begin
            if StrLen(PRHeader."No.") > 3 then begin
                // Extract numeric suffix from "PR-0001" → parse from position 4
                if not Evaluate(LastNo, CopyStr(PRHeader."No.", 4)) then
                    LastNo := 0;
                LastNo += 1;
            end else
                LastNo := 1;
        end else
            LastNo := 1;

        // Format: PR-0001 … PR-9999
        NewNo := 'PR-' + Format(LastNo, 4, '<Integer,4><Filler Character,0>');
        exit(NewNo);
    end;
}
