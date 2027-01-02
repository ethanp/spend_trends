# What the household owns, earns and spends

[Specification](PRODUCT.md) · [Calculations](RULES.md)

```mermaid
flowchart LR
  Bank[Institution] --> Account
  Account --> Posting[Transaction]
  Account --> Balances[Balance history]
  Note[Transaction note] --> Match[Winning rule]
  Posting --> Match
  Match --> Category --> Area[Spending area]
  Posting --> Period[Period totals]
  Category --> Period
  Balances --> Equity[Principal paid]
  Equity --> Period
  Event[Life event] --> Chapter[Comparison dates]
  Chapter --> Period
  Event --> Plan
  Balances --> Plan
  Asset[Owned asset] --> Worth[Net worth]
  Balances --> Worth
  Live[Last 365 days] --> Plan
  Assumptions --> Plan
```

## Records and identity

- An **institution** groups accounts. An account has a source identity, display name, kind, currency, status and balance. A prior-account link connects older history to its successor. It can explain a change of account between periods and help recognize duplicates.
- A **balance** is a value as of a date. A **transaction** is a signed movement in cents on a local posting day. A negative purchase and a positive refund can share a merchant without being explicitly paired. The raw description, normalized merchant and personal note serve different searches.
- A **rule** assigns a category and can exclude spending from lifestyle costs. A transaction records the winning rule. A rule's own note documents the rule. A transaction's note participates in matching. **Uncategorized** means no category. **Unclassified** in the allocation can also include spending without an assigned area.
- **Housing, Income, Transfer, Investments and Asset Sale** have built-in meanings. Ordinary categories can be retired into another category. An area groups spending for comparison with a share of pay.
- An **owned asset** has dated valuations. It contributes zero before its first valuation, then the last known value until the next, and zero from its sale date. A future sale leaves today's value intact. A sale receipt and the asset's value are different records.

## Three views of the same money

| Term | Meaning |
| --- | --- |
| Pay / money in | Take-home plus payroll contributions |
| Money out | What the household spent, net of refunds and principal paid into home equity. This includes spending left out of the plan |
| Left over | Money in less money out, including investments and residual savings |
| Lifestyle cost | The part of money out used to estimate what life costs. Includes unclassified spending and one-offs unless a rule leaves them out |
| Repeating | The portion left after identified one-offs. This is an estimate of regularity |
| Pace | Smoothed historical rate. A period's 365-day equivalent instead scales its actual total |
| Net worth | Value of assets and accounts including signed liabilities. A positive home value need not provide spendable cash |
| Liquid savings | Resources the projection can draw on. Home equity and dedicated 529 funds have separate roles |

### What “Leave out of plan” means

A $75.55 moving truck rental still happened. With **Leave out of plan** switched on for its winning rule, the transaction stays in Activity under its category. Money out still rises $75.55 and left over falls $75.55. It adds nothing to lifestyle cost, Fixed costs, Discretionary or the live spending baseline used for FIRE.

This is a choice about **which spending to carry forward**. It applies to every transaction the rule wins. Explore's automatic one-off label answers a different question about how often something happened. A one-off vacation can still be in the plan, and a recurring payment on a previous home can be left out. Copilot's imported “excluded” flag is separate from this switch.

[Worked household](RULES.md#a-household-with-two-homes)

### Repeating spending and recurring payments

**Repeating** in Explore is a remainder after removing unusual large charges. A single $15 lunch can be in that remainder. **Recurring** requires a schedule of posted payments or an imported series marked for review. A $15 monthly service contributes $180 to the yearly estimate. That estimate never changes the ledger or Plan.

## Time and plans

A **life event** is a milestone, job, owned home, rental or child's birth. Equal start and end dates mean a point. No end means ongoing. A **chapter** uses an event's dates. A before/after comparison uses its start as the dividing day. Overlapping jobs or residences resolve to the latest applicable start. Children accumulate.

The **starting point** is live. **Assumptions** describe the future in today's dollars. A **planned residence** affects the projection without adding a historical event. A **scenario** remembers assumptions, a note and the FIRE age at save time. Switching to one restores its inputs against current data. The **scenario in use** is the one last switched to or saved; the plan can move away from it, and the count of changes says by how much. A **preview** is temporary until explicitly saved. **FIRE age** is a modeled earliest solvent retirement, conditional on the assumptions.
