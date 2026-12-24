# Finances

The workspace rules (`Active/AGENTS.md`, from `agent-rules/`) govern this repo.
These notes cover only what is specific to Finances.

## Functional specification

For every behavioral change or product-doc revision, use the workspace
[product-spec skill](../../agent-rules/skills/product-spec/SKILL.md).
Start with [the product guide](docs/product/PRODUCT.md) and update it in
the same change. Use fictional households for screenshots and keep test
evidence in [verification notes](docs/verification.md).

## Agent API

Reach the running Finances app's loopback API through the `finances`
MCP tools (`mcp__finances__*`, registered in `Active/.mcp.json`). Never
`curl` the port from `.env`.

| Tool | Route |
|---|---|
| `get_context` | `GET /context`: the categorization guide; read it before categorizing |
| `get_retirement` | `GET /retirement`: FIRE age, savings target, every year |
| `patch_retirement_assumptions` | `PATCH /retirement/assumptions` |
| `get_transactions` / `get_transaction_totals` | `GET /transactions[/totals]` with typed filters |
| `plan_rules` | `POST /rules/plan`: dry run, nothing written |
| `apply_rules` | `POST /rules`: run `plan_rules` first |
| `request` | any other route: `method`, `path` (with query), `body` |

```text
# ❌ BAD — .env port; hangs after any hot restart
curl -H "Authorization: Bearer $AGENT_API_TOKEN" http://127.0.0.1:$AGENT_API_PORT/retirement

# ✅ GOOD — typed MCP tools
get_retirement
patch_retirement_assumptions {"assumptions": {"retirementAge": 50}}
request {"method": "GET", "path": "/transactions?category=none&limit=50"}
```

The server is `Flutter/finances/scripts/agent_api_mcp_server.mjs`. When
the MCP tools are not loaded in a session (server not approved yet, or a
non-Claude agent), fall back to `scripts/agent_api`, which follows the same
port rules:

```bash
cd Flutter/finances && scripts/agent_api GET /retirement
```

### Why

A hot restart leaves the previous run's listening socket on `AGENT_API_PORT`
(8791) open with no Dart code behind it. The new run sees the port taken,
binds a free port, and writes that port to
`~/Library/Application Support/com.ethan.spend_trends/agent_api_port`. The MCP
server re-reads that file on each retry and waits up to 30s for `/health`, so
a call made during a hot restart lands on the new run.

### Symptom → meaning

- A request to 8791 hangs, `/health` included, `lsof` shows the app still
  `LISTEN`ing, and CPU is ~0%. This is the stale socket. It is **not** a
  busy loop in new code, and it is **not** a reason to full-restart the app.
  Use the MCP tools.
- A tool returns "not reachable after 30s": the macOS app is not open.

## Label, Then Rule on the Label

When a transaction's bank text is generic (a mobile deposit, a check, a
wire, a Zelle) and it needs a category, do not write a rule on that bank
text or on loose note wording, and do not scope a generic phrase to an
account just so it wins.

1. Append a note to the transaction that names what it is in the proper
   term, plus where that comes from (`assumed …` or what the user said).
2. Add a contains rule on that label phrase.

```text
// ❌ BAD — loose wording, scoped to all of Schwab checking to beat
//          "deposit mobile banking"
rule: "Insurance refund" → Housing (account: Schwab checking)

// ✅ GOOD — the transaction says what it is; the rule keys on that term
note: "Insurance refund · Alcorn homeowner's insurance premium refund:
       lender paid back the first-year premium prepaid to SageSure"
rule: "homeowner's insurance premium refund" → Housing
```

A label longer than a generic contains rule's pattern outranks it. Scope the
label rule to one account only when the rule it must beat is itself scoped
or exact.

Servicer text that already names the thing (`Disbursement - Hazard
insurance`, `Mortgage Insurance Expense`) is not generic; rule on it,
scoped to the loan account.

The full categorizing guide is the `get_context` MCP tool (see
Agent API above).

## Providers That Follow Local Writes

Providers that `ref.watch(spendDataChangedProvider)` already re-read after a
write: it bumps on every local PowerSync change except `retirement_settings`.
Call `.notify()` only for state outside those tables (the SimpleFIN access
store), never after a repository write.

## On-Device Names

The app was formerly spend_trends and keeps those names on disk: stem
`spend_trends`, bundle `com.ethan.spend_trends`. Its database is
`~/Library/Application Support/com.ethan.spend_trends/spend_trends_powersync.db`.
