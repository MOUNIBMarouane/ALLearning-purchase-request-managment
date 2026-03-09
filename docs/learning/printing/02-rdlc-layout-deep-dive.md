# RDLC Layout — Deep Dive
> **Difficulty:** Intermediate → Advanced | **Version:** All BC Versions | **Platform:** Both

---

## Overview

RDLC (Report Definition Language Client-side) is an XML-based layout format inherited from SQL Server Reporting Services (SSRS). It is the most powerful layout option in Business Central — supporting pixel-precise design, complex grouping, running totals, conditional formatting, charts, and embedded images.

**Tools to design RDLC:**
- **SQL Server Report Builder** (recommended, free) — download from Microsoft
- **Visual Studio RDLC Designer** (via SSRS / Reporting Services)
- **Direct XML editing** (for advanced users)

---

## How RDLC Works with AL

```
AL Report Object                   RDLC File (.rdlc)
─────────────────                  ─────────────────────────────
dataset                   ──────►  <DataSets>
  dataitem(Customer)                 <DataSet Name="Customer_Customer">
    column(custNo; "No.")              Fields: custNo, custName, ...
    column(custName; Name)           </DataSet>
                                   </DataSets>

Labels section            ──────►  <ReportParameters>
  InvoiceTitleLbl                    (available via Parameters!...)
                                   </ReportParameters>

Request page options      ──────►  <ReportParameters>
  ShowDetails                        (available via Parameters!...)
```

The RDLC file is a linked resource in your AL project. When the report runs:
1. AL populates the datasets with data from BC
2. The RDLC engine reads the dataset and renders the layout
3. Output is produced (PDF, print, preview)

---

## RDLC XML Structure Overview

```xml
<?xml version="1.0" encoding="utf-8"?>
<Report xmlns="http://schemas.microsoft.com/sqlserver/reporting/2016/01/reportdefinition">

  <!-- Page size and margins -->
  <Page>
    <PageHeight>29.7cm</PageHeight>   <!-- A4 height -->
    <PageWidth>21cm</PageWidth>        <!-- A4 width -->
    <LeftMargin>1.5cm</LeftMargin>
    <RightMargin>1.5cm</RightMargin>
    <TopMargin>1.5cm</TopMargin>
    <BottomMargin>1.5cm</BottomMargin>
    <ColumnSpacing>0.13cm</ColumnSpacing>
  </Page>

  <!-- Data source connection (always this exact value for BC) -->
  <DataSources>
    <DataSource Name="DataSource1">
      <ConnectionProperties>
        <DataProvider>Report</DataProvider>
        <ConnectString>Data Source=Report</ConnectString>
      </ConnectionProperties>
    </DataSource>
  </DataSources>

  <!-- Datasets (one per AL dataitem) -->
  <DataSets>
    <DataSet Name="DataSet_Result">
      <Query>
        <DataSourceName>DataSource1</DataSourceName>
        <QueryParameters>...</QueryParameters>
        <QueryDesignerState>...</QueryDesignerState>
      </Query>
      <Fields>
        <!-- Each AL column becomes a Field here -->
        <Field Name="invoiceNo">
          <DataField>invoiceNo</DataField>
          <rd:TypeName>System.String</rd:TypeName>
        </Field>
        <Field Name="customerName">
          <DataField>customerName</DataField>
          <rd:TypeName>System.String</rd:TypeName>
        </Field>
        <!-- ... more fields ... -->
      </Fields>
    </DataSet>
  </DataSets>

  <!-- Visual body of the report -->
  <Body>
    <ReportItems>
      <!-- All visual elements go here: Tablix, Rectangle, Image, Textbox, etc. -->
    </ReportItems>
    <Height>29.7cm</Height>
  </Body>

  <!-- Page header (repeats on every page) -->
  <PageHeader>
    <Height>3cm</Height>
    <PrintOnFirstPage>true</PrintOnFirstPage>
    <PrintOnLastPage>true</PrintOnLastPage>
    <ReportItems>
      <!-- Logo, company name, page number, etc. -->
    </ReportItems>
  </PageHeader>

  <!-- Page footer (repeats on every page) -->
  <PageFooter>
    <Height>1.5cm</Height>
    <PrintOnFirstPage>true</PrintOnFirstPage>
    <PrintOnLastPage>true</PrintOnLastPage>
    <ReportItems>
      <!-- Page numbers, print date, etc. -->
    </ReportItems>
  </PageFooter>

</Report>
```

---

## Core RDLC Controls

### 1. Textbox — Displaying Data

The most basic control. Displays static text, a field value, or an expression.

```xml
<Textbox Name="CustomerNameBox">
  <Value>=Fields!customerName.Value</Value>
  <Style>
    <FontFamily>Segoe UI</FontFamily>
    <FontSize>10pt</FontSize>
    <FontWeight>Bold</FontWeight>
    <Color>=#1F3864</Color>
    <TextAlign>Left</TextAlign>
    <VerticalAlign>Middle</VerticalAlign>
    <PaddingLeft>2pt</PaddingLeft>
    <PaddingRight>2pt</PaddingRight>
  </Style>
  <Left>0cm</Left>
  <Top>0cm</Top>
  <Width>8cm</Width>
  <Height>0.6cm</Height>
  <CanGrow>true</CanGrow>     <!-- allows box to grow for long text -->
  <CanShrink>false</CanShrink>
</Textbox>
```

**Key Textbox Properties:**

| Property | Description |
|---|---|
| `CanGrow` | Allow the box to expand vertically for long content |
| `CanShrink` | Allow the box to shrink if content is short |
| `HideDuplicates` | Hide value if it repeats from the previous row (same as group) |
| `KeepTogether` | Prevent page break inside this element |

---

### 2. Tablix — The Repeating Grid

`Tablix` is the workhorse of RDLC. It renders repeating data (table rows, line items). A Tablix can be:
- A **flat table** (simple row repeat)
- A **matrix** (pivot with row + column groups)
- A **list** (free-form repeating section)

**Tablix Structure:**
```
Tablix
├── TablixBody          ← The data rows (repeated per record)
│   └── TablixRows
│       └── TablixRow  ← One row definition
│           └── TablixCells
│               └── TablixCell  ← Each cell contains a Textbox
│
├── TablixRowHierarchy  ← Defines row groups
│   └── TablixMembers
│       └── TablixMember (group or detail)
│
├── TablixColumnHierarchy  ← Defines column groups
│   └── TablixMembers
│       └── TablixMember
│
└── TablixCorner        ← Top-left corner (for matrix headers)
```

**Simple Line Items Tablix (XML Simplified):**
```xml
<Tablix Name="InvoiceLines">
  <DataSetName>DataSet_Result</DataSetName>

  <!-- Grouping: group rows by Invoice No. -->
  <TablixRowHierarchy>
    <TablixMembers>
      <!-- Group header: one row per invoice -->
      <TablixMember>
        <Group Name="InvoiceGroup">
          <GroupExpressions>
            <GroupExpression>=Fields!invoiceNo.Value</GroupExpression>
          </GroupExpressions>
        </Group>
        <TablixMembers>
          <!-- Detail rows: one row per invoice line -->
          <TablixMember>
            <TablixMembers>
              <TablixMember />  <!-- detail row -->
            </TablixMembers>
          </TablixMember>
        </TablixMembers>
        <!-- Group footer (subtotals) -->
        <TablixMember>
          <Group Name="InvoiceGroupFooter" />
        </TablixMember>
      </TablixMember>
    </TablixMembers>
  </TablixRowHierarchy>

  <!-- Left/Top (position on page) -->
  <Left>1.5cm</Left>
  <Top>5cm</Top>
  <Width>18cm</Width>
</Tablix>
```

---

### 3. Rectangle — Container and Grouping

Rectangles group elements visually and control page breaks.

```xml
<Rectangle Name="InvoiceHeaderBox">
  <Style>
    <BackgroundColor>=IIF(Fields!isVIPCustomer.Value, "#FFF8DC", "White")</BackgroundColor>
    <BorderStyle>
      <Default>Solid</Default>
    </BorderStyle>
    <BorderColor>
      <Default>=#CCCCCC</Default>
    </BorderColor>
  </Style>
  <ReportItems>
    <!-- nested controls here -->
  </ReportItems>
  <PageBreak>
    <BreakLocation>After</BreakLocation>   <!-- page break after each invoice -->
  </PageBreak>
  <Left>0cm</Left>
  <Top>0cm</Top>
  <Width>18cm</Width>
  <Height>4cm</Height>
  <KeepTogether>true</KeepTogether>
</Rectangle>
```

---

### 4. Image — Company Logo and Embedded Images

```xml
<!-- Embedded image from database (binary field) -->
<Image Name="CompanyLogo">
  <Source>Database</Source>
  <Value>=Fields!companyLogoBase64.Value</Value>
  <MIMEType>image/png</MIMEType>
  <Sizing>FitProportional</Sizing>
  <Left>0cm</Left>
  <Top>0cm</Top>
  <Width>4cm</Width>
  <Height>2cm</Height>
</Image>

<!-- External image (requires EnableExternalImages=true in AL) -->
<Image Name="CompanyLogoExternal">
  <Source>External</Source>
  <Value>https://company.com/logo.png</Value>
  <Sizing>FitProportional</Sizing>
</Image>

<!-- Embedded in RDLC file itself (base64) -->
<Image Name="StaticLogo">
  <Source>Embedded</Source>
  <Value>EmbeddedImage1</Value>  <!-- references <EmbeddedImages> section -->
  <Sizing>FitProportional</Sizing>
</Image>
```

**Loading company logo from AL:**
```al
// In the report's OnPreDataItem trigger
var
    CompanyInfo: Record "Company Information";
    TempBlob: Codeunit "Temp Blob";
    Base64: Codeunit "Base64 Convert";
    InStream: InStream;
    LogoBase64: Text;
begin
    CompanyInfo.Get();
    CompanyInfo.CalcFields(Picture);            // load the BLOB field

    if CompanyInfo.Picture.HasValue() then begin
        CompanyInfo.Picture.CreateInStream(InStream);
        LogoBase64 := Base64.ToBase64(InStream); // convert to base64
    end;
end;
```

```al
// Then expose as a column
column(companyLogoBase64; LogoBase64) { }
```

---

## RDLC Expressions — Complete Reference

Expressions are evaluated by the RDLC engine. They always start with `=`.

### Field Access
```
=Fields!columnName.Value
=Fields!customerName.Value
=Fields!postingDate.Value
```

### Labels (from AL `labels` section)
```
=Parameters!InvoiceTitleLbl.Value
=Parameters!TotalLbl.Value
```

### Request Page Options
```
=Parameters!ShowVATSummary.Value          // Boolean
=Parameters!LogoPosition.Value            // Integer (option ordinal)
```

### String Functions
```
=Fields!customerName.Value & " - " & Fields!customerNo.Value
=Left(Fields!description.Value, 50)
=Right(Fields!description.Value, 10)
=Mid(Fields!code.Value, 2, 5)
=Len(Fields!name.Value)
=UCase(Fields!tier.Value)
=LCase(Fields!tier.Value)
=Trim(Fields!address.Value)
=Replace(Fields!text.Value, ",", ";")
=InStr(Fields!text.Value, "search")
=Format(Fields!amount.Value, "N2")        // .NET format string: "1,234.56"
=Format(Fields!date.Value, "dd/MM/yyyy")
=Format(Fields!date.Value, "MMMM dd, yyyy")  // "January 15, 2024"
```

### Math and Aggregation
```
=Fields!qty.Value * Fields!unitPrice.Value
=Fields!amount.Value * (1 - Fields!discPct.Value / 100)
=Round(Fields!amount.Value, 0.01)
=Abs(Fields!amount.Value)
=Int(Fields!amount.Value)
=Math.Floor(Fields!amount.Value)

// Aggregate inside a group
=Sum(Fields!lineAmount.Value)
=Count(Fields!lineNo.Value)
=Avg(Fields!unitPrice.Value)
=Max(Fields!amount.Value)
=Min(Fields!amount.Value)
=First(Fields!companyName.Value)          // first value in group
=Last(Fields!companyName.Value)           // last value in group

// Aggregate across entire dataset (scope parameter)
=Sum(Fields!lineAmount.Value, "DataSet_Result")         // all rows
=Sum(Fields!lineAmount.Value, "InvoiceGroup")           // within a specific group
=RunningValue(Fields!lineAmount.Value, Sum, "InvoiceGroup")  // running total
=RowNumber("DataSet_Result")              // row number across whole dataset
=RowNumber(Nothing)                       // row number within current group
```

### Conditional Expressions
```
=IIF(Fields!amount.Value > 0, "Debit", "Credit")
=IIF(Fields!isVIP.Value, "VIP Customer", "Standard Customer")
=IIF(Fields!dueDate.Value < Today(), "OVERDUE", "")
=Switch(
    Fields!tier.Value = "Platinum", "⭐ Platinum",
    Fields!tier.Value = "Gold",     "🥇 Gold",
    Fields!tier.Value = "Silver",   "🥈 Silver",
    True,                           "Standard"
)
=Choose(Fields!priorityCode.Value + 1, "Low", "Medium", "High", "Critical")
```

### Date and Time Expressions
```
=Today()                                  // current date
=Now()                                    // current date+time
=Year(Fields!postingDate.Value)
=Month(Fields!postingDate.Value)
=Day(Fields!postingDate.Value)
=DateDiff("d", Fields!orderDate.Value, Today())    // days since order
=DateAdd("d", 30, Fields!invoiceDate.Value)         // add 30 days
=MonthName(Month(Fields!date.Value))                // "January"
=Format(Fields!date.Value, "MMMM yyyy")             // "January 2024"
```

### Visibility Expressions
```xml
<Visibility>
  <Hidden>=IIF(Fields!qty.Value = 0, true, false)</Hidden>
  <ToggleItem>ShowDetailsToggle</ToggleItem>
</Visibility>
```

### Color Expressions
```
=IIF(Fields!amount.Value < 0, "Red", "Black")
=IIF(Fields!isOverdue.Value, "#FFE0E0", "White")
=IIF(RowNumber(Nothing) MOD 2 = 0, "#F5F5F5", "White")    // alternating rows
```

---

## Page Breaks

### Between Records/Groups
```xml
<!-- Add to TablixMember Group -->
<PageBreak>
  <BreakLocation>After</BreakLocation>   <!-- After | Before | Between -->
</PageBreak>
```

### Keep Group Together on One Page
```xml
<TablixMember>
  <Group Name="InvoiceGroup">...</Group>
  <KeepWithGroup>After</KeepWithGroup>    <!-- keep header with first detail row -->
  <KeepTogether>true</KeepTogether>       <!-- keep entire group on one page -->
</TablixMember>
```

---

## Pagination and Page Numbers

```
=Globals!PageNumber                       // current page number
=Globals!TotalPages                       // total pages
=Globals!PageNumber & " of " & Globals!TotalPages    // "3 of 7"
=Globals!ReportName                       // report name
=Globals!ExecutionTime                    // when the report ran
```

---

## RDLC Design Workflow Step-by-Step

### Step 1: Export blank RDLC from BC

1. Open **Report Layout Selection** in BC
2. Find your report ID
3. Click **Manage Layouts** → **New** → **RDLC**
4. BC downloads a starter `.rdlc` file with all your dataset columns defined

### Step 2: Open in SQL Server Report Builder

1. Open SQL Server Report Builder
2. `File` → `Open` → select your `.rdlc`
3. The **Report Data** panel (left) shows all your dataset fields

### Step 3: Design the Layout

**Common layout for an invoice:**
```
┌─────────────────────────────────────────────────────────────┐
│ PAGE HEADER                                                  │
│ [Logo]        Company Name          Invoice No: {InvNo}     │
│               Company Address       Date: {Date}            │
│               VAT No: {VATNo}       Due Date: {DueDate}     │
├─────────────────────────────────────────────────────────────┤
│ BODY (Tablix with InvoiceGroup)                             │
│                                                              │
│ Bill To:                                                     │
│ {CustomerName}                                               │
│ {CustomerAddress}                                            │
│                                                              │
│ ┌──────┬──────────────────┬──────┬──────────┬────────────┐  │
│ │ Item │ Description      │ Qty  │ Price    │ Amount     │  │
│ ├──────┼──────────────────┼──────┼──────────┼────────────┤  │
│ │{No.} │ {Description}    │{Qty} │{UnitPrice│{LineAmt}   │  │
│ ├──────┴──────────────────┴──────┴──────────┴────────────┤  │
│ │                              Subtotal: {Sum(LineAmt)}  │  │
│ │                              VAT (20%): {VATAmt}       │  │
│ │                              TOTAL:    {TotalInclVAT}  │  │
│ └─────────────────────────────────────────────────────────┘  │
│                                                              │
│ Payment Terms: {PaymentTerms}                               │
│ Bank: {BankName} | IBAN: {IBAN}                             │
├─────────────────────────────────────────────────────────────┤
│ PAGE FOOTER                                                  │
│ Page {PageNumber} of {TotalPages}       Printed: {Now()}   │
└─────────────────────────────────────────────────────────────┘
```

### Step 4: Save RDLC back to your AL project

Save the `.rdlc` file into your AL project folder (e.g., `Reports/MyInvoice.rdlc`) and reference it in the `rendering` section of your report object.

### Step 5: Publish and test

Press `F5` in VSCode to publish. Navigate to the report in BC and run it.

---

## Common RDLC Mistakes and Fixes

| Mistake | Symptom | Fix |
|---|---|---|
| Column name mismatch | `#Error` or blank value in field | Check AL column name vs RDLC `DataField` name — must match exactly |
| Missing `CanGrow = true` | Text gets cut off | Set `CanGrow = true` on all multi-line textboxes |
| `Sum()` in wrong scope | Shows total for all records, not current group | Use `Sum(Fields!x.Value, "GroupName")` with the correct group name |
| `First()` used outside a group | Shows only the very first record's value | Wrap in the correct group and use `First()` within that scope |
| Page break not working | All invoices print on one page | Add `<PageBreak>` to the group TablixMember, not the detail row |
| Logo shows blank | Company logo not loading | Ensure `CalcFields(Picture)` is called and field is exposed as base64 column |
| Running total resets unexpectedly | `RunningValue` scoped incorrectly | Check the scope parameter matches the group name exactly |
| Report hangs on large datasets | Timeout | Use `SetLoadFields`, check for `CalcFields` in loops |

---

## Exercise — Build a Real RDLC Invoice

Build a complete RDLC-based sales invoice report:

1. **Header section** (per invoice, not repeating): company logo, invoice no., dates, customer address, your company address
2. **Line items table**: item no., description, qty, unit price, discount %, line amount
3. **VAT summary section**: group lines by VAT% and show base, VAT, total per rate
4. **Footer totals**: subtotal (ex VAT), VAT amount, grand total (incl VAT)
5. **Page footer**: "Page X of Y" — `=Globals!PageNumber & " of " & Globals!TotalPages`
6. **Conditional formatting**: highlight overdue invoices (due date < today) with a light red background
7. **Page break** between each invoice

---

## Further Reading

- [Developing RDLC Report Layouts](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-rdlc-report-layout)
- [Report Layouts Overview](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-report-layout-overview)
- [SQL Server Report Builder Download](https://www.microsoft.com/en-us/download/details.aspx?id=53613)
- [SSRS Expression Reference](https://learn.microsoft.com/en-us/sql/reporting-services/report-design/expression-reference-report-builder-and-ssrs)
