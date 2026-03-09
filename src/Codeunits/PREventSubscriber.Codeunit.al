// File: PREventSubscriber.Codeunit.al

codeunit 50101 "PR Event Subscriber"
{
    // ─────────────────────────────────────
    // Subscribe to our own PR events
    // ─────────────────────────────────────

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"PR Management", 'OnAfterSubmitRequest', '', false, false)]
    local procedure OnAfterSubmit(var PRHeader: Record "Purchase Request Header")
    var
        PRLine: Record "Purchase Request Line";
        Item: Record Item;
        HasRestrictedItems: Boolean;
        RestrictedList: Text[500];
    begin
        // Check if any line contains a restricted item
        PRLine.SetRange("Request No.", PRHeader."No.");
        if PRLine.FindSet() then
            repeat
                if Item.Get(PRLine."Item No.") then
                    if Item."Requires Extra Approval" then begin
                        HasRestrictedItems := true;
                        RestrictedList += PRLine."Item No." + ', ';
                    end;
            until PRLine.Next() = 0;

        // Warn if restricted items found
        if HasRestrictedItems then begin
            RestrictedList := CopyStr(RestrictedList, 1, StrLen(RestrictedList) - 2);  // Remove trailing comma
            Message('Warning: Request %1 contains restricted items (%2) and will require additional approval.',
                PRHeader."No.", RestrictedList);
        end;
    end;

    // ─────────────────────────────────────
    // Subscribe to STANDARD BC events
    // ─────────────────────────────────────

    // React when an Item is deleted — check if it's on any open requests
    [EventSubscriber(ObjectType::Table, Database::Item, 'OnBeforeDeleteEvent', '', false, false)]
    local procedure OnBeforeItemDelete(var Rec: Record Item; RunTrigger: Boolean)
    var
        PRLine: Record "Purchase Request Line";
    begin
        // Block deletion if item is on an open purchase request
        PRLine.SetRange("Item No.", Rec."No.");
        PRLine.SetFilter("Request No.", '<>%1', '');
        if not PRLine.IsEmpty() then
            Error('Cannot delete item %1 because it is referenced in open Purchase Requests.', Rec."No.");
    end;
}
