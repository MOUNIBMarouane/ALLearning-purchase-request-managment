report 50100 "Purchase Request"
{
    Caption = 'Purchase Request';
    UsageCategory = Documents;
    ApplicationArea = All;
    DefaultRenderingLayout = RDLCLayout;
    WordMergeDataItem = PRHeader;

    dataset
    {
        dataitem(PRHeader; "Purchase Request Header")
        {
            RequestFilterFields = "No.", Status, "Requester ID", "Request Date";

            // ── Header columns ────────────────────────────────────────────────
            column(requestNo; "No.") { }
            column(description; Description) { }
            column(status; Format(Status)) { }
            column(priority; Format(Priority)) { }
            column(requesterId; "Requester ID") { }
            column(requestDate; Format("Request Date", 0, '<Day,2>/<Month,2>/<Year4>')) { }
            column(needByDate; Format("Need by Date", 0, '<Day,2>/<Month,2>/<Year4>')) { }
            column(department; Department) { }
            column(totalAmount; "Total Amount") { }
            column(approvedBy; "Approved By") { }
            column(approvalDate; Format("Approval Date", 0, '<Day,2>/<Month,2>/<Year4>')) { }
            column(rejectionReason; "Rejection Reason") { }
            column(convertedToPO; "Converted to PO") { }
            column(purchaseOrderNo; "Purchase Order No.") { }

            // ── Company info columns ──────────────────────────────────────────
            column(companyName; CompanyNameText) { }
            column(companyAddress; CompanyAddressText) { }
            column(companyCity; CompanyCityText) { }
            column(companyPhone; CompanyPhoneText) { }

            // ── Labels ───────────────────────────────────────────────────────
            column(lblPurchaseRequest; PurchaseRequestLbl) { }
            column(lblRequestNo; RequestNoLbl) { }
            column(lblDescription; DescriptionLbl) { }
            column(lblStatus; StatusLbl) { }
            column(lblPriority; PriorityLbl) { }
            column(lblRequestedBy; RequestedByLbl) { }
            column(lblRequestDate; RequestDateLbl) { }
            column(lblNeedByDate; NeedByDateLbl) { }
            column(lblDepartment; DepartmentLbl) { }
            column(lblTotalAmount; TotalAmountLbl) { }
            column(lblApprovedBy; ApprovedByLbl) { }
            column(lblApprovalDate; ApprovalDateLbl) { }
            column(lblItem; ItemLbl) { }
            column(lblQty; QtyLbl) { }
            column(lblUoM; UoMLbl) { }
            column(lblUnitCost; UnitCostLbl) { }
            column(lblLineAmount; LineAmountLbl) { }
            column(lblVendor; VendorLbl) { }
            column(lblJustification; JustificationLbl) { }

            trigger OnPreDataItem()
            var
                CompanyInfo: Record "Company Information";
            begin
                CompanyInfo.Get();
                CompanyNameText := CompanyInfo.Name;
                CompanyAddressText := CompanyInfo.Address;
                CompanyCityText := CompanyInfo.City;
                CompanyPhoneText := CompanyInfo."Phone No.";
            end;

            dataitem(PRLine; "Purchase Request Line")
            {
                DataItemLink = "Request No." = field("No.");
                DataItemTableView = sorting("Request No.", "Line No.");

                column(lineNo; "Line No.") { }
                column(itemNo; "Item No.") { }
                column(lineDescription; Description) { }
                column(quantity; Quantity) { }
                column(unitOfMeasureCode; "Unit of Measure Code") { }
                column(unitCost; "Unit Cost") { }
                column(lineAmount; "Line Amount") { }
                column(vendorNo; "Vendor No.") { }
                column(vendorName; "Vendor Name") { }
                column(requestedDeliveryDate; Format("Requested Delivery Date", 0, '<Day,2>/<Month,2>/<Year4>')) { }
                column(justification; Justification) { }
            }
        }
    }

    requestpage
    {
        SaveValues = true;

        layout
        {
            area(Content)
            {
                group(Options)
                {
                    Caption = 'Options';

                    field(ShowRejectionReasonOpt; ShowRejectionReason)
                    {
                        ApplicationArea = All;
                        Caption = 'Show Rejection Reason';
                        ToolTip = 'Include the rejection reason on the printout for rejected requests.';
                    }
                }
            }
        }
    }

    rendering
    {
        layout(RDLCLayout)
        {
            Type = RDLC;
            LayoutFile = 'src/Reports/PurchaseRequest.rdlc';
            Caption = 'Purchase Request (RDLC)';
        }
        layout(WordLayout)
        {
            Type = Word;
            LayoutFile = 'src/Reports/PurchaseRequest.docx';
            Caption = 'Purchase Request (Word)';
        }
    }

    labels
    {
        PurchaseRequestLbl = 'PURCHASE REQUEST';
        RequestNoLbl = 'Request No.';
        DescriptionLbl = 'Description';
        StatusLbl = 'Status';
        PriorityLbl = 'Priority';
        RequestedByLbl = 'Requested By';
        RequestDateLbl = 'Request Date';
        NeedByDateLbl = 'Need by Date';
        DepartmentLbl = 'Department';
        TotalAmountLbl = 'Total Amount';
        ApprovedByLbl = 'Approved By';
        ApprovalDateLbl = 'Approval Date';
        ItemLbl = 'Item No.';
        QtyLbl = 'Qty';
        UoMLbl = 'UoM';
        UnitCostLbl = 'Unit Cost';
        LineAmountLbl = 'Amount';
        VendorLbl = 'Vendor';
        JustificationLbl = 'Justification';
    }

    var
        CompanyNameText: Text[100];
        CompanyAddressText: Text[100];
        CompanyCityText: Text[30];
        CompanyPhoneText: Text[30];
        ShowRejectionReason: Boolean;
}
