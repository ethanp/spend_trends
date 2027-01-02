# Capability inventory

[Specification](PRODUCT.md) · [Journeys](WORKFLOWS.md) · [Screen catalog](SCREENS.md)

## 1. Assemble a household history

- **Banks**
  - Connect SimpleFIN, pull new activity or request full history. Inspect per-bank progress, authentication problems, pull history and account balances.
  - Group accounts by institution, rename them, correct account kind and tax treatment, and link a prior account. Inspect, add or remove balance observations and track manual accounts.
  - Record owned assets, dated values and sales separately from bank activity.
- **Settings**
  - Bring in a Copilot export, review duplicate removal, import a generic CSV and inspect sync diagnostics.
- **Beyond the app**
  - Run scheduled pulls independently of an open Mac. Import mapped Empower contributions, investment history and tax basis through the local agent interface.

## 2. Explain individual postings

- **Activity** and a bank pull's transaction list group postings by day, then by category under its name and color. A category's own page lists them by day only. Search across fields, narrow to uncategorized items, inspect a charge, annotate it, and review the rule that assigned it. A comparison can supply the dates and category.
  - Refine a contains phrase, inspect overlapping rules and affected transactions, change or remove a rule, or select **Leave out of plan**.
  - Request optional merchant suggestions for unknowns. Accepted suggestions can introduce categories.
- **Categories** groups categories, shows spending pace and associated rules, and supports adding, renaming, assigning spending areas, consolidating duplicates and managing rule destinations.

### Recurring payments

Open **Recurring** in the sidebar, or under **More** on the phone. See subscriptions, rent, changing utility bills, loan payments and other regular outflows together. Inspect the estimated monthly and annual commitment, upcoming payment dates and the postings behind each estimate. [Detection and limits](RULES.md#recurring-payments) · [Before and after](DECISIONS.md#recurring-payments)

**Whole Foods orders** charged through Amazon move to Groceries by themselves, from a daily reading of the Amazon order list in Chrome. [How they are matched](RULES.md#whole-foods-orders-charged-through-amazon)

## 3. Explain a change

- **Overview** compares annual money out and left over, says what the year means for the plan, plots money in and out alongside life events, and shows the projection and FIRE estimate.
- **Explore**
  - Change dates, compare chapters or choose an event. Inspect actual and normalized amounts, coverage warnings, purchasing power where supported, and spending adjustments.
  - Answer **Was it worth it?** for a category and see the earlier answer.
  - Rank categories by repeating change. Open a category for one-offs, monthly postings, counts, averages and merchants. Continue to Activity or preview spending.
  - From Plan, historical charts cover category spending, income, spending, savings and net worth. Inspect dates, series, contributors and account or asset components. The housing and savings guide lines use 30% and 25% of income respectively.
- **Life Events** records dated milestones and changing circumstances, places them on a timeline, and opens before/after comparisons.

## 4. Try a different future

- **Plan**
  - Step through the plan's turning points: retirement and each account running out, with the age, the balances and what pays for life next.
  - Inspect current resources, projected account totals, housing, income allocation, retirement timing and shortfalls.
  - Change personal, market and money assumptions. Explore sensitivity, sequence homes and rentals, adjust local spending, and see whether moving traditional money to Roth wins.
  - Compare an extra expense once or annually, estimate the budget gained by working longer, and switch, undo, save, update, rename or delete scenarios from a bar that stays below the assumptions.

## 5. Audit or maintain data with an agent

With the configured Mac app running, the authenticated loopback interface exposes these additional operations. Health is exempt from authentication. Changes enter the same household data as screen edits.

| Purpose | Operations |
| --- | --- |
| Inspect | Categorization context, accounts and balances, transactions and totals, merchants, categories, rules and their matches, cash flow and spending shares |
| Correct | Transaction import, removal and notes, duplicate preview/removal, rule preview/application and full recategorization, category updates and merges |
| Maintain | Bank pulls, manual accounts, balance history, owned assets and valuations, Empower imports |
| Model | Life event changes, retirement projection and assumption changes |
