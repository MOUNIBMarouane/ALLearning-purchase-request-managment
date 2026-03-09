codeunit 50101 "PR Install"
{
    // Runs automatically when the extension is installed or upgraded.
    // Ensures a default PR Setup record exists so the module works out of the box.
    Subtype = Install;

    trigger OnInstallAppPerCompany()
    begin
        EnsureSetupExists();
    end;

    trigger OnUpgradePerCompany()
    begin
        EnsureSetupExists();
    end;

    local procedure EnsureSetupExists()
    var
        PRSetup: Record "PR Setup";
    begin
        // GetSetup() already handles creation with safe defaults,
        // including Allow Self Approval = true for single-user environments.
        PRSetup.GetSetup();
    end;
}
