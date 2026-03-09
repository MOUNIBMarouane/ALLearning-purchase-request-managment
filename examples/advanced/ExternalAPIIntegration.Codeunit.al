// ─────────────────────────────────────────────────────
// EXAMPLE: External REST API Integration
// DIFFICULTY: Advanced
// CONCEPT: HTTP client, JSON handling, error logging, retry
// BC VERSION: BC20+
// PLATFORM: SaaS (uses IsolatedStorage for credentials)
// ─────────────────────────────────────────────────────
//
// EXPLANATION:
// This example shows a production-grade pattern for calling
// external REST APIs from Business Central:
// - Credentials stored securely in IsolatedStorage
// - JSON request/response handling
// - Error handling with structured logging
// - Retry logic for transient failures
// - Event hooks for extensibility
//
// REAL-WORLD USE CASE:
// Sync Business Central customers to a CRM system (e.g., HubSpot,
// Salesforce, or a custom CRM) whenever a customer is created
// or modified in BC.
// ─────────────────────────────────────────────────────

codeunit 50050 "CRM API Client"
{
    // ─── PUBLIC API ──────────────────────────────────

    /// <summary>
    /// Create or update a customer in the external CRM.
    /// Returns the CRM contact ID.
    /// </summary>
    procedure UpsertContact(Customer: Record Customer): Text
    var
        Payload: Text;
        Response: Text;
        CRMContactId: Text;
    begin
        Payload := BuildCustomerPayload(Customer);
        CRMContactId := GetExistingContactId(Customer."No.");

        if CRMContactId <> '' then
            UpdateContact(CRMContactId, Payload)
        else
            CRMContactId := CreateContact(Payload);

        exit(CRMContactId);
    end;

    /// <summary>
    /// Sync all customers modified since a given date.
    /// </summary>
    procedure SyncCustomersSince(FromDate: Date)
    var
        Customer: Record Customer;
        SyncLog: Record "CRM Sync Log";
        ContactId: Text;
        SyncCount: Integer;
    begin
        Customer.SetFilter("Last Date Modified", '>=%1', FromDate);
        Customer.SetRange(Blocked, Customer.Blocked::" ");
        Customer.SetLoadFields("No.", Name, "E-Mail", "Phone No.", City, "Country/Region Code");

        if not Customer.FindSet() then begin
            Message('No customers to sync since %1.', FromDate);
            exit;
        end;

        repeat
            if TryUpsertWithLog(Customer, ContactId) then begin
                SyncCount += 1;
                LogSuccess(Customer."No.", ContactId);
            end else
                LogError(Customer."No.", GetLastErrorText());
        until Customer.Next() = 0;

        Message('CRM sync complete. %1 customers synced.', SyncCount);
    end;

    // ─── HTTP OPERATIONS ─────────────────────────────

    local procedure CreateContact(Payload: Text): Text
    var
        Response: Text;
        JsonResponse: JsonObject;
        Token: JsonToken;
        ContactId: Text;
    begin
        Response := SendRequest('POST', '/contacts', Payload);

        // Parse the returned ID
        JsonResponse.ReadFrom(Response);
        JsonResponse.Get('id', Token);
        ContactId := Token.AsValue().AsText();
        exit(ContactId);
    end;

    local procedure UpdateContact(ContactId: Text; Payload: Text)
    begin
        SendRequest('PATCH', '/contacts/' + ContactId, Payload);
    end;

    local procedure GetExistingContactId(CustomerNo: Code[20]): Text
    var
        SyncLog: Record "CRM Sync Log";
    begin
        SyncLog.SetRange("BC Customer No.", CustomerNo);
        if SyncLog.FindFirst() then
            exit(SyncLog."CRM Contact Id");
        exit('');
    end;

    local procedure SendRequest(Method: Text; Endpoint: Text; Body: Text): Text
    var
        Client: HttpClient;
        Request: HttpRequestMessage;
        Response: HttpResponseMessage;
        Content: HttpContent;
        Headers: HttpHeaders;
        ResponseText: Text;
        BaseUrl: Text;
        ApiKey: Text;
        RetryCount: Integer;
        MaxRetries: Integer;
    begin
        MaxRetries := 3;
        BaseUrl := GetSetting('CRM_BASE_URL');
        ApiKey := GetSetting('CRM_API_KEY');

        if not BaseUrl.StartsWith('https://') then
            Error('CRM Base URL must use HTTPS. Current value: %1', BaseUrl);

        // Build request
        if Body <> '' then begin
            Content.WriteFrom(Body);
            Content.GetHeaders(Headers);
            Headers.Remove('Content-Type');
            Headers.Add('Content-Type', 'application/json');
            Request.Content(Content);
        end;

        Request.Method(Method);
        Request.SetRequestUri(BaseUrl + Endpoint);
        Request.GetHeaders(Headers);
        Headers.Add('Authorization', 'Bearer ' + ApiKey);
        Headers.Add('Accept', 'application/json');

        // Send with retry
        repeat
            RetryCount += 1;
            if Client.Send(Request, Response) then begin
                if Response.IsSuccessStatusCode() then begin
                    Response.Content().ReadAs(ResponseText);
                    exit(ResponseText);
                end;

                // Retry on server errors (5xx) but not client errors (4xx)
                if (Response.HttpStatusCode() >= 400) and
                   (Response.HttpStatusCode() < 500) then
                    Error('CRM API client error: %1 %2 — Endpoint: %3',
                        Response.HttpStatusCode(),
                        Response.ReasonPhrase(),
                        Endpoint);

                // 5xx — retry
                if RetryCount < MaxRetries then
                    Sleep(1000 * RetryCount)   // exponential-ish backoff
                else
                    Error('CRM API server error after %1 retries: %2 %3',
                        MaxRetries,
                        Response.HttpStatusCode(),
                        Response.ReasonPhrase());
            end else
                Error('CRM API connection failed. Check network and URL: %1', BaseUrl + Endpoint);

        until RetryCount >= MaxRetries;
    end;

    // ─── JSON BUILDING ───────────────────────────────

    local procedure BuildCustomerPayload(Customer: Record Customer): Text
    var
        Payload: JsonObject;
        Properties: JsonObject;
        Result: Text;
    begin
        // Build the contact properties object
        Properties.Add('firstname', Customer.Name);
        Properties.Add('email', Customer."E-Mail");
        Properties.Add('phone', Customer."Phone No.");
        Properties.Add('city', Customer.City);
        Properties.Add('country', Customer."Country/Region Code");
        Properties.Add('bc_customer_no', Customer."No.");   // custom field in CRM

        // Wrap in HubSpot-style envelope
        Payload.Add('properties', Properties);
        Payload.WriteTo(Result);
        exit(Result);
    end;

    // ─── CREDENTIAL MANAGEMENT ───────────────────────

    procedure SaveSetting(KeyName: Text; Value: Text)
    begin
        if IsolatedStorage.Contains(KeyName, DataScope::Company) then
            IsolatedStorage.Delete(KeyName, DataScope::Company);
        IsolatedStorage.Set(KeyName, Value, DataScope::Company);
    end;

    local procedure GetSetting(KeyName: Text): Text
    var
        Value: Text;
    begin
        if not IsolatedStorage.Get(KeyName, DataScope::Company, Value) then
            Error('CRM setting "%1" is not configured. Open CRM Integration Setup to configure it.', KeyName);
        exit(Value);
    end;

    // ─── LOGGING ─────────────────────────────────────

    local procedure LogSuccess(CustomerNo: Code[20]; CRMContactId: Text)
    var
        SyncLog: Record "CRM Sync Log";
    begin
        // Upsert the sync log entry
        if not SyncLog.Get(CustomerNo) then begin
            SyncLog.Init();
            SyncLog."BC Customer No." := CustomerNo;
            SyncLog.Insert();
        end;
        SyncLog."CRM Contact Id" := CopyStr(CRMContactId, 1, MaxStrLen(SyncLog."CRM Contact Id"));
        SyncLog."Last Sync DateTime" := CurrentDateTime();
        SyncLog."Last Error" := '';
        SyncLog.Modify();
    end;

    local procedure LogError(CustomerNo: Code[20]; ErrorText: Text)
    var
        SyncLog: Record "CRM Sync Log";
    begin
        if not SyncLog.Get(CustomerNo) then begin
            SyncLog.Init();
            SyncLog."BC Customer No." := CustomerNo;
            SyncLog.Insert();
        end;
        SyncLog."Last Error" := CopyStr(ErrorText, 1, MaxStrLen(SyncLog."Last Error"));
        SyncLog."Last Sync DateTime" := CurrentDateTime();
        SyncLog.Modify();
    end;

    [TryFunction]
    local procedure TryUpsertWithLog(Customer: Record Customer; var ContactId: Text): Boolean
    begin
        ContactId := UpsertContact(Customer);
    end;
}
