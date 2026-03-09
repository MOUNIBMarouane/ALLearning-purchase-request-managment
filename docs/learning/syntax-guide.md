# Syntax Guide — Complete AL Language Reference
> **Difficulty:** Beginner → Intermediate | **Version:** All BC Versions | **Platform:** Both

---

## Overview

This is your complete AL syntax reference. Use it as a quick-lookup guide while developing. Every syntax element is shown with a working example.

---

## 1. File and Object Structure

### General Object Syntax
```al
objecttype ObjectId "Object Name"
{
    // Properties
    PropertyName = Value;

    // Sections (fields, layout, actions, etc.)
    sectionname
    {
        // ...
    }

    // Triggers
    trigger TriggerName()
    begin
        // code
    end;

    // Procedures
    procedure MyProcedure()
    begin
        // code
    end;

    // Variables
    var
        MyVar: Integer;
}
```

### Naming Conventions
```al
// Object names: PascalCase in double-quotes
table 50000 "Sales Header Ext"

// Field names: PascalCase in double-quotes
field(1; "Customer No."; Code[20]) { }

// Procedure names: PascalCase, no quotes
procedure CalculateDiscount()

// Local variable names: camelCase
var
    totalAmount: Decimal;
    customerName: Text[100];

// Global/parameter names: PascalCase
procedure Process(CustomerNo: Code[20]; Amount: Decimal)
```

---

## 2. Variable Declaration

```al
var
    // Primitives
    MyInteger: Integer;
    MyDecimal: Decimal;
    MyText: Text[250];
    MyCode: Code[20];
    MyBoolean: Boolean;
    MyDate: Date;
    MyTime: Time;
    MyDateTime: DateTime;
    MyBigInt: BigInteger;

    // Records
    CustomerRec: Record Customer;
    ItemRec: Record Item temporary;    // in-memory table

    // Dynamic references
    RecRef: RecordRef;
    FldRef: FieldRef;

    // Collections
    NameList: List of [Text[100]];
    LookupMap: Dictionary of [Code[20], Text[100]];
    NumberArray: Array[10] of Integer;

    // JSON
    JsonObj: JsonObject;
    JsonArr: JsonArray;
    JsonTok: JsonToken;
    JsonVal: JsonValue;

    // HTTP
    Client: HttpClient;
    Request: HttpRequestMessage;
    Response: HttpResponseMessage;
    Content: HttpContent;
    Headers: HttpHeaders;

    // Text building
    Builder: TextBuilder;

    // Enums
    Status: Enum "My Status Enum";

    // Labels (translated text)
    NotFoundMsg: Label 'Record %1 not found.', Comment = '%1 = the record key';
    ConfirmDeleteMsg: Label 'Delete this record?';
```

---

## 3. Type Conversions

```al
// Integer → Decimal
var
    i: Integer;
    d: Decimal;
begin
    i := 5;
    d := i;   // implicit conversion

// Integer → Text
    Message(Format(i));           // '5'
    Message('%1', i);             // '5' (auto-formatted)

// Decimal → Integer
    i := Round(d, 1, '=');        // rounds to nearest integer

// Text → Integer
    Evaluate(i, '42');            // Evaluate returns Boolean; i = 42

// Text → Decimal
    Evaluate(d, '3.14');

// Date → Text
    Message(Format(Today()));
    Message(Format(Today(), 0, '<Day,2>/<Month,2>/<Year4>'));

// Text → Date
    Evaluate(MyDate, '01/15/2024');

// Code → Text (direct assignment)
    MyText := MyCode;

// Boolean → Text
    Message(Format(true));    // 'true' or 'Yes' depending on locale
```

---

## 4. String Operations

```al
var
    s: Text[250];
    sub: Text[50];
    i: Integer;
begin
    s := 'Hello, World!';

    // Length
    i := StrLen(s);                        // 13

    // Substring
    sub := CopyStr(s, 1, 5);              // 'Hello'

    // Position of substring
    i := StrPos(s, 'World');              // 8

    // Uppercase / Lowercase
    s := UpperCase(s);
    s := LowerCase(s);

    // Padding
    s := PadStr(s, 20);                   // right-pads with spaces to length 20
    s := PadStr(s, 20, '*');              // right-pads with '*'

    // Trim
    s := DelChr(s, '<>');                 // trim both sides
    s := DelChr(s, '<');                  // trim left
    s := DelChr(s, '>');                  // trim right

    // Replace characters
    s := DelChr(s, '=', ',');            // remove all commas

    // Convert to number
    Evaluate(i, s);

    // TextBuilder (efficient concatenation)
    var Builder: TextBuilder;
    Builder.Append('First');
    Builder.Append(' ');
    Builder.Append('Second');
    s := Builder.ToText();               // 'First Second'
end;
```

---

## 5. Date and Time Operations

```al
var
    d: Date;
    t: Time;
    dt: DateTime;
    i: Integer;
begin
    // Current values
    d := Today();
    t := Time();
    dt := CurrentDateTime();

    // Date arithmetic
    d := CalcDate('<+7D>', d);           // add 7 days
    d := CalcDate('<-1M>', d);           // subtract 1 month
    d := CalcDate('<CM>', d);            // end of current month
    d := CalcDate('<-CM>', d);           // start of current month
    d := CalcDate('<CY>', d);            // end of current year
    d := CalcDate('<1Y>', Today());      // one year from today

    // Extract parts
    i := Date2DWY(d, 1);               // day of week (1=Mon, 7=Sun)
    i := Date2DWY(d, 2);               // week number
    i := Date2DWY(d, 3);               // year

    // Create date from parts
    d := DMY2Date(15, 1, 2024);        // Jan 15, 2024

    // DateTime operations
    dt := CreateDateTime(d, t);
    d := DT2Date(dt);
    t := DT2Time(dt);
end;
```

---

## 6. Collections

### List
```al
var
    Names: List of [Text[100]];
    Name: Text[100];
    i: Integer;
begin
    // Add items
    Names.Add('Alice');
    Names.Add('Bob');
    Names.Add('Charlie');

    // Count
    i := Names.Count();   // 3

    // Access by index (1-based)
    Name := Names.Get(1);   // 'Alice'

    // Contains
    if Names.Contains('Bob') then
        Message('Found Bob');

    // Remove
    Names.Remove('Bob');

    // Iterate
    foreach Name in Names do
        Message(Name);

    // Insert at position
    Names.Insert(1, 'Zara');   // insert at position 1
end;
```

### Dictionary
```al
var
    Prices: Dictionary of [Code[20], Decimal];
    Price: Decimal;
    Keys: List of [Code[20]];
    Key: Code[20];
begin
    // Add / Set
    Prices.Add('ITEM-001', 29.99);
    Prices.Set('ITEM-001', 35.00);   // update existing

    // Get
    if Prices.ContainsKey('ITEM-001') then begin
        Price := Prices.Get('ITEM-001');
        Message('Price: %1', Price);
    end;

    // Get all keys
    Keys := Prices.Keys();
    foreach Key in Keys do
        Message('%1: %2', Key, Prices.Get(Key));

    // Remove
    Prices.Remove('ITEM-001');

    // Count
    Message('Items: %1', Prices.Count());
end;
```

### Array
```al
var
    Scores: Array[5] of Integer;
    i: Integer;
begin
    // Set values
    Scores[1] := 95;
    Scores[2] := 87;
    Scores[3] := 72;

    // Read values
    for i := 1 to ArrayLen(Scores) do
        Message('Score %1: %2', i, Scores[i]);
end;
```

---

## 7. JSON Handling

```al
procedure BuildJson()
var
    JsonObj: JsonObject;
    JsonArr: JsonArray;
    Inner: JsonObject;
    JsonText: Text;
begin
    JsonObj.Add('Name', 'Alice');
    JsonObj.Add('Age', 30);
    JsonObj.Add('IsActive', true);

    Inner.Add('Street', '123 Main St');
    Inner.Add('City', 'Seattle');
    JsonObj.Add('Address', Inner);

    JsonArr.Add('Reading');
    JsonArr.Add('Coding');
    JsonObj.Add('Hobbies', JsonArr);

    JsonObj.WriteTo(JsonText);
    Message(JsonText);
    // Output: {"Name":"Alice","Age":30,"IsActive":true,...}
end;

procedure ParseJson(JsonText: Text)
var
    JsonObj: JsonObject;
    Token: JsonToken;
    Name: Text;
    Age: Integer;
begin
    JsonObj.ReadFrom(JsonText);

    JsonObj.Get('Name', Token);
    Name := Token.AsValue().AsText();

    JsonObj.Get('Age', Token);
    Age := Token.AsValue().AsInteger();

    Message('Name: %1, Age: %2', Name, Age);
end;
```

---

## 8. HTTP Requests

```al
procedure CallExternalAPI(Url: Text): Text
var
    Client: HttpClient;
    Response: HttpResponseMessage;
    Content: HttpContent;
    ResponseText: Text;
begin
    // GET request
    Client.Get(Url, Response);

    if not Response.IsSuccessStatusCode() then
        Error('HTTP Error: %1 %2', Response.HttpStatusCode(), Response.ReasonPhrase());

    Response.Content().ReadAs(ResponseText);
    exit(ResponseText);
end;

procedure PostJson(Url: Text; Payload: Text): Text
var
    Client: HttpClient;
    Request: HttpRequestMessage;
    Response: HttpResponseMessage;
    Content: HttpContent;
    Headers: HttpHeaders;
    ResponseText: Text;
begin
    Content.WriteFrom(Payload);
    Content.GetHeaders(Headers);
    Headers.Remove('Content-Type');
    Headers.Add('Content-Type', 'application/json');

    Request.Content(Content);
    Request.Method('POST');
    Request.SetRequestUri(Url);

    Client.Send(Request, Response);

    if not Response.IsSuccessStatusCode() then
        Error('Post failed: %1', Response.HttpStatusCode());

    Response.Content().ReadAs(ResponseText);
    exit(ResponseText);
end;
```

---

## 9. Enum Objects

```al
// Define an enum
enum 50000 "Order Priority"
{
    Extensible = true;   // allows other extensions to add values

    value(0; Normal) { Caption = 'Normal'; }
    value(1; High) { Caption = 'High'; }
    value(2; Critical) { Caption = 'Critical'; }
}

// Use in a table field
field(10; Priority; Enum "Order Priority")
{
    Caption = 'Priority';
    DataClassification = CustomerContent;
}

// Use in code
procedure ProcessByPriority(Priority: Enum "Order Priority")
begin
    case Priority of
        "Order Priority"::Critical:
            ProcessImmediately();
        "Order Priority"::High:
            ProcessSoon();
        else
            ProcessNormally();
    end;
end;
```

---

## 10. Interface and Polymorphism

```al
// Define interface
interface "IDiscount Calculator"
{
    procedure CalculateDiscount(Amount: Decimal): Decimal;
}

// Implement interface
codeunit 50010 "Standard Discount" implements "IDiscount Calculator"
{
    procedure CalculateDiscount(Amount: Decimal): Decimal
    begin
        exit(Amount * 0.1);   // 10% discount
    end;
}

codeunit 50011 "VIP Discount" implements "IDiscount Calculator"
{
    procedure CalculateDiscount(Amount: Decimal): Decimal
    begin
        exit(Amount * 0.25);   // 25% discount
    end;
}

// Use the interface
procedure ApplyDiscount(CustomerType: Enum "Customer Type"; Amount: Decimal): Decimal
var
    Calc: Interface "IDiscount Calculator";
begin
    Calc := CustomerType;   // enum value maps to implementing codeunit
    exit(Amount - Calc.CalculateDiscount(Amount));
end;
```

---

## 11. Events

### Publishing an Event
```al
codeunit 50020 "My Event Publisher"
{
    [IntegrationEvent(false, false)]
    procedure OnBeforeProcessOrder(var SalesHeader: Record "Sales Header"; var IsHandled: Boolean)
    begin
        // This is intentionally empty — it's just a hook point
    end;

    procedure ProcessOrder(var SalesHeader: Record "Sales Header")
    var
        IsHandled: Boolean;
    begin
        OnBeforeProcessOrder(SalesHeader, IsHandled);
        if IsHandled then
            exit;

        // default processing...
    end;
}
```

### Subscribing to an Event
```al
codeunit 50021 "My Event Subscriber"
{
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"My Event Publisher",
        'OnBeforeProcessOrder', '', false, false)]
    local procedure OnBeforeProcessOrder_Handler(
        var SalesHeader: Record "Sales Header";
        var IsHandled: Boolean)
    begin
        if SalesHeader."Custom Processing" then begin
            // do custom processing
            IsHandled := true;   // prevent default processing
        end;
    end;
}
```

---

## 12. Common Built-in Functions

```al
// Math
Round(3.14159, 0.01)            // 3.14
Abs(-5)                          // 5
Power(2, 10)                     // 1024
Sqrt(16.0)                       // 4.0
Maximum(10, 20)                  // 20
Minimum(10, 20)                  // 10

// Text
Format(Today())                  // date as text
Format(3.14, 0, '<Precision,2:2>') // '3.14'
StrSubstNo('Hello %1', 'World')  // 'Hello World'
SelectStr(2, 'A,B,C')           // 'B' (1-based)
ConvertStr('Hello', 'lo', 'LO') // 'HeLLO'

// System
CompanyName()                    // current company name
UserId()                         // current user ID
SID()                            // current user SID
CreateGuid()                     // new GUID
GlobalLanguage()                 // current language ID
WorkDate()                       // current work date (not Today)

// Commit control
Commit()                         // commit current transaction
```

---

## Common Syntax Mistakes

| Mistake | Correct Syntax |
|---|---|
| `if x = true then` | `if x then` |
| `if x = false then` | `if not x then` |
| `MyRec.Find()` (no parameter) | `MyRec.FindSet()` or `MyRec.FindFirst()` |
| `MyList[1]` for List type | `MyList.Get(1)` |
| Using `EXIT` instead of `exit` | AL keywords are case-insensitive but lowercase is convention |
| `:=` in field properties | `=` in property assignments, `:=` only in code |
| Missing `begin...end` with multi-line if | Always use `begin..end` for multi-line blocks |

---

## Further Reading

- [AL Language Reference — Methods](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/methods-auto/library)
- [AL Data Types Reference](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-al-simple-statements)
- [AL Collections (List, Dictionary)](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-dotnet-list)
- [JSON in AL](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-work-with-json-documents)
- [AL Events](https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-events-in-al)
