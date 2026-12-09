# Real-Time Currency Converter for Agentforce — Complete Setup Guide

End-to-end implementation guide for building a real-time **Currency Converter** in Salesforce **Agentforce** using **ExchangeRate-API v6** and synchronous **`@InvocableMethod(callout=true)`** Apex.

| Component | Value / Detail |
| :--- | :--- |
| **Agent Type** | Agentforce Service Agent (Subagent: `Currency_Converter_Agent`) |
| **External API** | ExchangeRate-API v6 (`https://app.exchangerate-api.com/dashboard`) |
| **Apex Pattern** | Synchronous `@InvocableMethod(callout=true)` — `CYN_CurrencyRateService.cls` |
| **Security** | Remote Site Settings (Dev) / Named Credential (Production) + Agent User Permission Set |

---

## Quick Setup Checklist

1. Create an Agentforce Service Agent
2. Sign Up with Exchange Rate API (`https://app.exchangerate-api.com/dashboard`)
3. Test the Exchange Rate API with Postman
4. Create an Apex Class (Callout to External API)
5. Add Remote Site Settings *(or Named Credential for Production)*
6. Create an Agent Action (Apex)
7. Assign the Apex Class Permission to Agentforce User
8. Modify the Agent to add the Topic, Instructions & Agent Actions (Apex)
9. Test the Real-Time Currency Conversion

---

## Document Index (Table of Contents)

| Step | Section | What You Will Complete |
| :--- | :--- | :--- |
| **Step 1** | [Create an Agentforce Service Agent](#step-1-create-an-agentforce-service-agent) | Enable Agentforce & create the Service Agent shell |
| **Step 2** | [Sign Up with Exchange Rate API](#step-2-sign-up-with-exchange-rate-api) | Get API key & pair endpoint from dashboard |
| **Step 3** | [Test the Exchange Rate API with Postman](#step-3-test-the-exchange-rate-api-with-postman) | Verify `GET` request & JSON payload before coding |
| **Step 4** | [Create an Apex Class (Callout to External API)](#step-4-create-an-apex-class-callout-to-external-api) | Synchronous `@InvocableMethod` + Unit Test + CLI Deploy |
| **Step 5** | [Add Remote Site Settings](#step-5-add-remote-site-settings) | Authorize `https://v6.exchangerate-api.com` |
| **Step 6** | [Create an Agent Action (Apex)](#step-6-create-an-agent-action-apex) | Register `Currency Converter` invocable action |
| **Step 7** | [Assign the Apex Class Permission to Agentforce User](#step-7-assign-the-apex-class-permission-to-agentforce-user) | Grant `CYN_CurrencyRateService` access to Agent User |
| **Step 8** | [Modify the Agent: Topic, Instructions & Action](#step-8-modify-the-agent-to-add-topic-instructions--action) | Configure `Currency_Converter_Agent` & routing |
| **Step 9** | [Test the Real-Time Currency Conversion](#step-9-test-the-real-time-currency-conversion) | Anonymous Apex, Unit Tests & Conversation Preview |
| **Ref** | [Reference: Best Practices & Troubleshooting](#reference-best-practices--troubleshooting) | Why Sync vs Async & common error fixes |

---

## Step 1: Create an Agentforce Service Agent

1. **Enable Einstein:** In Salesforce **Setup**, search for **Einstein Generative AI → Einstein Setup** and turn **Einstein ON**.
2. **Enable Agentforce:** Search for **Agentforce Agents** (or **Agents**) in Setup and enable Agentforce.
3. **Create Agent:** Click **New Agent** → select **Agentforce Service Agent** → click **Next**.
4. **Configure Agent:** Enter Name/API Name, Role, Company, and select an **Agent User** (e.g., `EinsteinServiceAgent` or a dedicated integration user), then click **Create**.

> **Best Practice Note:** Use a dedicated Agentforce Service Agent User with a dedicated Permission Set so you control exact Apex, object, and callout permissions without over-exposing admin privileges.

---

## Step 2: Sign Up with Exchange Rate API

1. Open [https://app.exchangerate-api.com/dashboard](https://app.exchangerate-api.com/dashboard) and sign up (or log in).
2. Copy your **API Key** from the dashboard.
3. Note the **Pair Conversion** endpoint format:
   ```text
   GET https://v6.exchangerate-api.com/v6/<YOUR_API_KEY>/pair/<FROM_CURRENCY>/<TO_CURRENCY>/<AMOUNT>
   ```

> **Security Note:** Never commit real API keys to Git repositories. Use `<YOUR_API_KEY>` in docs/samples and store production secrets in **Custom Metadata**, **Protected Custom Settings**, or **External Credentials**.

---

## Step 3: Test the Exchange Rate API with Postman

Validate the external API response in Postman before writing Apex so you know the exact JSON schema and status codes.

1. Open Postman → **New → HTTP Request**.
2. Set Method = `GET` and URL:
   ```text
   https://v6.exchangerate-api.com/v6/<YOUR_API_KEY>/pair/USD/INR/100
   ```
3. Click **Send** and verify `200 OK` with JSON like:
   ```json
   {
     "result": "success",
     "base_code": "USD",
     "target_code": "INR",
     "conversion_rate": 84.5025,
     "conversion_result": 8450.25
   }
   ```

> **Key Field Mapping Note:** `"result"` is a **`String`** (`"success"`), not a `Decimal`, and `"conversion_result"` is a **`Decimal`**. Matching these exact types in Apex prevents `JSONException` and compile errors.

---

## Step 4: Create an Apex Class (Callout to External API)

> **Why Synchronous Apex (`@InvocableMethod(callout=true)`) Instead of Async (`@future` / `Queueable`)?**
> Agentforce waits synchronously for the action's `List<Response>` in the same chat turn. Async Apex runs later in a background transaction (`@future` returns `void`; `Queueable`/`Batch` return only a Job ID) and cannot reply in real time.

### 4.1 Apex Service Class (`CYN_CurrencyRateService.cls`)

Create `force-app/main/default/classes/CYN_CurrencyRateService.cls`:

```apex
public with sharing class CYN_CurrencyRateService {

    public CYN_CurrencyRateService() {
    }

    public class ConversionResponse {
        public String result;
        public Decimal conversion_result;
    }

    public class CurrencyConverterRequest {
        @InvocableVariable(required=true description='Source currency 3-letter ISO code (e.g., USD)')
        public String fromCurrency;

        @InvocableVariable(required=true description='Target currency 3-letter ISO code (e.g., INR)')
        public String tocurrency;

        @InvocableVariable(required=true description='Amount to convert')
        public Decimal Amount;
    }

    public class CurrencyResponse {
        @InvocableVariable(description='Converted Amount')
        public Decimal convertedAmount;

        @InvocableVariable(description='Error message if conversion fails')
        public String errorMessage;
    }

    @InvocableMethod(
        callout=true
        label='Currency Converter'
        description='Converts currency from one currency to another currency'
    )
    public static List<CurrencyResponse> getcurrencyconvertedAmount(List<CurrencyConverterRequest> req) {
        List<CurrencyResponse> results = new List<CurrencyResponse>();
        if (req == null || req.isEmpty()) {
            return results;
        }

        // Replace <YOUR_API_KEY> with your key (or load from Custom Metadata / Named Credential)
        String apiKey = '<YOUR_API_KEY>';

        for (CurrencyConverterRequest item : req) {
            CurrencyResponse res = new CurrencyResponse();

            if (item == null || String.isBlank(item.fromCurrency) || String.isBlank(item.tocurrency) || item.Amount == null || item.Amount <= 0) {
                res.errorMessage = 'Invalid input: fromCurrency, tocurrency, and a positive Amount are required.';
                results.add(res);
                continue;
            }

            String fromCode = EncodingUtil.urlEncode(item.fromCurrency.trim().toUpperCase(), 'UTF-8');
            String toCode   = EncodingUtil.urlEncode(item.tocurrency.trim().toUpperCase(), 'UTF-8');
            String endPoint = 'https://v6.exchangerate-api.com/v6/' + apiKey + '/pair/' + fromCode + '/' + toCode + '/' + item.Amount;

            Http htp = new Http();
            HttpRequest request = new HttpRequest();
            request.setEndpoint(endPoint);
            request.setMethod('GET');
            request.setTimeout(10000);

            try {
                HttpResponse response = htp.send(request);
                if (response.getStatusCode() == 200) {
                    ConversionResponse conres = (ConversionResponse) JSON.deserialize(
                        response.getBody(),
                        ConversionResponse.class
                    );
                    if (conres != null && conres.result == 'success') {
                        res.convertedAmount = conres.conversion_result;
                    } else {
                        res.errorMessage = 'ExchangeRate API returned error: ' + response.getBody();
                    }
                } else {
                    res.errorMessage = 'HTTP ' + response.getStatusCode() + ': ' + response.getStatus();
                }
            } catch (Exception e) {
                res.errorMessage = e.getMessage();
                System.debug(LoggingLevel.ERROR, 'Currency callout error: ' + e.getMessage());
            }

            results.add(res);
        }
        return results;
    }
}
```

### 4.2 Apex Unit Test Class (`CYN_CurrencyRateServiceTest.cls`)

Create `force-app/main/default/classes/CYN_CurrencyRateServiceTest.cls`:

```apex
@IsTest
private class CYN_CurrencyRateServiceTest {

    private class MockSuccessCallout implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"result":"success","conversion_result":8450.25}');
            return res;
        }
    }

    private class MockErrorCallout implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(403);
            res.setStatus('Forbidden');
            res.setBody('{"result":"error","error-type":"invalid-key"}');
            return res;
        }
    }

    @IsTest
    static void testCurrencyConversionSuccess() {
        Test.setMock(HttpCalloutMock.class, new MockSuccessCallout());
        CYN_CurrencyRateService.CurrencyConverterRequest req = new CYN_CurrencyRateService.CurrencyConverterRequest();
        req.fromCurrency = 'USD';
        req.tocurrency = 'INR';
        req.Amount = 100;

        Test.startTest();
        List<CYN_CurrencyRateService.CurrencyResponse> responses =
            CYN_CurrencyRateService.getcurrencyconvertedAmount(
                new List<CYN_CurrencyRateService.CurrencyConverterRequest>{ req }
            );
        Test.stopTest();

        System.assertEquals(1, responses.size());
        System.assertEquals(8450.25, responses[0].convertedAmount);
        System.assertEquals(null, responses[0].errorMessage);
    }

    @IsTest
    static void testCurrencyConversionHttpError() {
        Test.setMock(HttpCalloutMock.class, new MockErrorCallout());
        CYN_CurrencyRateService.CurrencyConverterRequest req = new CYN_CurrencyRateService.CurrencyConverterRequest();
        req.fromCurrency = 'USD';
        req.tocurrency = 'INR';
        req.Amount = 100;

        Test.startTest();
        List<CYN_CurrencyRateService.CurrencyResponse> responses =
            CYN_CurrencyRateService.getcurrencyconvertedAmount(
                new List<CYN_CurrencyRateService.CurrencyConverterRequest>{ req }
            );
        Test.stopTest();

        System.assertEquals(1, responses.size());
        System.assertEquals(null, responses[0].convertedAmount);
        System.assert(responses[0].errorMessage.contains('HTTP 403'));
    }
}
```

Deploy via Salesforce CLI:
```powershell
sf project deploy start --source-dir force-app/main/default/classes
```

---

## Step 5: Add Remote Site Settings

Salesforce blocks outbound Apex HTTP callouts to any domain not explicitly authorized.

1. Go to **Setup → Remote Site Settings → New Remote Site**.
2. Set:
   - **Remote Site Name:** `ExchangeRate_API`
   - **Remote Site URL:** `https://v6.exchangerate-api.com`
   - **Active:** Checked (`true`)
3. Click **Save**.

> **Production Tip:** In production orgs, configure an **External Credential + Named Credential** (`callout:ExchangeRate_API/...`) instead of Remote Site Settings so authentication and endpoint URLs are managed declaratively outside code.

---

## Step 6: Create an Agent Action (Apex)

1. Go to **Setup → Agentforce Assets → Actions → New Agent Action**.
2. Set **Reference Action Type = `Apex`**.
3. Select **Reference Action = `Currency Converter` (`CYN_CurrencyRateService`)**.
4. Verify **Inputs** (`fromCurrency`, `tocurrency`, `Amount`: Required & Collect data from user) and **Outputs** (`convertedAmount`, `errorMessage`: Show in conversation / Return to agent).
5. Click **Finish / Save**.

---

## Step 7: Assign the Apex Class Permission to Agentforce User

1. In **Setup → Agentforce Agents**, open your Service Agent and check the assigned **Agent User** (e.g., `EinsteinServiceAgent`).
2. Go to **Setup → Users** → click that Agent User → open its assigned **Permission Set** (or create a custom Permission Set assigned to that user).
3. Open **Apex Class Access** → **Edit** → add `CYN_CurrencyRateService` → **Save**.
4. *(If using Named Credentials)* Open **External Credential Principal Access** and add your `ExchangeRate_API` principal.

---

## Step 8: Modify the Agent to Add Topic, Instructions & Action

1. Open your Service Agent in **Agentforce Builder** (**Open in Builder**).
2. **Deactivate** the agent if it is active so Topics can be edited.
3. Create a **Topic / Subagent** with these settings, attach the `Currency_Converter` action under **This Topic's Actions**, and **Activate** the agent:

| Field | Value (Copy & Paste) |
| :--- | :--- |
| **Name** | `Currency Converter Agent` |
| **API Name** | `Currency_Converter_Agent` |
| **Classification Description** | `Handles user requests to convert a monetary amount from one currency to another using live exchange rates. Use this subagent whenever the user asks to convert currencies, check how much an amount is worth in another currency, or asks for a currency exchange calculation.` |
| **Scope** | `Your job is strictly to convert monetary amounts between valid ISO 4217 currencies using the Currency Converter action and return the converted value clearly to the user. Do not perform unrelated tasks, offer financial/investment advice, or guess exchange rates manually.` |

**Instructions:**
```text
1. Identify the required inputs from the user's message:
   - Source currency (fromCurrency)
   - Target currency (tocurrency)
   - Amount to convert (Amount)

2. Always normalize currency names or symbols into uppercase 3-letter ISO 4217 currency codes before calling the action (e.g., "dollars" or "$" -> USD, "rupees" or "₹" -> INR, "euros" or "€" -> EUR, "pounds" or "£" -> GBP). If a currency name or symbol is ambiguous (such as "$" without specifying USD, CAD, or AUD), ask the user to clarify first.

3. If any required input is missing or Amount <= 0, politely ask the user for the missing or valid information before calling the action.

4. Once all three valid inputs are available, always invoke the "Currency Converter" Apex action. Never estimate or calculate exchange rates from memory.

5. Present the result clearly using both currencies and amounts (for example: "100 USD = 8,450.25 INR").

6. If errorMessage is returned or convertedAmount is empty/null, inform the user clearly, ask them to verify the currency codes, and suggest trying again shortly.
```

---

## Step 9: Test the Real-Time Currency Conversion

### 9.1 Live Callout Test via Anonymous Apex (`sf` CLI)
```powershell
@'
CYN_CurrencyRateService.CurrencyConverterRequest req = new CYN_CurrencyRateService.CurrencyConverterRequest();
req.fromCurrency = 'USD';
req.tocurrency = 'INR';
req.Amount = 100;

List<CYN_CurrencyRateService.CurrencyResponse> res =
    CYN_CurrencyRateService.getcurrencyconvertedAmount(
        new List<CYN_CurrencyRateService.CurrencyConverterRequest>{ req }
    );
System.debug('RES=' + JSON.serialize(res));
'@ | sf apex run
```

### 9.2 Run Unit Tests (`sf` CLI)
```powershell
sf apex run test --tests CYN_CurrencyRateServiceTest --result-format human --wait 10
```

### 9.3 Agentforce Builder → Conversation Preview
- `"Convert 100 USD to INR"` → verifies live API callout & exact converted amount.
- `"How much is 250 euros in pounds?"` → verifies ISO normalization (`EUR` → `GBP`).
- `"Convert 50"` → verifies clarification prompt for missing currencies.

---

## Reference: Best Practices & Troubleshooting

| Symptom | Root Cause | Resolution |
| :--- | :--- | :--- |
| `convertedAmount` is `null` with no error | Empty `catch` block hid `CalloutException` or non-200 HTTP response | Add `errorMessage` output, inspect `sf apex run` log, verify **Remote Site Settings** |
| `CalloutException: Unauthorized endpoint` | `https://v6.exchangerate-api.com` missing from Remote Site Settings | Add Remote Site Setting (Step 5) or use a Named Credential |
| `CalloutException: Uncommitted work pending` | DML ran before HTTP callout in the same transaction | Ensure zero `insert`/`update`/`delete` statements execute before `htp.send(request)` |
| Result count mismatch runtime error | Returned `List` size != input `req.size()` | Always add one `CurrencyResponse` object per item in `req` |
| Agent lacks access to action | Agent User Permission Set missing `CYN_CurrencyRateService` | Add `CYN_CurrencyRateService` under **Apex Class Access** (Step 7) |
