permissionset 50100 "PR USER"
{
    // Standard users: create, edit Draft requests, view all, submit for approval.
    // Cannot approve/reject (no Modify on PR Header once Submitted).
    // Cannot access Setup.
    Caption = 'Purchase Request User';
    Assignable = true;

    Permissions =
        // Tables
        tabledata "Purchase Request Header" = RIMD,
        tabledata "Purchase Request Line" = RIMD,
        tabledata "PR Setup" = R,           // Read-only — users can view but not change setup

        // Pages
        page "Purchase Request Card" = X,
        page "Purchase Request List" = X,
        page "PR Lines Subpage" = X,
        page "PR Stats FactBox" = X,
        page "PR Reject Reason Dialog" = X,

        // Reports
        report "Purchase Request" = X,

        // Codeunits
        codeunit "PR Management" = X;
}
