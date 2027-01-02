# Household workflows

[Specification](PRODUCT.md) · [Rules](RULES.md) · [Screens](SCREENS.md)

## Review upcoming payments

1. Open **Recurring** in the Mac sidebar, or under **More** on the phone. Check the history date. If it lags, refresh in Banks. The page reads the full history even after a custom Explore comparison.
2. Compare the estimated monthly and annual amounts. Read the list in expected date order. The last charge is the basis for the estimate. Variable bills can change.
3. Expand a payment. Compare dates, descriptions and amounts against what you know about the agreement. A date marked **Check** has passed. The app cannot confirm a cancellation.
4. Review transfers and imported series with insufficient history separately. No estimate creates a future transaction. With no ledger, connect or import. With no current patterns, the app shows the coverage date instead of asserting a zero obligation.

[Detection](RULES.md#recurring-payments)

## Connect, refresh and recover

```mermaid
flowchart TD
  Start[Banks] --> Connected{Access available?}
  Connected -->|No| Claim[Claim setup token]
  Claim -->|Failure| Start
  Claim -->|Success| Pull[Pull bank transactions]
  Connected -->|Yes| Pull
  Pull --> Windows[Read newest windows first]
  Windows --> History[Record accounts and postings]
  Windows -->|Full pull throttled| Partial[Warn about older history]
  Partial --> Rules[Reconsider rules]
  History --> Rules
  Rules --> Local[Local totals update]
  Local --> Sync[Upload and share with other devices]
```

- Connect in **Banks**. A setup token yields an access URL kept in secure storage. A configured environment URL can supply the connection. Adding another institution opens SimpleFIN Bridge.
- Pull from Banks or refresh Activity. Without a connection, Activity refreshes local data. A full download requests up to 730 days in windows of at most 44 days. Incremental pulls start 30 days before the previous pull, capped at 730 days, because SimpleFIN selects by purchase date and a purchase can take days to settle. A pull on June 10 after one on June 8 starts on May 9.
- Known banks can load concurrently while a catalog lookup checks for new accounts. A charge without a posting timestamp is pending and takes its purchase date, or the sync instant when the bank gives neither. A full pull stopped by rate limiting preserves the newer work and reports the cutoff. Check **Settings → Pull history** for outages, authentication and warnings. Retry full history later.
- When a pending charge settles under its own ID, its row is updated in place. When the bank stops reporting one, because it charged a different amount, split it, used a new ID or let it expire, the pull removes the row. A $130 grocery hold followed by a $100 charge leaves only the $100.
- A pending charge is removed only when the bank gave its purchase date and a reply without errors for that account covers that date. A failed bank, a sign-in problem, an empty reply or one missing the older charges already known removes nothing. Its note moves to the final charge when exactly one charge has the same payee and amount. Otherwise a pending charge with a note stays for up to 10 days after the purchase.
- The server job is configured for 06:00 daily. It downloads shared state, pulls and categorizes, then waits for uploads. Check Pull history to see whether the scheduled pull succeeded.
- **Disconnect & erase** requires confirmation. An environment connection blocks it until the setting is removed and the app restarted. Otherwise it clears access and pull history and deletes all account and transaction rows, including manual and imported data. See the [scope concern](BACKLOG.md) before using it.

### Keep Amazon orders read

Chrome reads the orders by itself once a day while it is open, without Finances running. **Banks → Whole Foods orders** says when. When reading fails (signed out of Amazon, a page that did not load or changed, fewer orders than Amazon counts) or the last good read is more than three days old, a reminder appears on Activity and Banks, and on the Banks card under More. Press **Read now** in the extension to clear it, after signing in to Amazon if it says so. When Amazon asks for a robot check, the daily reading stops until you complete the check on Amazon and press **Read now**. [Matching](RULES.md#whole-foods-orders-charged-through-amazon) · [Installing the extension](../../amazon_order_reader/README.md)

## Fill gaps and remove duplicates

| Source | First pass | Repeat or exception |
| --- | --- | --- |
| Generic CSV in Settings | Name an account. Supply date, amount and description. Posted, Value and Payee are accepted alternatives. ISO or US dates work. Dollar signs and commas are stripped | Empty file, missing columns and unrecognized dates raise errors. A blank amount becomes zero. An amount that is no number stops the import, and the rows above it stay imported. Identity includes row position, so reordered exports can duplicate charges |
| Copilot migration | Positive expense becomes negative. Link prior accounts explicitly or by trailing four digits. Match amount and nearest posting within five days | Unique same-day amount can suffice. Different days require a merchant match. Skip already recorded rows and fill empty notes. Cancelling can leave earlier rows imported |
| Remove duplicates | Review linked Copilot versus bank rows and same-account repeats. Prefer live rows and copy a missing note before removal | Same-day equal amounts under distinct live IDs can both be genuine. Same-account cleanup requires Copilot involvement |
| Empower through agent | Map accounts and import contributions by default. Match source ID first, then same account and amount within two days, nearest first | Consume each match once. Report unmatched older imports without deleting them. The bank feed can also recognize earlier Empower entries |
| Empower basis | Sum holding costs, treating cash as its own cost. For Roth, remove reinvested dividends | No holdings or a missing cost prevents a partial basis estimate |

## Reconcile a balance

In Banks, inspect the institution and account, correct names, type, prior account and tax treatment, and inspect dated balances. A manual balance is stale when missing or more than 60 days old. A bank balance does not get that manual warning. An investment reported negative is treated as positive. For a zero investment balance a negative available value can supply its magnitude. Loans and credit cards retain liability signs.

For a physical asset, record a dated valuation and later valuations or a sale. A $12,000 vehicle valued at $10,000 in June contributes $10,000 from that date until its sale. From the sale date its value is zero. The proceeds are separate.

Type a balance or a value as you would write it: `1,234.50`, `$1,234.50` and `1234.5` are the same amount. With nothing typed, or text that is no amount, the form says **Enter a dollar amount.** and saves nothing. Type `0` to record zero.

The forms for accounts, assets, categories and life events save once however often Save is pressed, then close. If saving, merging or deleting fails, the form stays open with what was typed and a toast says why, to email or copy. Something missing in the form itself, such as a name, is said in the form.

## Investigate a change

Open Explore from the main navigation, select Dining, then **View in Activity**. Only the selected category within the comparison appears. Back returns to the comparison. **Preview in Plan → Cancel** and resizing preserve the selection and saved baseline. Opening Activity directly gives independent access to the whole ledger.

- Choose custom periods, two named chapters or a before/after window. An overlap warning reports how many days count on both sides. Reset to resume rolling dates. Check [coverage](RULES.md#which-days-count) before interpreting a change.
- Select a category and compare the month bars, named one-offs, count, average charge and merchant changes. For incomplete history inspect recorded amounts and large charges. Use Historical charts to inspect longer-term pace or balances.
- Open Life Events, record a day or range, optionally ongoing, and choose the event to compare. Return to the event list afterward. Job, home, rental and child edits can also affect Plan. A milestone supplies context.

## Correct a charge

1. Search Activity. Every whitespace-separated term must occur somewhere, ignoring case. Merchant, description, account, institution, category, note, transaction type, recurring series and formatted or ungrouped amounts participate. Search for `2136 check` to find a $2,136.25 check.
2. Without a query, equal opposite amounts on the same account, merchant and day pair off. Investment accounts can pair across fund names with the nearest unmatched opposite within seven calendar days. Search reveals pairs. Linked Copilot enrichment stays hidden. Then apply category or uncategorized filters.
3. Enter a factual note for ambiguous bank text. Saving it alone can change the winning rule. Selecting a category creates or retargets a rule. Inspect overlaps and the impact on other rows before confirming. **Leave out of plan** applies to every winning row. [See the $75.55 example](DOMAIN.md#what-leave-out-of-plan-means).
4. Alternatively request suggestions, review groups and confirm the proposed rules. Service failures surface as errors. For an agent audit, read context, preview rule changes, then apply. A preview alone writes nothing.
5. To consolidate categories use Categories and confirm the target. Rules and historical rows follow the target. To undo a bad rule, remove it and check the fallback assignments.

## Try a plan

Start with an account and birth date. Compare the live starting point with the assumptions, add future residences in move-in order, and inspect the first year of negative liquid savings. The sensitivity view changes one assumption across its range. Review the projection's [annual sequence](RULES.md#retirement-in-todays-dollars).

| Choice | Consequence |
| --- | --- |
| Preview a category | Compare **Earlier rate** and **Later rate** against the saved plan. Each replaces the category in the live base, even if a spending override exists. Housing and unsupported comparisons give a reason and offer independent spending |
| Extra travel | Enter $0–$9,999,999.99 per month, with or without `$` and commas. Compare one year's worth **Once** with **Recurring** from next year. Zero leaves the path unchanged |
| Work two more years | Compare maximum extra whole dollars/month at the earliest feasible age and two years later. If either age cannot fit before the end, no pair is offered. Try the higher budget copies the later amount into the preview |
| Cancel | Leave the active plan intact |
| Save an option | Create a scenario with a generated note. A category option freezes the resulting annual non-housing amount. Saving alone does not activate it |
| Switch scenarios | The bar at the bottom of the assumptions lists them and counts the changes since the one in use. Switching restores even fields saved empty. Live balances may have changed, so it can show a different age from the one saved |
| Undo or lose a change | Undo returns to the scenario in use. After an undo or a switch, **Bring back** restores the changes that were not saved, until the plan is changed or saved again or the screen is closed |
| Save assumptions | Save updates the scenario in use or adds one, which needs a nonblank name and is then in use. Renaming keeps its assumptions. Deleting removes the saved choice and leaves the plan as it is |
