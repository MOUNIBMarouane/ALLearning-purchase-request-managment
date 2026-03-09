# Printing From Code — All Methods Deep Dive
> **Difficulty:** Intermediate → Advanced | **Version:** BC20+ | **Platform:** Both

---

## Overview

This document covers every way you can trigger, generate, and deliver a report programmatically in AL. Understanding all methods lets you build sophisticated printing workflows — from simple `Report.Run` calls to background PDF generation and email automation.

---

## The Report Output Pipeline

```
Trigger Source                  AL Code                        Output
──────────────                  ───────                        ──────
User clicks Print   ──►  Report.Run() / Report.RunModal()  ──► Printer / Preview / PDF
Page action button  ──►  Report.SaveAs() / SaveAsPdf()     ──► InStream / File / Blob
Job Queue           ──►  Report.Print()                    ──► Printer directly
Background session  ──►  Report.SaveAs(Format::Pdf)        ──► TempBlob → Email
```

---

## Method 1 — Report.Run() (Interactive, With Request Page)

The most common method. Shows the request page, then prints/previews.

```al
procedure PrintCustomerList()
var
    Customer: Record Customer;
begin
    // Show request page, then print
    // Parameter order: ReportId, RequestPage, SystemPrinter, [TableView]
    Report.Run(Report::"Customer - List");
end;

procedure PrintFilteredCustomerList(CountryFilter: Code[10])
var
    Customer: Record Customer;
begin
    // Pre-apply a filter, still show request page
    Customer.SetRange("Country/Region Code", CountryFilter);
    Report.Run(Report::"Customer - List", true, false, Customer);
    //                                    ^         ^
    //                                    RequestPage=true
    //                                              SystemPrinter=false (use default)
end;
```

### Parameter Breakdown — Report.Run

```al
Report.Run(
    ReportId,          // Integer or Report::"Report Name"
    RequestPage,       // Boolean: true=show request page, false=skip it
    SystemPrinter,     // Boolean: true=use system printer without dialog
    [var Record]       // Optional: pre-set the dataitem filter
);
```

---

## Method 2 — Report.RunModal() (Blocks Until Closed)

Like `Report.Run()` but waits for the report to fully close before continuing.

```al
procedure PrintAndThenDoSomething()
var
    SalesInvHeader: Record "Sales Invoice Header";
begin
    SalesInvHeader.SetRange("No.", 'INV-001');

    // RunModal blocks execution until the report preview/print dialog closes
    Report.RunModal(Report::"Sales - Invoice", true, false, SalesInvHeader);

    // This line only executes AFTER the report window is closed
    Message('Report has been printed.');
end;
```

---

## Method 3 — Report.Print() (Direct to Printer, No Dialog)

Sends the report directly to a printer without showing any UI.

```al
procedure SilentlyPrintInvoice(InvoiceNo: Code[20])
var
    SalesInvHeader: Record "Sales Invoice Header";
begin
    SalesInvHeader.SetRange("No.", InvoiceNo);

    // Print directly — no dialog shown to user
    Report.Print(
        Report::"Sales - Invoice",
        '',             // PrinterName: '' = use BC default printer
        SalesInvHeader
    );
end;

procedure PrintToSpecificPrinter(InvoiceNo: Code[20]; PrinterName: Text)
var
    SalesInvHeader: Record "Sales Invoice Header";
begin
    SalesInvHeader.SetRange("No.", InvoiceNo);
    Report.Print(Report::"Sales - Invoice", PrinterName, SalesInvHeader);
end;
```

> **Note:** `Report.Print()` is not available in SaaS (Cloud) environments when called from UI code. It works in background sessions (Job Queue) and on-premises.

---

## Method 4 — Report.SaveAs() (Save to Stream, Any Format)

The most flexible method. Saves the report output to an `OutStream`. Supports multiple formats.

```al
procedure GenerateReportAsStream(var OutStream: OutStream; InvoiceNo: Code[20])
var
    SalesInvHeader: Record "Sales Invoice Header";
begin
    SalesInvHeader.SetRange("No.", InvoiceNo);

    Report.SaveAs(
        Report::"Sales - Invoice",
        '',                     // RequestPageXml: '' = no filter, or pass XML for pre-set filters
        ReportFormat::Pdf,      // Format: Pdf, Word, Excel, Html, Xml, Custom
        OutStream,
        SalesInvHeader
    );
end;
```

### ReportFormat Enum Values

| Value | Output |
|---|---|
| `ReportFormat::Pdf` | PDF document |
| `ReportFormat::Word` | Word `.docx` file |
| `ReportFormat::Excel` | Excel `.xlsx` file |
| `ReportFormat::Html` | HTML document |
| `ReportFormat::Xml` | XML data export |
| `ReportFormat::Custom` | For custom rendering extensions |

### Complete Example — Save to TempBlob

```al
procedure GetReportAsPdfBlob(InvoiceNo: Code[20]; var TempBlob: Codeunit "Temp Blob")
var
    SalesInvHeader: Record "Sales Invoice Header";
    OutStream: OutStream;
begin
    SalesInvHeader.SetRange("No.", InvoiceNo);
    TempBlob.CreateOutStream(OutStream);

    Report.SaveAs(
        Report::"Sales - Invoice",
        '',
        ReportFormat::Pdf,
        OutStream,
        SalesInvHeader
    );
end;
```

---

## Method 5 — Report.SaveAsPdf() (Shorthand)

A convenience wrapper around `SaveAs` for PDF specifically.

```al
procedure SaveInvoiceToPdfFile(InvoiceNo: Code[20]; FilePath: Text)
var
    SalesInvHeader: Record "Sales Invoice Header";
begin
    SalesInvHeader.SetRange("No.", InvoiceNo);

    // Saves directly to a server-side file path
    // NOTE: Not available in SaaS — server paths are inaccessible
    Report.SaveAsPdf(Report::"Sales - Invoice", FilePath, SalesInvHeader);
end;

// ──── CLOUD-SAFE VERSION ────
// For SaaS, always use TempBlob + InStream
procedure SaveInvoiceAsPdfToBlob(InvoiceNo: Code[20]; var TempBlob: Codeunit "Temp Blob")
var
    SalesInvHeader: Record "Sales Invoice Header";
    OutStream: OutStream;
begin
    SalesInvHeader.SetRange("No.", InvoiceNo);
    TempBlob.CreateOutStream(OutStream);
    Report.SaveAs(Report::"Sales - Invoice", '', ReportFormat::Pdf, OutStream, SalesInvHeader);
end;
```

---

## Method 6 — Report.SaveAsWord() / SaveAsExcel()

Shorthand wrappers for Word and Excel output.

```al
procedure ExportReportToExcel(var OutStream: OutStream; FilterRecord: Record Customer)
begin
    Report.SaveAs(Report::"Customer - List", '', ReportFormat::Excel, OutStream, FilterRecord);
end;
```

---

## Method 7 — Report.Execute() (Processing-Only Reports)

For reports with `ProcessingOnly = true` — runs the AL code without producing output.

```al
report 50300 "Recalculate Loyalty Points"
{
    ProcessingOnly = true;
    UsageCategory = Tasks;
    ApplicationArea = All;

    dataset
    {
        dataitem(Customer; Customer)
        {
            trigger OnAfterGetRecord()
            var
                LoyaltyMgt: Codeunit "Loyalty Points Mgt.";
            begin
                LoyaltyMgt.UpdateTier(Customer."No.");
            end;
        }
    }
}

// Calling a processing-only report
procedure RunRecalculation()
begin
    Report.Execute(Report::"Recalculate Loyalty Points");
    // No output — just executes the dataset loop
end;
```

---

## Setting Report Filters via XML (RequestPageXml)

You can pre-set the request page filters without showing the UI by providing XML.

```al
procedure GetRequestPageXml(CustomerNo: Code[20]; FromDate: Date; ToDate: Date): Text
var
    XmlText: Text;
begin
    // Build filter XML matching the report's RequestFilterFields
    XmlText := '<?xml version="1.0" standalone="yes"?>';
    XmlText += '<ReportParameters name="Customer Loyalty Summary" id="50010">';
    XmlText += '<DataItems>';
    XmlText += '<DataItem name="Customer">';
    XmlText += StrSubstNo('FILTER(No.=%1,Loyalty_Join_Date=%2..%3)',
        CustomerNo,
        Format(FromDate, 0, 9),   // Format 9 = XML date format
        Format(ToDate, 0, 9));
    XmlText += '</DataItem>';
    XmlText += '</DataItems>';
    XmlText += '</ReportParameters>';
    exit(XmlText);
end;

procedure PrintWithXmlFilter(CustomerNo: Code[20])
var
    TempBlob: Codeunit "Temp Blob";
    OutStream: OutStream;
    Customer: Record Customer;
    RequestXml: Text;
begin
    RequestXml := GetRequestPageXml(CustomerNo, CalcDate('<-1Y>', Today()), Today());
    TempBlob.CreateOutStream(OutStream);

    // Pass RequestXml as second parameter — request page is skipped, filters applied
    Report.SaveAs(Report::"Customer Loyalty Summary", RequestXml, ReportFormat::Pdf, OutStream, Customer);
end;
```

---

## Emailing a Report as PDF — Full Pattern

```al
codeunit 50060 "Report Email Sender"
{
    /// <summary>
    /// Generate a report as PDF and send it via email.
    /// </summary>
    procedure EmailReport(
        ReportId: Integer;
        FilterRecord: Variant;
        RecipientEmail: Text;
        Subject: Text;
        BodyHtml: Text;
        AttachmentFileName: Text)
    var
        TempBlob: Codeunit "Temp Blob";
        EmailMessage: Codeunit "Email Message";
        Email: Codeunit Email;
        OutStream: OutStream;
        InStream: InStream;
        RecRef: RecordRef;
    begin
        // Validate
        if RecipientEmail = '' then
            Error('Recipient email address cannot be empty.');

        // Generate PDF
        TempBlob.CreateOutStream(OutStream);
        RecRef.GetTable(FilterRecord);
        Report.SaveAs(ReportId, '', ReportFormat::Pdf, OutStream, RecRef);

        if not TempBlob.HasValue() then
            Error('Report generation produced no output. Check report filters.');

        // Build email
        TempBlob.CreateInStream(InStream);
        EmailMessage.Create(RecipientEmail, Subject, BodyHtml, true);  // true = HTML body
        EmailMessage.AddAttachment(AttachmentFileName, 'application/pdf', InStream);

        // Send
        if not TrySendEmail(Email, EmailMessage) then
            Error('Email sending failed: %1', GetLastErrorText());
    end;

    [TryFunction]
    local procedure TrySendEmail(var Email: Codeunit Email; var Message: Codeunit "Email Message"): Boolean
    begin
        Email.Send(Message, Enum::"Email Scenario"::Default);
    end;
}

// ──── USAGE FROM A PAGE ACTION ────
action(EmailInvoice)
{
    Caption = 'Email Invoice';
    ApplicationArea = All;
    Image = SendMail;
    ToolTip = 'Send this invoice to the customer by email.';

    trigger OnAction()
    var
        SalesInvHeader: Record "Sales Invoice Header";
        EmailSender: Codeunit "Report Email Sender";
        CustomerEmail: Text;
        Subject: Text;
        Body: Text;
    begin
        // Get customer email
        CustomerEmail := GetCustomerEmail(Rec."Sell-to Customer No.");
        if CustomerEmail = '' then
            Error('Customer %1 does not have an email address.', Rec."Sell-to Customer No.");

        // Set filter to current invoice
        SalesInvHeader.SetRange("No.", Rec."No.");

        Subject := StrSubstNo('Invoice %1 from %2', Rec."No.", CompanyName());
        Body := BuildEmailBody(Rec);

        EmailSender.EmailReport(
            Report::"Sales - Invoice",
            SalesInvHeader,
            CustomerEmail,
            Subject,
            Body,
            StrSubstNo('Invoice_%1.pdf', Rec."No."));

        Message('Invoice %1 has been sent to %2.', Rec."No.", CustomerEmail);
    end;
}
```

---

## Downloading a Report PDF to the Client Browser

For SaaS, you deliver files to the user by triggering a browser download via `File.DownloadFromStream`.

```al
procedure DownloadReportAsPDF(InvoiceNo: Code[20])
var
    SalesInvHeader: Record "Sales Invoice Header";
    TempBlob: Codeunit "Temp Blob";
    OutStream: OutStream;
    InStream: InStream;
    FileName: Text;
begin
    SalesInvHeader.SetRange("No.", InvoiceNo);

    TempBlob.CreateOutStream(OutStream);
    Report.SaveAs(Report::"Sales - Invoice", '', ReportFormat::Pdf, OutStream, SalesInvHeader);

    TempBlob.CreateInStream(InStream);
    FileName := StrSubstNo('Invoice_%1.pdf', InvoiceNo);

    // This triggers a browser download dialog in the BC Web Client
    File.DownloadFromStream(InStream, 'Download Invoice', '', 'PDF Files (*.pdf)|*.pdf', FileName);
end;
```

---

## Report Scheduler — Job Queue

To print/email reports on a schedule, use the Job Queue.

```al
codeunit 50070 "Scheduled Report Runner"
{
    // This codeunit is executed by the Job Queue
    trigger OnRun()
    var
        SalesInvHeader: Record "Sales Invoice Header";
        EmailSender: Codeunit "Report Email Sender";
        Customer: Record Customer;
    begin
        // Find all uninvoiced emails
        SalesInvHeader.SetRange("Email Sent", false);
        SalesInvHeader.SetRange("Posting Date", CalcDate('<-1D>', Today()), Today());

        if SalesInvHeader.FindSet() then
            repeat
                if Customer.Get(SalesInvHeader."Sell-to Customer No.") then
                    if Customer."E-Mail" <> '' then begin
                        SalesInvHeader.SetRecFilter();
                        EmailSender.EmailReport(
                            Report::"Sales - Invoice",
                            SalesInvHeader,
                            Customer."E-Mail",
                            StrSubstNo('Invoice %1', SalesInvHeader."No."),
                            '<p>Please find your invoice attached.</p>',
                            StrSubstNo('Invoice_%1.pdf', SalesInvHeader."No."));

                        SalesInvHeader."Email Sent" := true;
                        SalesInvHeader.Modify();
                    end;
            until SalesInvHeader.Next() = 0;
    end;
}

// ──── REGISTER THE JOB QUEUE ENTRY ────
procedure ScheduleDailyInvoiceEmail()
var
    JobQueueEntry: Record "Job Queue Entry";
begin
    JobQueueEntry.Init();
    JobQueueEntry."Object Type to Run" := JobQueueEntry."Object Type to Run"::Codeunit;
    JobQueueEntry."Object ID to Run" := Codeunit::"Scheduled Report Runner";
    JobQueueEntry."Run on Mondays" := true;
    JobQueueEntry."Run on Tuesdays" := true;
    JobQueueEntry."Run on Wednesdays" := true;
    JobQueueEntry."Run on Thursdays" := true;
    JobQueueEntry."Run on Fridays" := true;
    JobQueueEntry."Starting Time" := 060000T;   // 6:00 AM
    JobQueueEntry."Ending Time" := 070000T;     // 7:00 AM
    JobQueueEntry.Description := 'Daily Invoice Email Sender';
    JobQueueEntry.Status := JobQueueEntry.Status::Ready;
    JobQueueEntry.Insert(true);
end;
```

---

## Report Selection — Linking Reports to Document Types

BC uses the **Report Selection** table to map report IDs to document types (invoice, order confirmation, etc.). This drives what report is printed when a user clicks **Print** on a standard BC page.

```al
// Override the standard report selection (e.g., for sales invoices)
procedure SetCustomInvoiceReport()
var
    ReportSelections: Record "Report Selections";
begin
    // Remove existing selection
    ReportSelections.SetRange(Usage, ReportSelections.Usage::"S.Invoice");
    ReportSelections.DeleteAll();

    // Add your custom report
    ReportSelections.Init();
    ReportSelections.Usage := ReportSelections.Usage::"S.Invoice";
    ReportSelections.Sequence := '1';
    ReportSelections."Report ID" := Report::"MFG Custom Sales Invoice";
    ReportSelections.Insert();
end;
```

### Common Report Selection Usage Values

| Usage Value | When It's Used |
|---|---|
| `S.Quote` | Sales Quote |
| `S.Order` | Sales Order Confirmation |
| `S.Invoice` | Sales Invoice (posted) |
| `S.Cr.Memo` | Sales Credit Memo |
| `S.Shipment` | Sales Shipment |
| `P.Order` | Purchase Order |
| `P.Invoice` | Purchase Invoice |
| `P.Cr.Memo` | Purchase Credit Memo |
| `P.Receipt` | Purchase Receipt |
| `Reminder` | Reminder |
| `Fin.Charge` | Finance Charge |

---

## Document Sending Profiles

The **Document Sending Profile** controls how a document is delivered (print, email, disk).

```al
// Find the sending profile for a customer
procedure GetSendingProfile(CustomerNo: Code[20]): Record "Document Sending Profile"
var
    Customer: Record Customer;
    Profile: Record "Document Sending Profile";
begin
    Customer.Get(CustomerNo);
    if Customer."Document Sending Profile" <> '' then
        Profile.Get(Customer."Document Sending Profile")
    else
        Profile.GetDefault(Profile);
    exit(Profile);
end;

// Trigger sending according to the profile
procedure SendPostedInvoice(var SalesInvHeader: Record "Sales Invoice Header")
begin
    // This respects the customer's Document Sending Profile:
    // - Profile set to Print → prints
    // - Profile set to Email → emails PDF
    // - Profile set to Disk → saves PDF to file
    SalesInvHeader.SendRecords();
end;
```

---

## Printing Method Decision Guide

| Scenario | Method |
|---|---|
| User triggers print from a page | `Report.Run()` or `Report.RunModal()` |
| Silent background print (on-prem) | `Report.Print()` |
| Generate PDF for email attachment | `Report.SaveAs(ReportFormat::Pdf)` into `TempBlob` |
| Let user download PDF in browser | `Report.SaveAs()` → `File.DownloadFromStream()` |
| Run report logic without output | `ProcessingOnly = true` → `Report.Execute()` |
| Scheduled/automated printing | Job Queue → Codeunit → `Report.SaveAs()` |
| Standard document printing (standard pages) | `SalesHeader.SendRecords()` with Document Sending Profile |

---

## Common Mistakes

| Mistake | Fix |
|---|---|
| Using server file paths in SaaS | Always use `TempBlob` + `InStream`/`OutStream` |
| `Report.Print()` with no output in SaaS | Use `Report.SaveAs()` + email delivery instead |
| `Report.SaveAs()` produces empty TempBlob | Check that `TempBlob.HasValue()` — empty means no records matched the filter |
| Using `Report.Run()` in background sessions | Background (non-UI) sessions cannot show dialogs — use `Report.SaveAs()` |
| Passing wrong record type to `SaveAs` | Ensure the `RecordRef` or `Record` variable matches the dataitem's source table |

---

## Further Reading

- [Report.Run Method](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/methods-auto/report/reportinstance-run-method)
- [Report.SaveAs Method](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/methods-auto/report/report-saveas-method)
- [Document Sending Profiles](https://learn.microsoft.com/en-us/dynamics365/business-central/sales-how-setup-document-send-profiles)
- [Report Selections](https://learn.microsoft.com/en-us/dynamics365/business-central/ui-how-define-report-selection)
- [Email in AL](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-email)
