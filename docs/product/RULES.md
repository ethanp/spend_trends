# How the numbers change

[Specification](PRODUCT.md) · [Terms](DOMAIN.md) · [Questions](BACKLOG.md)

## Recurring payments

The question is “What am I likely to pay again?” Use the full ledger through the latest covered day, independent of Explore dates. A schedule is evidence, never confirmation from a biller.

- Group settled outgoing payments by account and imported series when present, otherwise by payee. Keep bills marked **Leave out of plan**. Ignore linked Copilot copies, same-day reversals, future and pending rows, loan-account echoes, income, asset sales and investments. Show regular transfers separately for review because debt payments can be categorized as transfers.
- Require three consecutive postings for weekly (±2 days), fortnightly (±3), monthly (±5), every two months (±5) and quarterly (±7). Two suffice for semiannual (±10) and annual (±14) or a named imported series. Allow prices to vary. Use the most recent posting day, preserving month ends and clamping to shorter months. A continuous pattern takes priority even if expired. Otherwise look for separate overlapping fixed prices at the same payee. Generic checks, deposits, withdrawals and wires need a named series.
- Keep a series through its expected date plus the same tolerance. Show a late estimate as due for review. Named imported series seen within 45 days without enough evidence and transfers stay outside the total. The latest covered day can lag today.
- Use the latest amount times 52, 26, 12, 6, 4, 2 or 1 respectively. Divide the combined annual cents by 12 and round once. A $1,500 rent, a utility rising from $80 to $110 and a $120 yearly subscription give $19,440/year or $1,620/month. A refund alone never starts a series.

Regular discretionary purchases can resemble bills. New subscriptions, irregular schedules, changes of account or payee and missing postings can hide a real commitment. There is no cancellation or payment action.

## Who wins a transaction?

Read the priority list from the top. Stop at the first difference.

1. Discard rules for other accounts. One account wins over all accounts, even when the global rule has more specific text.
2. Within that scope, exact merchant or full description wins over contains, then whole account. Contains searches description, normalized merchant and transaction note. Exact ignores notes. Whole account requires an account and can match blank text.
3. Trim and lowercase patterns. Ignore empty text patterns. Longer wins, then alphabetically earlier.

| Event | Effect on recorded history |
| --- | --- |
| New row with no winning rule | Remains uncategorized when no category has been supplied |
| Add a narrower rule | Reconsider matching rows. Only rows it wins move to it |
| Reuse type, normalized pattern and scope | Update the existing rule. Preserve its note and **Leave out of plan** setting unless specified |
| Edit or clear a transaction note | Re-evaluate that row. A contains rule can start or stop winning |
| Change only the winning rule or **Leave out of plan** setting | Store the new attribution even if category totals do not move |
| Delete a rule | Former matches fall back to the next winner or become uncategorized and lose the **Leave out of plan** setting |
| Change an unrelated rule | Leave unrelated legacy assignments alone. A full recategorization reconsiders every row |
| Retire a category | Move rules and transactions to an existing different category, then delete the source. A built-in source is refused |

**Example.** A global exact rule for Market assigns Groceries. A card-specific contains rule for Market assigns Household. Two $120 purchases on different cards split $120 each. Delete the scoped rule and both land in Groceries. The combined $240 stays put if both categories count as ordinary spending. A note alone has no special priority. A global contains rule on that note still loses to the global exact match.

### Whole Foods orders charged through Amazon

Such a charge says only “Amazon.com”, so it would count as Shopping. A Chrome extension reads the Amazon order list daily. Every bank pull then compares all orders read so far with the Amazon charges:

| Situation | What happens |
| --- | --- |
| One charge of the order's total, posted from the order's day to 10 days after | The charge gets a “Whole Foods order” note, and the rule on that phrase puts it in Groceries |
| Two to four charges on one day and card that add up to the total exactly | Each part gets the note |
| Several charges fit the order, or a charge fits several orders | Nothing is noted |
| A posted and a pending charge both fit | Only the posted one counts |
| The charge already has a note | The label goes after it. A label taken off is not written again |
| Only a product's name says Whole Foods | The order is not taken to be from Whole Foods, but a charge it could explain counts as uncertain |

**Example.** A $95.11 order on the 21st posts on the 22nd as $89.04 and $6.07. Both move to Groceries. Had the second been $6.08, neither would. Refunds stay in Shopping: Amazon's order list does not show them, and reading further pages for them met Amazon's robot check.

## From postings to money left over

Apply built-in flow categories first. Amounts below describe the bank's signed transaction.

| Posting | Contribution |
| --- | --- |
| Income outside investment accounts | Signed take-home. Income inside investments contributes no pay |
| Investments on an investment account | Signed payroll contribution increases both pay and investment for a deposit |
| Investments elsewhere | Reverse the sign. A $500 outgoing brokerage deposit adds $500 and a $100 return subtracts $100 |
| Transfer | Track absolute movement separately. Both sides can appear. No pay or spending |
| Asset Sale | No ordinary cash flow. Historical sale proceeds have their own series |
| Other loan-account rows | Ignore payment records and disbursements already represented on the paying side |
| Remaining purchases and credits | Negate signed amount. Rows marked **Leave out of plan** stay in spending but contribute no lifestyle or spending-area amount |

A $100 grocery purchase on January 20 and $30 grocery refund on February 5 contribute $100 in January and −$30 in February. Combined cost is $70. A purchase count of one and average of $100 describe charges alone. There is no reassignment to the original month in this calculation.

**Mortgage principal.** Use drops in outstanding balance on the later observation date. Remove asset-sale payoffs, stop at zero, and ignore later observations on that closed loan. Before loan observations, estimate principal from the home terms on the first of each month after the start. For an older overlapping home, subtract principal from the amount left out of the plan so it comes off spending only once. Primary principal reduces Housing. Both build equity.

### A household with two homes

| Question | Calculation | Result |
| --- | --- | ---: |
| Money in | $5,000 take-home + $400 payroll | $5,400.00 |
| Money out | $3,128.93 spending − $750 principal | $2,378.93 |
| Lifestyle | $2,378.93 − $925.60 left out of the plan | $1,453.33 |
| What explains lifestyle? | $1,700 Housing − $500 primary principal + $250 Dining − $30 refund + $33.33 unclassified | $1,453.33 |
| What enters Plan outside housing? | $220 + $33.33 | $253.33 |
| Left over | $5,400 − $2,378.93 | $3,021.07 |
| Where did that go? | $1,750 investments including equity + $1,271.07 residual savings | $3,021.07 |

The household left the old mortgage payment and moving truck out of the plan. The old payment of $1,100.05 built $250 of equity. That leaves $850.05 plus $75.55 for the truck, or $925.60 of money out left out of the plan. The $1,000 transfer changes none of these totals.

Shares use pay as denominator. Reference targets are Fixed costs ≤55%, Discretionary ≤30%, Investments ≥10% until a plan target applies, and residual savings near zero in either direction. At $5,400 pay, $1,750 is 32.4%. Spending left out of the plan and unclassified amounts can leave the named areas short of the whole.

## Which days count?

Both local posting days are inclusive. Ignore future postings. End the default comparison at the latest posting through today, extended by a later successful refresh through today of an OK account with postings. Without history the date control falls back to today and coverage fails. Compare days −729 through −365 with −364 through 0. Explicit dates stay fixed across refreshes until reset.

- Reliable history begins at the later of March 1, 2021 and the first posting. No accounts, missing history, dates outside coverage, an empty period, a whole empty month or different contributing account sets block a supported change. Linked predecessors can count as the same source. Activity for month coverage is broader than the contributors to pay, spending or areas.
- Recorded amounts remain visible. Do not read a missing period as a 100% drop. Overview can add older fully spanned years to adjacent 365-day comparisons. Its year columns flag empty months separately.
- A chapter runs from its start to its end, capped at today, or through today if ongoing. A point lasts a day. Before/after puts the event day on the later side. With 10 elapsed days of a requested 365, compare 10 days each. Selection order sets the sign.
- Equal lengths use later minus earlier actuals. Unequal lengths use each period's cents × 365 ÷ included days, rounded, then subtract. $300 over 30 days and $660 over 60 days become $3,650 and $4,015 per year. The increase is $365/year despite $360 more recorded. Allocate fractional category cents by largest remainder. Two one-cent categories over two days together yield $3.65/year, split $1.83 and $1.82.

## What repeats?

Use all available category history. Triple the median positive charge (upper middle for an even count) and constrain the result to $200–$1,000. Use $1,000 without purchases. A charge or refund at or above that absolute threshold is one-off unless any regularity test succeeds.

| Evidence of regularity | Test |
| --- | --- |
| Usual for that payee | Same sign in at least three distinct months and magnitude at most three times that payee's same-sign median |
| Similar monthly amount | Within 5% in at least three distinct months within three months either side, including the charge itself |
| Similar annual amount | Within 10% across three annual occurrences, 11–13 months apart without an intervening similar charge |
| Same annual payee | Within 15% at that payee 11–13 months earlier or later |

Payee grouping strips details such as processor prefixes and reference numbers. Generic bank text with no payee qualifies only by amount patterns. The repeating remainder includes principal adjustments. Rank by absolute repeating change, then absolute overall change, then name. Explain new or lost payees, frequency or ticket size. Name at most two payees moving in the same direction that each explain at least a quarter of the repeating change.

**Dining.** With a $100 median, $300 is large. Six $400 charges in a single month add $2,400 one-off. Twenty-four $100 charges spread across the year add $2,400 repeating. Both paths total $3,600 including the original $1,200. A later year's evidence can change the interpretation of an older bill.

## Reading rates and balances

- Historical annual pace uses a centered Hann weighting, highest at the selected day and zero at ±547 days by default. Divide by available weights and multiply by 365. A uniform $10 per day reads $3,650/year. Missing future observations make the edge sensitive to new postings. The money chart dashes the last 182 days.
- Category monthly pace uses 91, 183, 365 and 730 days ending today, shortened to available history. Divide net included spending by covered days and multiply by 365/12.
- Purchasing power multiplies each lifestyle entry by November 2026 CPI-U divided by its posting month's index, then rounds the sum to cents. Every month in the interval needs a value, even a quiet month. October 2025 is missing. Keep nominal amounts when the calculation is unavailable.
- Historical net worth can walk backward from current balances, undoing later movements. Earlier linked activity feeds the parent. Dated balance snapshots reset the reconstruction. Imported Empower daily totals can supply the historical total even when account detail is incomplete. Before first known activity the component contributes zero. A dashed liability drawn at its magnitude still subtracts from the total. Sale proceeds accumulate in steps.

## Retirement in today's dollars

These are model assumptions. The output describes one simulated path.

| Input | Starting behavior |
| --- | --- |
| Birth date | Required for a projection. Without it there are no simulated years |
| Horizon and markets | Through 95, 6% real return, 3.4% inflation |
| Tax and health | Single, no conversion bracket, $500/month benchmark premium for one adult today, $2,561/month Social Security from 62 when retired |
| Spending | Live non-housing lifestyle over 365 days ending today unless overridden. Housing, children and modeled premiums are separate |
| Retirement | Stored age starts at 45. Fit the earliest solvent age from at least 35 and the current calendar-year age through 70. If none fits, the fitted value falls back to 70. Check the shortfall indicator |

1. Start with eligible balances, separating taxable, traditional, Roth and education money. Use recorded basis where known and an assumed share for unknown balances. The starting mortgage calculation ignores debts under $10,000.
2. Project from the next calendar year through the end age. Work through the selected age (45 means the first retired year is 46). Grow accounts, use applicable midyear job and residence terms, and add working surplus and payroll savings. Inflation reduces the real burden of fixed nominal payments.
3. On moving, account for sale proceeds, selling costs, overlap, closing costs, movers and the next rent or financed purchase. A down payment covering the price needs no loan. Escrow changes the servicer payment without charging tax and insurance twice. Scale the base for location before fixed spending changes.
4. Each child adds $22,000/year at ages 0–4, $17,000 at 5–18, $30,000 at 19–22, $5,000 at 23–26 and $1,000 thereafter. Dedicated 529 funds pay college first.
5. Before age 65, retired households pay age-rated marketplace premiums for adults and dependents. From 65 the model charges $500 per adult each month for Medicare. In retirement an optional conversion bracket fills ordinary income up to the selected limit subject to the marketplace credit boundary. Before 59½ this converts to Roth. From 59½ spending takes priority. Required distributions from 75 send excess to taxable savings.
6. Draw remaining need from taxable assets first. From 59½ use traditional then Roth. Earlier, use Roth contributions and seasoned conversions before penalized traditional and remaining Roth withdrawals. The model tests 59½ at midyear. It recalculates taxes because sales to pay tax can create gains. Uncovered need becomes debt.
7. **Tax each year** compares no conversions with the best conversion bracket up to 24%: the one with the earliest FIRE age, then the most left to heirs, ties going to the lower bracket. Heirs pay tax on traditional money over ten years as a single filer with no other income. Taxable and Roth money passes free of tax. Differences to heirs under $1,000 read as even. Tax is net of the marketplace credit, so it can be below zero.
8. A path lasts if every projected year has nonnegative liquid savings. The wider FIRE search considers the calendar-year age through end age minus one and can return no age. The search assumes delaying retirement cannot hurt solvency. A positive final net worth alone is insufficient.

### Turning points

The account totals chart, on Plan and Overview, marks the years when something changes and the age reached in each. Dragging across the chart, tapping it or the arrows stop only there. The legend then shows that year's projected balances, and the line stays until Clear brings today's back. If an assumption moves the year, the selected turning point moves with it.

| Turning point | When |
| --- | --- |
| Today | Always |
| Retire | The last year of work, or today when that age has passed. Left out when no retirement age lasts |
| An account runs out | The year its balance ends under $1,000 after holding at least $10,000. If that happens more than once, the time it had held the most |
| Savings run out | The first year liquid savings are below zero. Later years are debt, shown as $0, and add no more turning points |

Changes in the same year share one stop. The line under the title names the savings that pay the most in the following year, or says that income covers it.

For example, at 61 and retired on $50,000 a year with no growth, $200,000 of taxable savings runs out at 65, in the fourth year. From there the plan lives on traditional savings.

**Previewing Dining.** Suppose live non-housing cost is $40,000 including $3,600 Dining. Treating the increase as temporary gives $40,000 − $3,600 + $1,200 = $37,600. Keeping it gives $40,000. A separate $200/month travel experiment instead adds $2,400 next year alone or every year. See [saving and recall](WORKFLOWS.md#try-a-plan).

## What this year means for the plan

Uses today's balances and saved assumptions. Spending means non-housing
spending a year in today's dollars.

- The **FIRE age** is the one in the top bar.
- **Against the year before** reruns the plan with the take-home, payroll
  contributions and spending of the 365 days before the last 365. It is left
  out without history that far back. A job in Life Events still sets
  take-home.
- **More spending at the same age** is the largest budget that still retires at
  that age, less the current one.
- **A year sooner** is the current budget less the largest one that retires a
  year earlier. It is left out when no budget does.

## Was it worth it?

Offered for a category when both periods can be compared. One answer per
category per day, so changing it the same day replaces it. It is kept with the
later period's yearly lifestyle cost and syncs across devices. It changes no
total and no plan.
