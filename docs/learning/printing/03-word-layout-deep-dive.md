# Word Layout — Deep Dive
> **Difficulty:** Intermediate → Advanced | **Version:** BC20+ | **Platform:** Both

---

## Overview

Word layouts use Microsoft Word `.docx` files as report templates. They are ideal for:
- **Document templates** that need rich text formatting (bold, italic, fonts, colors)
- **Business documents** like contracts, quotes, confirmations, letters
- **Layouts that non-developers need to maintain** (marketing/sales can edit Word)
- **Simple documents** where RDLC's complexity is overkill

**Word layouts are NOT ideal for:**
- Complex aggregations, running totals, or cross-tab reports → use RDLC
- Pixel-perfect print layouts → use RDLC
- Very large datasets (>10,000 rows) → use RDLC

---

## How Word Layouts Work

```
AL Report Dataset           Word Document (.docx)
──────────────────          ──────────────────────────────────
column(custName; ...)  →    <<custName>>  (Word content control)
column(invoiceNo; ...) →    <<invoiceNo>> (Word content control)
column(lineAmount; ...) →   <<lineAmount>> (in a repeating table row)
```

Word content controls are special fields embedded in the Word document. The BC Word rendering engine replaces them with actual data when the report runs.

---

## Setting Up a Word Layout

### Step 1: Install the BC Word Add-In

The BC Word Add-In must be installed in Microsoft Word. It is available from the BC Web Client.

1. In BC, go to **Report Layout Selection**
2. Find your report
3. Click **Manage Layouts** → **New** → **Word** → **Download**
4. BC downloads a starter `.docx` with the dataset schema embedded (but no visible content controls yet)

### Step 2: Enable Developer Tab in Word

1. `File` → `Options` → `Customize Ribbon`
2. Check `Developer` in the right panel
3. Click OK

### Step 3: Open the BC Add-In Panel

1. In Word, go to `Insert` → `Add-ins`
2. Find **Microsoft Dynamics 365 Business Central** add-in
3. This opens a panel showing all your dataset fields

### Step 4: Insert Content Controls

There are two types of content controls used:

| Control Type | Used For | How to Insert |
|---|---|---|
| **Plain Text** | Single value (name, date, number) | Click field in BC Add-In panel → Insert |
| **Repeating** | Rows of data (invoice lines) | Select a table row → Use "Repeating" in BC Add-In |

---

## Word Document Structure for an Invoice

```
┌──────────────────────────────────────────────────────────┐
│  [Company Logo]       SALES INVOICE                       │
│  Company Name         Invoice No: «invoiceNo»             │
│  Company Address      Date: «postingDateFormatted»        │
│                       Due Date: «dueDateFormatted»         │
├──────────────────────────────────────────────────────────┤
│  Bill To:                                                  │
│  «customerName»                                           │
│  «customerAddress»                                        │
│  «customerCity», «customerPostCode»                       │
│                                                           │
│ ┌────────┬─────────────────┬──────┬─────────┬──────────┐  │
│ │ Item   │ Description     │ Qty  │ Price   │ Amount   │  │
│ ├────────┼─────────────────┼──────┼─────────┼──────────┤  │
│ │«itemNo»│«description»    │«qty»│«unitPric│«lineAmt» │  │← Repeating row
│ └────────┴─────────────────┴──────┴─────────┴──────────┘  │
│                                                           │
│                       Subtotal: «totalExVAT»              │
│                       VAT:      «vatAmount»               │
│                       TOTAL:    «totalInclVAT»            │
│                                                           │
│  Thank you for your business!                             │
└──────────────────────────────────────────────────────────┘
```

---

## AL Report Configuration for Word Layout

```al
report 50200 "Customer Quote - Word"
{
    Caption = 'Customer Quote';
    UsageCategory = Documents;
    ApplicationArea = All;
    DefaultRenderingLayout = WordLayout;

    // WordMergeDataItem specifies the ROOT dataitem for Word merge.
    // Word iterates ONE document per record of this dataitem.
    WordMergeDataItem = SalesHeader;

    dataset
    {
        dataitem(SalesHeader; "Sales Header")
        {
            DataItemTableView = where("Document Type" = const(Quote));
            RequestFilterFields = "No.", "Sell-to Customer No.";

            // All single-value fields (header data)
            column(quoteNo; "No.") { }
            column(quoteDate; Format("Document Date", 0, '<Day,2>/<Month,2>/<Year4>')) { }
            column(validUntilDate; Format("Quote Valid Until Date", 0, '<Day,2>/<Month,2>/<Year4>')) { }
            column(customerNo; "Sell-to Customer No.") { }
            column(customerName; "Sell-to Customer Name") { }
            column(customerAddress; "Sell-to Address") { }
            column(customerCity; "Sell-to City") { }
            column(customerPostCode; "Sell-to Post Code") { }
            column(paymentTerms; "Payment Terms Code") { }
            column(currencyCode; "Currency Code") { }
            column(companyNameCol; CompanyName()) { }
            column(totalExVAT; Amount) { }
            column(vatAmount; "Amount Including VAT" - Amount) { }
            column(totalInclVAT; "Amount Including VAT") { }

            // IMPORTANT for Word: nested items go here
            // Word maps them to Repeating content controls
            dataitem(SalesLine; "Sales Line")
            {
                DataItemLink = "Document Type" = field("Document Type"),
                               "Document No." = field("No.");
                DataItemTableView =
                    sorting("Document No.", "Line No.")
                    where(Type = filter(<> " "));

                // These become the repeating row columns in Word
                column(lineNo; "Line No.") { }
                column(itemNo; "No.") { }
                column(description; Description) { }
                column(quantity; Quantity) { }
                column(unitOfMeasure; "Unit of Measure Code") { }
                column(unitPrice; "Unit Price") { }
                column(lineDiscountPct; "Line Discount %") { }
                column(lineAmount; "Line Amount") { }
                column(vatPct; "VAT %") { }
            }
        }
    }

    rendering
    {
        layout(WordLayout)
        {
            Type = Word;
            LayoutFile = 'Reports/CustomerQuote.docx';
            Caption = 'Customer Quote (Word)';
        }
        layout(RDLCFallback)
        {
            Type = RDLC;
            LayoutFile = 'Reports/CustomerQuote.rdlc';
            Caption = 'Customer Quote (RDLC)';
        }
    }
}
```

---

## Word Content Control Types — Full Reference

### Plain Text Content Control
Used for single scalar values (strings, numbers, dates).

```
In Word: Insert → BC Add-in → Click field → "Insert as Plain Text"
Result: «customerName»   ← this is a plain text content control
```

### Repeating Content Control
Used for table rows that repeat per record.

```
In Word:
1. Insert a table with header row and ONE data row
2. Select the data row
3. In BC Add-in → Click "Mark as Repeating" (or use Developer → Content Controls → Repeating Section Content Control)
4. Inside the repeating row, insert Plain Text controls for each column

Result:
┌──────────────────────────────────────────────────────┐
│ [Repeating Section Content Control — SalesLine]       │
│  «itemNo»  «description»  «qty»  «unitPrice»  «amt»   │
└──────────────────────────────────────────────────────┘
```

### Picture Content Control
Used for logos and images (BLOB fields).

```
In Word: Developer tab → Content Controls → Picture Content Control
Tag: set the tag to the column name (e.g., companyLogo)
```

**AL side — expose image as base64:**
```al
column(companyLogo; CompanyLogoBase64Text) { }

// In OnPreDataItem:
trigger OnPreDataItem()
var
    CompanyInfo: Record "Company Information";
    Base64: Codeunit "Base64 Convert";
    InStream: InStream;
begin
    CompanyInfo.Get();
    CompanyInfo.CalcFields(Picture);
    if CompanyInfo.Picture.HasValue() then begin
        CompanyInfo.Picture.CreateInStream(InStream);
        CompanyLogoBase64Text := Base64.ToBase64(InStream);
    end;
end;
```

---

## Content Control Tags — The Mapping Rule

The **Tag** property of a Word content control **must exactly match** the AL column name.

```
AL column:                        Word content control Tag:
column(invoiceNo; "No.")    →     Tag: "invoiceNo"
column(customerName; Name)  →     Tag: "customerName"
column(lineAmount; ...)     →     Tag: "lineAmount"
```

To set/check a content control tag in Word:
1. Click the content control
2. `Developer` tab → `Properties`
3. Check the **Tag** field — it must match the AL column name exactly (case-sensitive)

---

## Handling Multiple Languages in Word Layouts

Word layouts support translation via `.xlf` files in your AL project.

```al
// In AL labels section:
labels
{
    InvoiceTitleLbl = 'Sales Invoice';
    TotalLbl = 'Total';
    ThankYouLbl = 'Thank you for your business!';
}

// In Word, use label columns:
column(invoiceTitleLbl; InvoiceTitleLbl) { }
column(totalLbl; TotalLbl) { }
```

The label values are automatically translated when the report runs in a different language.

---

## Uploading Word Layout Back to BC

### Option A: Via AL Project (recommended for developers)
1. Save `.docx` in your AL project folder (e.g., `Reports/CustomerQuote.docx`)
2. Reference it in the `rendering` section
3. Publish the extension — BC picks up the layout automatically

### Option B: Via BC UI (for quick testing)
1. Go to **Report Layout Selection** in BC
2. Find your report
3. **Manage Layouts** → **New** → **Word** → **Import**
4. Upload your `.docx`
5. Set it as the default layout

---

## Word Layout Limitations

| Limitation | Workaround |
|---|---|
| Cannot calculate running totals | Pre-calculate in AL `OnAfterGetRecord` |
| Limited formatting expressions | Calculate formatted text in AL and expose as a column |
| No sub-reports | Use nested dataitems |
| No charts | Use RDLC for chart-heavy reports |
| Cannot span multiple datasets | All data must flow from one dataset hierarchy |
| Page numbers (`Page X of Y`) | Not easily supported — use RDLC for this |
| Complex conditional formatting | Pre-calculate condition in AL, use conditional columns |

---

## Word vs RDLC — When to Choose Which

| Requirement | Word | RDLC |
|---|---|---|
| Non-developer editable | ✅ Best | ❌ Requires Report Builder |
| Complex aggregations/totals | ❌ Limited | ✅ Full support |
| Running totals | ❌ No | ✅ `RunningValue()` |
| Charts / graphs | ❌ No | ✅ Full chart support |
| Page X of Y | ❌ Difficult | ✅ `Globals!PageNumber` |
| Alternating row colors | ❌ No | ✅ `RowNumber MOD 2` |
| Rich text formatting | ✅ Full Word formatting | ❌ Limited |
| Templates managed by business users | ✅ Ideal | ❌ Not practical |
| Print labels / barcodes | ❌ Limited | ✅ Full support |
| Multi-language support | ✅ via .xlf | ✅ via .xlf |

---

## Exercise — Build a Quote Using Word Layout

1. Create a report for **Sales Quotes** (`"Sales Header"` with `"Document Type" = Quote`)
2. Dataset: header fields + nested `"Sales Line"` dataitem
3. Create a Word document in a professional quote format
4. Insert content controls for:
   - Header: quote no., date, valid until, customer address, your company address
   - Repeating table: item no., description, qty, unit price, line amount
   - Footer: total ex-VAT, VAT, grand total
5. Upload to BC and test — verify data populates correctly
6. Add a second rendering layout (RDLC) as a fallback

---

## Further Reading

- [Word Report Layouts](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-creating-word-report-layout)
- [Using Content Controls in Word](https://learn.microsoft.com/en-us/dynamics365/business-central/ui-how-add-fields-word-report-layout)
- [Report Layout Selection](https://learn.microsoft.com/en-us/dynamics365/business-central/ui-manage-report-layouts)
