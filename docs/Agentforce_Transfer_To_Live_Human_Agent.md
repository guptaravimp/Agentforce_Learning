# Agentforce AI Agent to Live Human Agent Transfer — Complete Setup Guide

End-to-end Salesforce setup guide to escalate and transfer a live customer conversation from an **Agentforce Service Agent** to a **Live Human Agent** in **Service Console** using **Enhanced Omni-Channel** and **Inbound / Outbound Omni-Channel Flows**.

| Component | Value / Detail |
| :--- | :--- |
| **Agent Type** | Agentforce Service Agent (e.g., with `Case Management` + standard `Escalation` topic) |
| **Channel** | Messaging (`MessagingSession`) via Experience Site / Web / Messaging |
| **Inbound Flow** | Omni-Channel Flow: Customer → Agentforce Service Agent (with Fallback Queue) |
| **Outbound Flow** | Omni-Channel Flow: Agentforce Service Agent → Messaging Queue (Live Human Agent) |
| **Agent Console** | Service Console with Omni-Channel Utility & Presence Statuses |

---

## Quick Setup Checklist

1. Create an Agentforce Service Agent
2. Enable Enhanced Omni-Channel
3. Create Routing Configuration & Fallback Messaging Queue
4. Create Inbound Omni-Channel Flow *(Customer → AI Agent)*
5. Create Presence Statuses & Assign via Permission Set
6. Grant **Service Cloud User** Permission to Live Agent User
7. Add Omni-Channel Utility to Service Console
8. Create Outbound Omni-Channel Flow *(AI Agent → Live Human Agent)*
9. Connect Outbound Omni-Channel Flow to the Service Agent
10. Add Standard **`Escalation`** Topic to the Service Agent
11. Test End-to-End on Experience Site & Service Console

---

## Document Index (Table of Contents)

| Step | Section | What You Will Complete |
| :--- | :--- | :--- |
| **Overview** | [Architecture & Inbound vs Outbound Flow](#overview-architecture--inbound-vs-outbound-flow) | How escalation routing works end to end |
| **Step 1** | [Create an Agentforce Service Agent](#step-1-create-an-agentforce-service-agent) | Base Service Agent with domain topics (e.g., Case Management) |
| **Step 2** | [Enable Enhanced Omni-Channel](#step-2-enable-enhanced-omni-channel) | Enable Enhanced Omni-Channel Routing & auto-login |
| **Step 3** | [Create Routing Configuration & Fallback Queue](#step-3-create-routing-configuration--fallback-queue) | Define agent capacity & Messaging Queue members |
| **Step 4** | [Create Inbound Omni-Channel Flow](#step-4-create-inbound-omni-channel-flow) | Route incoming Messaging Session to Agentforce |
| **Step 5** | [Create Presence Statuses & Assign Permission Set](#step-5-create-presence-statuses--assign-permission-set) | Configure `Available`, `Away for Lunch`, and user access |
| **Step 6** | [Grant Service Cloud User Permission](#step-6-grant-service-cloud-user-permission) | Enable Service Cloud User checkbox on live agent user |
| **Step 7** | [Add Omni-Channel to Service Console](#step-7-add-omni-channel-to-service-console) | Add Omni-Channel utility item in App Manager |
| **Step 8** | [Create Outbound Omni-Channel Flow](#step-8-create-outbound-omni-channel-flow) | Route escalated Messaging Session to Messaging Queue |
| **Step 9** | [Connect Outbound Flow to Service Agent](#step-9-connect-outbound-flow-to-service-agent) | Link Outbound Flow under Connections tab |
| **Step 10** | [Add the Escalation Topic to Service Agent](#step-10-add-the-escalation-topic-to-service-agent) | Add Salesforce standard `Escalation` topic & activate |
| **Step 11** | [Test End-to-End (Experience Site + Service Console)](#step-11-test-end-to-end-experience-site--service-console) | Verify AI chat, transfer handoff & live human chat |
| **Ref** | [Reference: Best Practices & Troubleshooting](#reference-best-practices--troubleshooting) | Common pitfalls & production tips |

---

## Overview: Architecture & Inbound vs Outbound Flow

### 1. End-to-End Routing Architecture

```mermaid
flowchart TD
    Cust["Customer (Experience Site / Messaging)"] -->|"Starts Chat"| MS["MessagingSession Created (recordId)"]
    MS -->|"Triggers"| InFlow["Inbound Omni-Channel Flow (Route Work)"]
    InFlow -->|"Route To: Agentforce Service Agent"| AI["Agentforce Service Agent"]
    InFlow -.->|"Fallback Route"| Queue["Messaging Queue"]
    AI --> Decision{"Can AI Resolve Request?"}
    Decision -->|"Yes (e.g. Case Status)"| Reply["AI Responds in Real Time"]
    Decision -->|"No / Customer Requests Human"| Esc["Standard Escalation Topic"]
    Esc -->|"Invokes Connection"| OutFlow["Outbound Omni-Channel Flow (Route Work)"]
    OutFlow -->|"Route To: Queue"| Queue
    Queue -->|"Agent Status = Available"| Human["Live Human Agent (Service Console Omni-Channel)"]
```

### 2. Conversation Handoff Lifecycle

```mermaid
sequenceDiagram
    autonumber
    participant Cust as Customer
    participant InFlow as Inbound Flow
    participant AI as Agentforce AI
    participant OutFlow as Outbound Flow
    participant Queue as Messaging Queue
    participant Human as Live Human Agent

    Cust->>InFlow: Sends message on Experience Site
    InFlow->>AI: Routes MessagingSession (recordId)
    Cust->>AI: "What is the status of case 00001016?"
    AI-->>Cust: "The status is Working."
    Cust->>AI: "Why is it still working? Talk to someone."
    AI->>AI: Matches Standard Escalation Topic
    AI-->>Cust: "One moment while I connect you..."
    AI->>OutFlow: Triggers Outbound Omni-Channel Flow (recordId)
    OutFlow->>Queue: Routes MessagingSession to Messaging Queue
    Note over Queue,Human: Waits in queue until an agent is Available
    Human->>Queue: Sets Omni-Channel status to Available & Accepts
    Queue->>Human: Opens MessagingSession with full AI chat history
    Human-->>Cust: Continues live 1-on-1 conversation
```

### 3. Inbound vs Outbound Omni-Channel Flow Comparison

| Dimension | Inbound Omni-Channel Flow | Outbound Omni-Channel Flow |
| :--- | :--- | :--- |
| **Direction** | Customer → AI Agent | AI Agent → Live Human Agent |
| **When It Runs** | When a new `MessagingSession` starts | When Agentforce triggers `Escalation` |
| **Input Variable** | `recordId` (`Text`, Available for input) | `recordId` (`Text`, Available for input) |
| **Service Channel** | `Messaging` | `Messaging` |
| **Route Work Target** | **Agentforce Service Agent** | **Queue** (`Messaging Queue`) |
| **Fallback / Safety Net** | Routes to **Messaging Queue** if AI routing fails | Waits in **Messaging Queue** until an agent goes `Available` |
| **Where Configured** | Messaging Channel & Connections (Inbound) | Agent Connections (Outbound) + `Escalation` Topic |

> [!TIP]
> **Key Design Rule:** Inbound and Outbound flows are mirror opposites—**Inbound** sends the `MessagingSession` *into* Agentforce (with a Queue fallback), while **Outbound** pulls the same `MessagingSession` *out* of Agentforce into the human agent **Queue**.

---

## Step 1: Create an Agentforce Service Agent

1. Go to **Setup → Agentforce Agents** → click **New Agent** → select **Agentforce Service Agent**.
2. Add your business topics (for example, **Case Management** where the customer provides a case number to check case status).
3. Activate/publish the agent and deploy it to your **Messaging Channel / Experience Site** as needed.

> **Scenario Context:** The AI agent handles routine questions (e.g., *"What is the status of case 00001016?"* → returns *"Working"*). When the customer gets frustrated or asks something the AI cannot answer (e.g., *"Why is this case still working? I would like to talk to someone."*), escalation transfers the chat to a human agent.

---

## Step 2: Enable Enhanced Omni-Channel

1. In **Setup**, search for **Omni-Channel Settings**.
2. Enable **Omni-Channel** and turn ON **Enhanced Omni-Channel Routing**.
3. Enable **Automatically log agents in to Omni-Channel in a new window or tab** so agents seamlessly stay logged in across console tabs.
4. Click **Save**.

---

## Step 3: Create Routing Configuration & Fallback Queue

### 3.1 Routing Configuration
1. Go to **Setup → Routing Configurations → New**.
2. Configure routing model (e.g., *Least Active* or *Most Available*), priority, and **Work Item Capacity** (how many concurrent chats a live agent can handle at once).
3. Click **Save**.

### 3.2 Fallback / Messaging Queue
1. Go to **Setup → Queues → New**.
2. Enter a Queue Label/Name (e.g., **`Messaging Queue`**).
3. Under **Routing Configuration**, link the Routing Configuration created above.
4. Under **Supported Objects**, add **Messaging Session**.
5. Under **Queue Members**, add the user(s) who will act as **live human agents**.
6. Click **Save**.

> **Important Note:** If no members in the queue are currently **Available** in Omni-Channel, transferred conversations stay waiting in the queue until an agent comes online.

---

## Step 4: Create Inbound Omni-Channel Flow

*(Routes incoming customer messages to your Agentforce Service Agent.)*

1. Go to **Setup → Flows → New Flow → Omni-Channel Flow**.
2. Create an input variable:
   - **API Name:** `recordId`
   - **Data Type:** `Text`
   - **Available for input:** Checked (`true`)
3. Add a **Route Work** element:
   - **How Many Work Records to Route?** `Single` (`{!recordId}`)
   - **Service Channel:** `Messaging`
   - **Route To:** `Agentforce Service Agent`
   - **Agentforce Service Agent:** Select your Service Agent
   - **Fallback Queue:** Select `Messaging Queue`
4. **Save** and **Activate** the flow, and attach it to your Messaging Channel / Service Agent **Inbound Omni-Channel Flow** connection.

---

## Step 5: Create Presence Statuses & Assign Permission Set

Presence statuses let live human agents show whether they are ready to receive chats. *(Note: **`Offline`** exists by default—do not create it manually.)*

### 5.1 Create Presence Statuses
1. Go to **Setup → Presence Statuses → New**:
   - **Status 1:** Name = `Available` | Status Options = **Online** | Selected Channel = `Messaging` → **Save**.
   - **Status 2:** Name = `Away for Lunch` | Status Options = **Busy** → **Save**.

### 5.2 Grant Access via Permission Set
1. Go to **Setup → Permission Sets** → open your agent Permission Set (e.g., `Custom Agent Permission`) or create a new one.
2. Open **Service Presence Statuses Access** → **Edit** → add `Available` and `Away for Lunch` → **Save**.
3. Click **Manage Assignments → Add Assignments** → assign this Permission Set to your live human agent user(s).

---

## Step 6: Grant Service Cloud User Permission

1. Go to **Setup → Users** → click the live human agent's **User** record → click **Edit**.
2. Check **`Service Cloud User`** *(required for Omni-Channel, Routing Configurations, and Presence Statuses)*.
3. Optionally ensure **Flow User** is checked if needed for console flows.
4. Click **Save**.

---

## Step 7: Add Omni-Channel to Service Console

1. Go to **Setup → App Manager**.
2. Locate **Service Console** (App Type: Lightning) → click the dropdown → **Edit**.
3. Go to **Utility Items (Desktop Only)** → click **Add Utility Item** → select **Omni-Channel**.
4. Keep default width/height (or adjust as needed) → click **Save**.
5. Open **App Launcher → Service Console** and verify the **Omni-Channel** widget appears in the bottom utility bar showing `Available`, `Away for Lunch`, and `Offline`.

---

## Step 8: Create Outbound Omni-Channel Flow

*(Transfers the conversation from Agentforce back to your live human agent queue.)*

1. Go to **Setup → Flows → New Flow** (Start from Scratch) → select **Omni-Channel Flow** → **Create**.
2. Create the input variable:
   - **Resource Type:** `Variable`
   - **API Name:** `recordId` *(holds the `MessagingSession` ID)*
   - **Data Type:** `Text`
   - **Available for input:** Checked (`true`)
3. Add a **Route Work** element:
   - **Label:** `Route Work to Live Human Agent`
   - **How Many Work Records to Route?** `Single`
   - **Record ID Variable:** `{!recordId}`
   - **Service Channel:** `Messaging`
   - **Route To:** `Queue`
   - **Queue:** `Messaging Queue`
4. Click **Save** (e.g., Flow Label: `Route Work to Live Human Agent`) and **Activate**.

> **Enhancement Tip:** In production, you can add `Get Records` / `Update Records` elements before **Route Work** to automatically link the customer's **Contact** or **Case** record to the `MessagingSession` so the human agent sees full CRM context immediately upon accepting the chat.

---

## Step 9: Connect Outbound Flow to Service Agent

1. Go to **Setup → Agentforce Agents** → open your Service Agent in **Agentforce Builder**.
2. **Deactivate** the agent if it is currently active *(editing connections while active will fail to save)*.
3. Refresh and open the **Connections** tab:
   - Verify **Inbound Omni-Channel Flow** is already set.
   - Set **Outbound Omni-Channel Flow** = `Route Work to Live Human Agent`.
   - Review/customize the **Escalation Message** (default: *"One moment while I connect you to the next available service representative."*).
4. Click **Save**.

---

## Step 10: Add the Escalation Topic to Service Agent

1. While the Service Agent is **Deactivated**, go to the **Topics** tab in **Agentforce Builder**.
2. Click **New / Add Topic** and select Salesforce's **Standard Topic: `Escalation`** → click **Finish**.
   - Its built-in instructions tell Agentforce: *when a user explicitly asks to transfer to a live agent (or the AI cannot resolve the issue), escalate the conversation*, which invokes your **Outbound Omni-Channel Flow**.
3. Click **Activate** to re-activate the Service Agent.

> **Best Practice Note:** Keep escalation in its own dedicated **`Escalation`** topic instead of embedding transfer instructions inside domain topics (like `Case Management`). This keeps intent classification clean and prevents accidental transfers.

---

## Step 11: Test End-to-End (Experience Site + Service Console)

Open two browser windows side by side:
- **Left Window (Live Agent):** Service Console → Omni-Channel utility initially set to **`Offline`**.
- **Right Window (Customer):** Experience Site with your Agentforce chat widget.

### Test Walkthrough
1. **AI Answers Normal Query:**
   - Customer sends: `"What is the status of case 00001016?"`
   - Agentforce replies with the live case status: *"The status of the case is Working."*
2. **Customer Triggers Escalation:**
   - Customer sends: `"Why is this case still working? I would like to talk to someone."`
   - Agentforce replies: *"One moment while I connect you to the next available service representative."* and leaves the conversation.
   - Because the human agent is `Offline`, the transfer stays queued in `Messaging Queue`.
3. **Human Agent Comes Online & Accepts:**
   - In Service Console, switch Omni-Channel status from **`Offline`** → **`Available`**.
   - An incoming work alert appears immediately → click the **checkmark (Accept)** button.
   - The **Messaging Session** record opens showing the **entire prior AI chat transcript**, followed by `"Agentforce left"` and `"<Human Agent> joined"`.
4. **Live Two-Way Chat & End Session:**
   - Human agent sends: `"Hello, how can I help you today?"` → Customer sees it immediately on the Experience Site.
   - Either the customer or human agent ends the chat (**End Chat**).

---

## Reference: Best Practices & Troubleshooting

| Symptom | Root Cause | Resolution |
| :--- | :--- | :--- |
| Cannot save Outbound Flow in Connections or add Topic | Service Agent is currently **Active** | **Deactivate** the agent first, make changes, save, then **Activate** |
| Transfer initiates, but no human agent receives the alert | Agent is `Offline`/`Busy`, not a Queue Member, or lacks Presence Status access | Verify user is in **Messaging Queue**, has **Permission Set** access to `Available`, and sets status to **`Available`** |
| Omni-Channel widget missing or fails to load in Service Console | User missing **Service Cloud User** checkbox or utility item not added | Check **Service Cloud User** on User record (Step 6) and add **Omni-Channel** in App Manager (Step 7) |
| Flow error when routing outbound chat | `recordId` variable missing or not marked **Available for input** | Ensure `recordId` (`Text`) has **Available for input** checked in Outbound Flow |
| Escalation never triggers when user asks for a human | Missing standard `Escalation` topic or agent not re-activated | Add standard **`Escalation`** topic (Step 10) and click **Activate** |
