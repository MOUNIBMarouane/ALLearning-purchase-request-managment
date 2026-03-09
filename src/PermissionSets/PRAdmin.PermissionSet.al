permissionset 50101 "PR ADMIN"
{
    // Administrators: full access including Setup, approve/reject, convert to PO.
    // Includes all PR USER rights plus Setup management.
    Caption = 'Purchase Request Administrator';
    Assignable = true;
    IncludedPermissionSets = "PR USER";   // Inherits all user permissions

    Permissions =
        // Setup — full access for admins
        tabledata "PR Setup" = RIMD,
        page "PR Setup Card" = X,

        // Install codeunit (upgrade scenarios)
        codeunit "PR Install" = X;
}
