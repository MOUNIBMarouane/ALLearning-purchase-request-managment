table 50102 "PR Setup"
{
    Caption = 'Purchase Request Setup';
    DataClassification = CustomerContent;
    // Singleton table — only one record ever exists (Primary Key = '')

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
            DataClassification = CustomerContent;
        }
        // ── APPROVAL SETTINGS ──────────────────────────────────────
        field(2; "Allow Self Approval"; Boolean)
        {
            Caption = 'Allow Self Approval';
            DataClassification = CustomerContent;
            InitValue = true;
            // Set to TRUE for single-user environments so the same
            // user can both create AND approve requests.
            // Set to FALSE in multi-user environments to enforce separation.
        }
        field(3; "Auto Approval Threshold"; Decimal)
        {
            Caption = 'Auto-Approval Threshold';
            DataClassification = CustomerContent;
            MinValue = 0;
            BlankZero = true;
            AutoFormatType = 1;
            // Requests below this amount are automatically approved on submit.
            // Set to 0 to disable auto-approval.
        }
        // ── DEFAULT VALUES ─────────────────────────────────────────
        field(4; "Default Department"; Text[50])
        {
            Caption = 'Default Department';
            DataClassification = CustomerContent;
        }
        field(5; "Require Justification"; Boolean)
        {
            Caption = 'Require Justification on Lines';
            DataClassification = CustomerContent;
        }
        field(6; "Require Vendor on Lines"; Boolean)
        {
            Caption = 'Require Vendor on Lines before Submit';
            DataClassification = CustomerContent;
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }

    /// <summary>
    /// Get the setup record. Creates it with defaults if it does not exist.
    /// </summary>
    procedure GetSetup(): Record "PR Setup"
    var
        PRSetup: Record "PR Setup";
    begin
        if not PRSetup.Get() then begin
            PRSetup.Init();
            PRSetup."Allow Self Approval" := true;  // safe default for single user
            PRSetup.Insert();
        end;
        exit(PRSetup);
    end;
}
