# Customer Email OTP Verification in Agentforce — Complete Setup Guide

End-to-end Salesforce setup guide to verify a customer's identity via a **6-digit One-Time Password (OTP)** sent to their email before allowing an **Agentforce Service Agent** to execute sensitive actions or reveal data (demonstrated on the `Currency Conversion Management` topic and tested on both Agentforce Builder and WhatsApp).

| Component | Value / Detail |
| :--- | :--- |
| **Agent Type** | Agentforce Service Agent (e.g., protecting `Currency Conversion Management` topic) |
| **Flows Created** | 2 Autolaunched Flows: `Send Verification Code` & `Verify Customer Code` |
| **Standard Flow Actions Used** | `Generate Verification Code`, `Send Email`, `Verify Customer Code` |
| **Agent Variables Mapped** | `authenticationKey` (Text), `isVerified` (Boolean) |
| **Channels Tested** | Agentforce Builder (Conversation Preview) & WhatsApp Messaging Channel |

---

## Quick Setup Checklist

1. Prepare / Open your **Agentforce Service Agent** (with the topic to protect)
2. Create Flow 1: **`Send Verification Code`** (Autolaunched Flow)
3. Create Flow 2: **`Verify Customer Code`** (Autolaunched Flow)
4. Create **Two Agent Actions** in **Agentforce Assets → Actions**
5. Create / Update the **Subagent** in **Agentforce Assets → Subagents** (Instructions, Actions & Variable Mapping)
6. Add the **Subagent to your Agent in New Agentforce Builder** & Activate
7. **Test End-to-End** in Agentforce Builder & WhatsApp (plus Troubleshooting)

---

## Document Index (Table of Contents)

| Step | Section | What You Will Complete |
| :--- | :--- | :--- |
| **Overview** | [Architecture & Verification Flow](#overview-architecture--verification-flow) | End-to-end OTP flow & why custom flows vs standard template |
| **Step 1** | [Prepare the Agentforce Service Agent](#step-1-prepare-the-agentforce-service-agent) | Select Service Agent & target topic to secure |
| **Step 2** | [Create Flow 1: `Send Verification Code`](#step-2-create-flow-1-send-verification-code) | Look up active User, generate 6-digit OTP & email it |
| **Step 3** | [Create Flow 2: `Verify Customer Code`](#step-3-create-flow-2-verify-customer-code) | Validate user-entered OTP with `authenticationKey` |
| **Step 4** | [Create Two Agent Actions in Agentforce Assets](#step-4-create-two-agent-actions-in-agentforce-assets) | Register Flow actions & filter sensitive fields from chat |
| **Step 5** | [Create / Update Subagent in Agentforce Assets](#step-5-create--update-subagent-in-agentforce-assets) | Set Classification, Scope, Instructions, Actions & Variables |
| **Step 6** | [Add Subagent to Agent in New Agentforce Builder](#step-6-add-subagent-to-agent-in-new-agentforce-builder) | Attach Subagent from Asset Library, verify mappings & Activate |
| **Step 7** | [Test End-to-End (Builder & WhatsApp)](#step-7-test-end-to-end-builder--whatsapp) | Verify invalid/valid OTP flows & cross-channel execution |
| **Ref** | [Reference: Best Practices & Troubleshooting](#reference-best-practices--troubleshooting) | Email deliverability (spam fix), security & common pitfalls |

---

## Overview: Architecture & Verification Flow

### 1. Why Custom Autolaunched Flows Instead of Salesforce's Standard Flow?
Salesforce's built-in customer verification flow looks up a `User` by username and falls back to searching `Contact` by email if no user is found. Building custom Autolaunched Flows lets you:
- Enforce verification **strictly against active Salesforce `User` records** (`IsActive = true` and `Username = {!username}`).
- Still leverage Salesforce's secure built-in actions (**`Generate Verification Code`** and **`Verify Customer Code`**).
- Control exact error/success messages returned to the customer.

### 2. End-to-End OTP Verification Architecture

```mermaid
flowchart TD
    Cust["Customer (Builder / WhatsApp / Experience Site)"] -->|"Asks: Convert 100 GBP to INR"| AI["Agentforce Service Agent (Currency Topic)"]
    AI -->|"Checks isVerified = false -> Asks Username"| Cust
    Cust -->|"Provides Username"| Flow1["Flow 1: Send Verification Code"]
    Flow1 -->|"Get User (IsActive = true)"| Dec1{"Active User Found?"}
    Dec1 -->|"No"| ErrUser["Return: Username not active / not found"]
    Dec1 -->|"Yes"| Gen["Action: Generate Verification Code"]
    Gen -->|"Outputs: authenticationKey + 6-digit OTP"| Email["Action: Send Email to User.Email"]
    Email -->|"Stores authenticationKey in Agent Variable"| Wait["Prompt Customer for OTP"]
    Cust -->|"Enters 6-digit OTP"| Flow2["Flow 2: Verify Customer Code"]
    Flow2 -->|"Passes authenticationKey + customerCode"| Verify["Action: Verify Customer Code"]
    Verify --> Dec2{"isVerified = true?"}
    Dec2 -->|"No"| Fail["Return failure message (max 3 attempts)"]
    Dec2 -->|"Yes"| Pass["Set isVerified = true & Execute Currency Conversion"]
```

### 3. Conversation Verification Sequence

```mermaid
sequenceDiagram
    autonumber
    participant Cust as Customer
    participant AI as Agentforce AI
    participant F1 as Flow 1 (Send Code)
    participant Mail as User Email Inbox
    participant F2 as Flow 2 (Verify Code)

    Cust->>AI: "Convert 100 GBP to INR"
    AI-->>Cust: "Please provide your username for verification."
    Cust->>AI: "<salesforce_username>"
    AI->>F1: Calls Send Verification Code (username)
    F1->>Mail: Sends 6-digit OTP ("Your Agent OTP")
    F1-->>AI: Returns authenticationKey (hidden) + verificationMessage
    AI-->>Cust: "We have sent a one-time password to your email..."
    Cust->>AI: Enters 6-digit OTP from email
    AI->>F2: Calls Verify Customer Code (authenticationKey, customerCode)
    F2-->>AI: Returns isVerified = true + messageAfterVerification
    AI-->>Cust: "Verification successful!" + "100 GBP = ..."
```

---

## Step 1: Prepare the Agentforce Service Agent

1. Go to **Setup → Agentforce Agents**.
2. Open your **Agentforce Service Agent** *(note: `Agentforce (Default)` is for internal employees; use `Agentforce Service Agent` for external/customer interactions)*.
3. Identify the topic to protect with OTP verification—for example, **`Currency Conversion Management`** (alongside other topics like `Book Management`, `Case Management`, or `Escalation`).

---

## Step 2: Create Flow 1: `Send Verification Code`

*(Autolaunched Flow that validates an active `User`, generates a 6-digit OTP, and emails it.)*

1. Go to **Setup → Flows → New Flow → Start from Scratch → Autolaunched Flow (No Trigger)** → **Create**.
2. **Create Input & Output Variables:**
   | Variable API Name | Data Type | Availability | Purpose |
   | :--- | :--- | :--- | :--- |
   | `username` | Text | **Available for input** | Username entered by the customer |
   | `authenticationKey` | Text | **Available for output** | Token passed later to `Verify Customer Code` |
   | `verificationCode` | Text | **Available for output** | Generated 6-digit OTP *(optional output; filtered from chat)* |
   | `verificationMessage` | Text | **Available for output** | User-facing status/error message |
3. **Add `Get Records` (`Get_User`):**
   - **Object:** `User`
   - **Condition Requirements:** All Conditions Are Met (`AND`):
     - `IsActive` Equals `{!$GlobalConstant.True}`
     - `Username` Equals `{!username}`
   - **How Many Records to Store:** `Only the first record` | **Automatically store all fields**.
4. **Add `Decision` (`User Exist`):**
   - **Outcome 1 (`Yes - Exist`):** `{!Get_User}` `Is Null` `{!$GlobalConstant.False}`
   - **Default Outcome (`User Not Exist`)**
5. **Configure `User Not Exist` Branch:**
   - Add **Assignment** (`User Does Not Exist Message`):
     - `{!verificationMessage}` Equals `"The username you provided does not belong to any active user. Please try again."`
6. **Configure `Yes - Exist` Branch:**
   - **Action 1 — `Generate Verification Code`:** Salesforce standard action (outputs `authenticationKey` and 6-digit `verificationCode`).
   - **Create Text Template (`emailBody`, Plain Text):**
     ```text
     Dear {!Get_User.FirstName},

     Your one-time OTP is {!Generate_Verification_Code.verificationCode}.
     Please do not share this code with anyone.

     Thank you,
     Salesforce
     ```
   - **Action 2 — `Send Email`:**
     - **Recipient Address List:** `{!Get_User.Email}`
     - **Subject:** `Your Agent OTP`
     - **Body:** `{!emailBody}` (Plain Text)
   - **Assignment (`Set Verification Code`):**
     - `{!verificationCode}` Equals `{!Generate_Verification_Code.verificationCode}`
     - `{!authenticationKey}` Equals `{!Generate_Verification_Code.authenticationKey}`
     - `{!verificationMessage}` Equals `"We have sent a one-time password to your email. Please check your inbox and enter the code to continue. If you don't see the email, be sure you check your spam or junk folder."`
7. **Save** as **`Send Verification Code`** and click **Activate**.

---

## Step 3: Create Flow 2: `Verify Customer Code`

*(Autolaunched Flow that checks whether the customer's 6-digit OTP matches the `authenticationKey`.)*

1. Go to **Setup → Flows → New Flow → Start from Scratch → Autolaunched Flow (No Trigger)** → **Create**.
2. **Create Input & Output Variables:**
   | Variable API Name | Data Type | Availability | Purpose |
   | :--- | :--- | :--- | :--- |
   | `authenticationKey` | Text | **Available for input** | Passed back by Agentforce from Flow 1 |
   | `customerCode` | Text | **Available for input** | 6-digit OTP entered by the customer |
   | `isVerified` | Boolean | **Available for output** | `true` if verified, `false` otherwise |
   | `messageAfterVerification` | Text | **Available for output** | Success or failure message shown to user |
3. **Add Standard Action — `Verify Customer Code`:**
   - **Authentication Key:** `{!authenticationKey}`
   - **Customer Code:** `{!customerCode}`
4. **Add `Decision` (`Customer Verified`):**
   - **Outcome 1 (`Yes`):** `{!Verify_Customer_Code.isVerified}` Equals `{!$GlobalConstant.True}`
   - **Default Outcome (`No`)**
5. **Configure `Yes` Branch (`Set Success` Assignment):**
   - `{!isVerified}` Equals `{!Verify_Customer_Code.isVerified}`
   - `{!messageAfterVerification}` Equals `"Your verification was successful. You can now proceed with the next steps."`
6. **Configure `No` Branch (`Set Failure` Assignment):**
   - `{!isVerified}` Equals `{!Verify_Customer_Code.isVerified}`
   - `{!messageAfterVerification}` Equals `"Your verification code was incorrect. Please check the code and try again. If you did not receive any verification code, you can request a new one."`
7. **Save** as **`Verify Customer Code`** and click **Activate**.

---

## Step 4: Create Two Agent Actions in Agentforce Assets

Go to **Setup → Agentforce Assets → Actions → New Agent Action**, set **Reference Action Type = `Flow`**, and configure both actions carefully.

### 4.1 Action 1: `Send Verification Code`
- **Reference Action:** `Send Verification Code` | **Show loading text:** `false`
- **Agent Action Instructions:** *"This agent is sending a generated verification code to the user's email address."*

| Parameter | Direction | Settings | Instructions |
| :--- | :--- | :--- | :--- |
| `username` | Input | **Require input = true**, **Collect data from user = true** | *"Pass the username given by the user."* |
| `authenticationKey` | Output | **Filter from agent action = true** *(hide from chat)* | *"Stores the authentication key that is used to generate the verification code."* |
| `verificationCode` | Output | **Filter from agent action = true** *(hide from chat)* | *"Stores the generated verification code."* |
| `verificationMessage` | Output | **Show in conversation** (`Filter = false`) | *"Stores a generic message that will be displayed to the user."* |

### 4.2 Action 2: `Verify Customer Code`
- **Reference Action:** `Verify Customer Code` | **Show loading text:** `false`
- **Agent Action Instructions:** *"Verifies whether the verification code entered by the user matches the code sent to their email address."*

| Parameter | Direction | Settings | Instructions |
| :--- | :--- | :--- | :--- |
| `authenticationKey` | Input | **Require input = true** | *"Stores the authentication key that is used to generate the verification code."* |
| `customerCode` | Input | **Require input = true**, **Collect data from user = true** | *"Pass the customer code given by the user."* |
| `isVerified` | Output | **Filter from agent action = true** *(hide from chat)* | *"Stores a boolean value that indicates whether the customer code is verified or not."* |
| `messageAfterVerification` | Output | **Show in conversation** (`Filter = false`) | *"Show the verification message to the user interface."* |

---

## Step 5: Create / Update Subagent in Agentforce Assets

In the **New Agentforce Builder** workflow, build and configure your reusable Subagent in **Agentforce Assets** first, then add it to your Agent:

1. Go to **Setup → Agentforce Assets → Subagents** *(or open your existing Subagent, e.g., `Currency Conversion Management` / `Currency_Converter_Agent`)*.
2. Configure the Subagent metadata:
   - **Name / API Name:** e.g., `Currency Converter Agent` (`Currency_Converter_Agent`) or `Currency Conversion Management`
   - **Classification Description:** Clear summary of when this Subagent should handle currency conversion + OTP verification.
   - **Scope:** Strictly verify the customer via email OTP before converting currencies using the Currency Converter action.
3. Add these **Security & Verification Instructions** to the Subagent:

```text
1. Never process any request for accessing or updating sensitive data or performing protected actions without verifying the customer first if isVerified is false. Maintain security in all interactions.

2. Ask the customer to enter their username if it has not been provided yet.

3. Use the "Send Verification Code" action to initiate the verification process, passing the username provided by the customer as input.

4. Never reveal the verification code, authentication key, email address, or internal user details to the customer during the authentication process. Keep these confidential at all times.

5. Once the customer enters the verification code, invoke "Verify Customer Code" with the stored authenticationKey and customerCode.
   - If verification succeeds, show messageAfterVerification and proceed immediately with the customer's original request (e.g., currency conversion).
   - If verification fails, show messageAfterVerification. If the customer enters the wrong code 3 times, ask them to re-enter their username to trigger "Send Verification Code" again so they cannot bypass verification.

6. After the user is verified in a conversation session, switching to a different user is not allowed under any circumstances without re-verifying.

7. When a verified user requests a currency conversion, collect Amount, source currency, and target currency (if not already provided) and invoke the Currency Converter action.
```

4. **Attach Actions to the Subagent:** Add **`Send Verification Code`**, **`Verify Customer Code`**, and your domain action (e.g., `Currency Converter`) from **Agentforce Assets → Actions**.
5. **Map Input & Output Context Variables** inside the Subagent's actions so `authenticationKey` and `isVerified` persist across turns:
   - **`Send Verification Code`**:
     - `username` (Input): **Unmapped** *(collected directly from customer)*
     - `authenticationKey` (Output): Map to context variable **`authenticationKey`** *(click **New** to create if needed)*
     - `verificationCode` & `verificationMessage`: **Unmapped**
   - **`Verify Customer Code`**:
     - `authenticationKey` (Input): Map to **`authenticationKey`** *(passes stored key from Flow 1)*
     - `customerCode` (Input): **Unmapped** *(collected directly from customer)*
     - `isVerified` (Output): Map to **`isVerified`** *(create Boolean variable if needed)*
     - `messageAfterVerification` (Output): **Unmapped** *(displays to customer)*
6. **Save** the Subagent in **Agentforce Assets**.

---

## Step 6: Add Subagent to Agent in New Agentforce Builder

1. Go to **Setup → Agentforce Agents** → select your **Agentforce Service Agent** → click **Open in Builder**.
2. **Deactivate** the Agent if it is currently active *(and refresh the browser if newly created Assets do not appear yet)*.
3. In the **New Agentforce Builder** canvas, go to **Subagents / Topics → Add from Asset Library (Agentforce Assets)**.
4. Select your updated Subagent (e.g., `Currency_Converter_Agent` / `Currency Conversion Management`) and click **Finish**.
5. Verify that `authenticationKey` and `isVerified` context variables are linked cleanly across both actions.
6. Click **Activate** to make the updated Service Agent live.

---

## Step 7: Test End-to-End (Builder & WhatsApp)

### 7.1 Test in Agentforce Builder (Conversation Preview)
1. **Trigger Protected Action:** Send `"Could you please convert 100 GBP to INR?"`
   - *Expected:* Agent asks for your **username** instead of converting immediately.
2. **Provide Active Username:** Enter a valid active Salesforce `Username`.
   - *Expected:* Agent sends the 6-digit OTP to that user's email and replies: *"We have sent a one-time password to your email..."*
   - *Trace Check:* In the middle Agentforce reasoning panel, verify `authenticationKey` is stored and hidden from the chat response.
3. **Test Invalid OTP:** Enter a wrong 6-digit number (e.g., `111111`).
   - *Expected:* Agent replies with the incorrect-code failure message (`isVerified = false`).
4. **Test Valid OTP:** Check your email *(also check **Spam/Junk** in dev orgs)* and enter the exact 6-digit OTP.
   - *Expected:* Agent confirms verification (`isVerified = true`) and executes/returns the `100 GBP to INR` conversion.

### 7.2 Test on WhatsApp (External Messaging Channel)
1. Send `"Hello"` → reply **`Start`** → reply **`Confirm`** to opt in on the Messaging Channel.
2. Send `"Could you please convert 55 USD to GBP?"`.
3. Provide your active Salesforce **username** when prompted.
4. Check your email for the 6-digit OTP and reply with the code in WhatsApp.
5. *Expected:* Agent confirms verification and **automatically fulfills your original `55 USD to GBP` request** without needing to re-ask.

---

## Reference: Best Practices & Troubleshooting

> [!TIP]
> **Security Best Practice:** Always check **Filter from agent action** on `authenticationKey`, `verificationCode`, and `isVerified`. Even better, in production you do not need to return `verificationCode` as an output variable from Flow 1 at all—`authenticationKey` + `Verify Customer Code` is sufficient to validate the OTP server-side without exposing the code to the LLM context.

| Symptom | Root Cause | Resolution |
| :--- | :--- | :--- |
| OTP email lands in **Spam / Junk** folder | Default Salesforce no-reply sender without Org-Wide Email / SPF / DKIM | Configure a verified **Org-Wide Email Address**, set up **DKIM/SPF** for your domain, and use an HTML Email Template |
| Newly created Agent Actions do not appear in Topic | Agentforce Builder cache is stale or Agent is still Active | **Refresh** the browser tab, **Deactivate** the agent, then open **Add from Asset Library** |
| `Verify Customer Code` always fails | `authenticationKey` was not mapped between Flow 1 output and Flow 2 input | Map `authenticationKey` output (Action 1) and input (Action 2) to the same agent context variable (Step 6) |
| Agent reveals OTP or email address in chat | Output parameters not filtered from conversation | Enable **Filter from agent action** on `verificationCode`, `authenticationKey`, and `isVerified` (Step 4) |
| Active user lookup fails for valid user | User entered email or First/Last name instead of Salesforce `Username`, or user is inactive | Confirm `User.IsActive = true` and enter the exact `User.Username` (or update `Get_User` filter to match `Email` if desired) |
