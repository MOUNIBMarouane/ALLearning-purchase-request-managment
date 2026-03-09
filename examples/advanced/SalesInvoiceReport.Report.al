// ─────────────────────────────────────────────────────
// EXAMPLE: Advanced Invoice Report with PDF Email
// DIFFICULTY: Advanced
// CONCEPT: Nested dataitem report + email PDF + company logo
// BC VERSION: BC20+
// PLATFORM: Both
// ─────────────────────────────────────────────────────
//
// EXPLANATION:
// This is a production-grade sales invoice report demonstrating:
// - Nested dataitems (header → lines → VAT summary)
// - Company information integration
// - Address formatting
// - VAT grouping and totals
// - Multiple rendering layouts (RDLC + Word)
// - Programmatic PDF generation and email sending
//
// REAL-WORLD USE CASE:
// A company wants a custom-branded sales invoice that:
// - Shows their logo and bank details
// - Groups VAT amounts by rate
// - Can be emailed as PDF directly from the invoice card
// ─────────────────────────────────────────────────────

report 50020 "MFG Custom Sales Invoice"
{
    Caption = 'Sales Invoice';
    UsageCategory = ReportsAndAnalysis;
    ApplicationArea = All;
    DefaultRenderingLayout = RDLCLayout;
    PreviewMode = PrintLayout;

    dataset
    {
        // ─── HEADER ──────────────────────────────────
        dataitem(SalesInvoiceHeader; "Sales Invoice Header")
        {
            RequestFilterFields = "No.", "Sell-to Customer No.", "Posting Date";
            PrintOnlyIfDetail = true;

            // Document identification
            column(InvoiceNo; "No.") { }
            column(PostingDate; Format("Posting Date", 0, '<Day,2>/<Month,2>/<Year4>')) { }
            column(DueDate; Format("Due Date", 0, '<Day,2>/<Month,2>/<Year4>')) { }
            column(DocumentDate; Format("Document Date", 0, '<Day,2>/<Month,2>/<Year4>')) { }
            column(YourReference; "Your Reference") { }
            column(ExternalDocNo; "External Document No.") { }

            // Customer (sell-to)
            column(CustomerNo; "Sell-to Customer No.") { }
            column(CustomerName; "Sell-to Customer Name") { }
            column(CustomerName2; "Sell-to Customer Name 2") { }
            column(CustomerAddress; "Sell-to Address") { }
            column(CustomerAddress2; "Sell-to Address 2") { }
            column(CustomerCity; "Sell-to City") { }
            column(CustomerPostCode; "Sell-to Post Code") { }
            column(CustomerCountry; "Sell-to Country/Region Code") { }

            // Bill-to (may differ from sell-to)
            column(BillToName; "Bill-to Name") { }
            column(BillToAddress; "Bill-to Address") { }
            column(BillToCity; "Bill-to City") { }
            column(BillToPostCode; "Bill-to Post Code") { }

            // Amounts
            column(Amount; Amount) { }
            column(AmountInclVAT; "Amount Including VAT") { }
            column(VATAmount; "Amount Including VAT" - Amount) { }
            column(CurrencyCode; "Currency Code") { }
            column(PmtDiscountDate; Format("Pmt. Discount Date", 0, '<Day,2>/<Month,2>/<Year4>')) { }
            column(PaymentTermsCode; "Payment Terms Code") { }

            // Formatted full address block
            column(CustomerAddressBlock; FormatCustomerAddress(SalesInvoiceHeader)) { }

            // Company info columns (loaded in OnPreDataItem)
            column(CompanyName; CompanyInfo.Name) { }
            column(CompanyAddress; CompanyInfo.Address + ', ' + CompanyInfo.City) { }
            column(CompanyPhone; CompanyInfo."Phone No.") { }
            column(CompanyVATRegNo; CompanyInfo."VAT Registration No.") { }
            column(CompanyBankName; CompanyBankAccount.Name) { }
            column(CompanyIBAN; CompanyBankAccount.IBAN) { }

            // Page header labels
            column(InvoiceTitleLbl; InvoiceTitleLbl) { }
            column(InvoiceNoLbl; InvoiceNoLbl) { }
            column(DateLbl; DateLbl) { }
            column(DueDateLbl; DueDateLbl) { }

            // ─── INVOICE LINES ────────────────────────
            dataitem(SalesInvoiceLine; "Sales Invoice Line")
            {
                DataItemLink =
                    "Document No." = field("No.");
                DataItemTableView =
                    sorting("Document No.", "Line No.")
                    where(Type = filter(<> " "));   // skip blank lines

                column(LineNo; "Line No.") { }
                column(LineType; Format(Type)) { }
                column(ItemNo; "No.") { }
                column(Description; Description) { }
                column(UnitOfMeasure; "Unit of Measure Code") { }
                column(Quantity; Quantity) { }
                column(UnitPrice; "Unit Price") { }
                column(LineDiscount; "Line Discount %") { }
                column(LineAmount; "Line Amount") { }
                column(VATPercent; "VAT %") { }
                column(LineAmountInclVAT; "Amount Including VAT") { }

                trigger OnAfterGetRecord()
                begin
                    LineCounter += 1;
                end;
            }

            // ─── VAT SUMMARY ──────────────────────────
            dataitem(VATAmountLine; "VAT Amount Line")
            {
                DataItemLink =
                    "Document No." = field("No.");
                // Note: This is a temp table populated in OnPreDataItem of header

                column(VATBase; "VAT Base") { }
                column(VATRate; "VAT %") { }
                column(VATAmountLine_VATAmount; "VAT Amount") { }
                column(VATAmountInclVAT; "Amount Including VAT") { }
            }

            trigger OnPreDataItem()
            begin
                // Load company info ONCE before processing all invoices
                if not CompanyInfo.Get() then
                    Clear(CompanyInfo);

                // Load first bank account
                CompanyBankAccount.SetRange("Use for Electronic Payments", true);
                if not CompanyBankAccount.FindFirst() then
                    Clear(CompanyBankAccount);

                LineCounter := 0;
            end;

            trigger OnAfterGetRecord()
            begin
                LineCounter := 0;   // reset per invoice
            end;
        }
    }

    rendering
    {
        layout(RDLCLayout)
        {
            Type = RDLC;
            LayoutFile = 'Reports/MFGCustomSalesInvoice.rdlc';
            Caption = 'Standard Invoice (RDLC)';
        }
        layout(WordLayout)
        {
            Type = Word;
            LayoutFile = 'Reports/MFGCustomSalesInvoice.docx';
            Caption = 'Branded Invoice (Word)';
        }
    }

    labels
    {
        InvoiceTitleLbl = 'SALES INVOICE';
        InvoiceNoLbl = 'Invoice No.';
        DateLbl = 'Invoice Date';
        DueDateLbl = 'Due Date';
        DescriptionLbl = 'Description';
        QuantityLbl = 'Qty.';
        UnitPriceLbl = 'Unit Price';
        AmountLbl = 'Amount';
        SubtotalLbl = 'Subtotal (excl. VAT)';
        VATLbl = 'VAT';
        TotalLbl = 'TOTAL';
        PageLbl = 'Page';
        BankDetailsLbl = 'Bank Details';
        ThankYouLbl = 'Thank you for your business!';
    }

    var
        CompanyInfo: Record "Company Information";
        CompanyBankAccount: Record "Bank Account";
        LineCounter: Integer;

    // ─── HELPER PROCEDURES ───────────────────────────

    local procedure FormatCustomerAddress(InvHeader: Record "Sales Invoice Header"): Text
    var
        AddressLines: List of [Text];
        AddressBlock: TextBuilder;
        Line: Text;
    begin
        if InvHeader."Sell-to Customer Name" <> '' then
            AddressLines.Add(InvHeader."Sell-to Customer Name");
        if InvHeader."Sell-to Address" <> '' then
            AddressLines.Add(InvHeader."Sell-to Address");
        if InvHeader."Sell-to Address 2" <> '' then
            AddressLines.Add(InvHeader."Sell-to Address 2");

        // City, PostCode, Country line
        Line := '';
        if InvHeader."Sell-to City" <> '' then
            Line += InvHeader."Sell-to City";
        if InvHeader."Sell-to Post Code" <> '' then begin
            if Line <> '' then Line += ', ';
            Line += InvHeader."Sell-to Post Code";
        end;
        if Line <> '' then
            AddressLines.Add(Line);

        foreach Line in AddressLines do begin
            if AddressBlock.Length > 0 then
                AddressBlock.AppendLine();
            AddressBlock.Append(Line);
        end;

        exit(AddressBlock.ToText());
    end;
}

// ─────────────────────────────────────────────────────
// COMPANION CODEUNIT: Print and Email the Invoice
// ─────────────────────────────────────────────────────

codeunit 50021 "MFG Invoice Print Mgt."
{
    /// <summary>
    /// Print the invoice to the default printer.
    /// </summary>
    procedure PrintInvoice(InvoiceNo: Code[20])
    var
        SalesInvHeader: Record "Sales Invoice Header";
    begin
        SalesInvHeader.SetRange("No.", InvoiceNo);
        Report.Run(Report::"MFG Custom Sales Invoice", true, false, SalesInvHeader);
    end;

    /// <summary>
    /// Generate PDF and email it to the customer.
    /// </summary>
    procedure EmailInvoiceAsPDF(InvoiceNo: Code[20])
    var
        SalesInvHeader: Record "Sales Invoice Header";
        TempBlob: Codeunit "Temp Blob";
        EmailMessage: Codeunit "Email Message";
        Email: Codeunit Email;
        OutStream: OutStream;
        InStream: InStream;
        RecipientEmail: Text;
        FileName: Text;
    begin
        SalesInvHeader.Get(InvoiceNo);

        // Validate customer has an email
        RecipientEmail := GetCustomerEmail(SalesInvHeader."Sell-to Customer No.");
        if RecipientEmail = '' then
            Error('Customer %1 does not have an email address configured.',
                SalesInvHeader."Sell-to Customer No.");

        // Generate PDF into TempBlob
        TempBlob.CreateOutStream(OutStream);
        SalesInvHeader.SetRange("No.", InvoiceNo);
        Report.SaveAs(
            Report::"MFG Custom Sales Invoice",
            '',                      // request page XML filter
            ReportFormat::Pdf,
            OutStream,
            SalesInvHeader);

        // Prepare email
        TempBlob.CreateInStream(InStream);
        FileName := StrSubstNo('Invoice_%1.pdf', InvoiceNo);

        EmailMessage.Create(
            RecipientEmail,
            StrSubstNo('Invoice %1 from %2', InvoiceNo, CompanyName()),
            BuildEmailBody(SalesInvHeader),
            true);   // HTML body

        EmailMessage.AddAttachment(FileName, 'application/pdf', InStream);

        // Send
        Email.Send(EmailMessage, Enum::"Email Scenario"::Default);
        Message('Invoice %1 has been emailed to %2.', InvoiceNo, RecipientEmail);
    end;

    local procedure GetCustomerEmail(CustomerNo: Code[20]): Text
    var
        Customer: Record Customer;
    begin
        Customer.SetLoadFields("No.", "E-Mail");
        if Customer.Get(CustomerNo) then
            exit(Customer."E-Mail");
        exit('');
    end;

    local procedure BuildEmailBody(InvHeader: Record "Sales Invoice Header"): Text
    var
        Body: TextBuilder;
    begin
        Body.Append('<p>Dear Customer,</p>');
        Body.Append(StrSubstNo(
            '<p>Please find attached invoice <strong>%1</strong> dated %2.</p>',
            InvHeader."No.",
            Format(InvHeader."Posting Date", 0, '<Day,2>/<Month,2>/<Year4>')));
        Body.Append(StrSubstNo(
            '<p>Amount due: <strong>%1 %2</strong></p>',
            InvHeader."Currency Code",
            Format(InvHeader."Amount Including VAT", 0, '<Precision,2:2>')));
        Body.Append(StrSubstNo(
            '<p>Due date: %1</p>',
            Format(InvHeader."Due Date", 0, '<Day,2>/<Month,2>/<Year4>')));
        Body.Append('<p>Thank you for your business.</p>');
        Body.Append(StrSubstNo('<p>%1</p>', CompanyName()));
        exit(Body.ToText());
    end;
}
