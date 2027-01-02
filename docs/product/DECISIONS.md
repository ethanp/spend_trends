# Product decisions

[Specification](PRODUCT.md) · [Questions](BACKLOG.md)

## Recurring payments

Rent, utilities and loan payments belong alongside subscriptions because they also commit future income. A utility bill can recur even when its amount changes.

| Behavior | Before | After |
| --- | --- | --- |
| Find commitments | Search Activity or inspect individual categories | Open Recurring or Bills for all accounts |
| Compare a yearly fee and monthly rent | Normalize them by hand | See a common monthly estimate and annual total |
| Understand an estimate | Infer the pattern from individual postings | Expand the payment for dates, account and amounts |
| Assess an uncertain transfer | Inspect Activity | Review separately without increasing estimated spending |
| Historical reports and Plan | Based on recorded transactions and assumptions | Unchanged. Estimates create no entries |

## Existing design commitments

| Choice | Recorded reason |
| --- | --- |
| Pair money in and money out with a projection | The gap matters in relation to the life it can fund |
| Measure "enough" as the FIRE age and the spending that moves it | No target age is set by hand, so the price of a year is the honest yardstick |
| Keep the answer to "was it worth it?" | A cost kept on purpose should be checkable later |
| Show amounts and direction neutrally | Only the owner can decide whether a change improved life |
| Preserve the comparison through drill-down | Following a question should retain its original context |
| Smooth the chart and preserve actual totals | Large infrequent deposits and payments obscure the underlying pace |
| Count principal as investment | Paying down debt builds equity |
| Treat missing history as uncertainty | A missing feed can look like a spending reduction |
| Use a transaction note for an ambiguous deposit | The same generic bank wording can describe unrelated things |
| Remind me to run the order reader, but never ask about a single order | An uncertain order is left alone, so upkeep stays small |
| Run the scheduled pull independently | The phone can receive activity even while the Mac app is closed |
