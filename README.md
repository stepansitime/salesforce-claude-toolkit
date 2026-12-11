# Salesforce Claude Toolkit

Connect Salesforce to **Claude** (Anthropic) with clean, tested Apex. No API keys in code: authentication goes through a **Named Credential**.

Included:

- **`ClaudeService`**: a small wrapper around the Anthropic Messages API. Call `ClaudeService.ask(systemPrompt, userPrompt)` from any Apex.
- **`CaseSummaryAction`**: an invocable action, *Summarize Case with Claude*, usable in **Flow Builder** and as an **Agentforce custom action**. It reads a Case with its recent comments and returns a short summary for the agent.
- **Unit tests** with mocked callouts, so the tests never call the real API.

## How it works

```
Flow / Agentforce / Apex
        │
        ▼
CaseSummaryAction ──► ClaudeService ──► Named Credential "Anthropic" ──► api.anthropic.com/v1/messages
        ▲                                   (API key stored in an
        └──────── summary text ◄───────────  External Credential)
```

## Setup

### 1. Deploy the code

```bash
sf org login web --alias my-org
sf project deploy start --target-org my-org
```

### 2. Store the API key in an External Credential

Setup → **Named Credentials** → **External Credentials** → **New**

| Field | Value |
|---|---|
| Label / Name | `Anthropic` |
| Authentication Protocol | **Custom** |

Then, in the External Credential:

1. **Principals** → **New**: name `ApiKeyPrincipal`, type *Named Principal*. Add an **Authentication Parameter** named `ApiKey` with your Anthropic API key as the value.
2. **Custom Headers** → **New**: name `x-api-key`, value `{!$Credential.Anthropic.ApiKey}`.

### 3. Create the Named Credential

Setup → **Named Credentials** → **New**

| Field | Value |
|---|---|
| Label / Name | `Anthropic` |
| URL | `https://api.anthropic.com` |
| External Credential | `Anthropic` |
| Generate Authorization Header | unchecked |
| Allow Formulas in HTTP Header | checked |

### 4. Give users access

Create or edit a **Permission Set** → **External Credential Principal Access** → add `Anthropic - ApiKeyPrincipal`. Assign the permission set to the users (and the Agentforce agent user) who run the action.

## Usage

### From Apex

```apex
String answer = ClaudeService.ask(
    'You are a concise Salesforce assistant.',
    'Explain the difference between a Flow and a trigger in two sentences.'
);
System.debug(answer);
```

### From Flow

1. Add an **Action** element → search for **Summarize Case with Claude**.
2. Pass the Case Id (for example `{!recordId}` on a screen flow launched from the Case page).
3. Use the **Summary** output in a screen, a field update or an email.

### As an Agentforce action

In **Agentforce Builder** → **Agent Actions** → **New Agent Action** → reference type **Apex** → choose *Summarize Case with Claude*. Add it to a topic and describe when the agent should use it.

## Run the tests

```bash
sf apex run test --class-names ClaudeServiceTest CaseSummaryActionTest --result-format human --target-org my-org
```

## Notes

- **Model name:** `ClaudeService.DEFAULT_MODEL`. Check [docs.claude.com](https://docs.claude.com) for current model names and change it if needed.
- **Limits:** each summary is one callout. Salesforce allows 100 callouts per transaction, so for bulk jobs call the action from a Queueable or Batch Apex.
- **Data:** the Case subject, description and comments are sent to the Anthropic API. Make sure this fits your company's data policies.

## License

MIT. See [LICENSE](LICENSE).

---

Built by **[Secret Agent 24](https://secretagent24.com)**: Salesforce consulting, Agentforce and AI integrations.

*Salesforce, Agentforce and Apex are trademarks of Salesforce, Inc. Claude is a trademark of Anthropic. This project is independent and not affiliated with either company.*
