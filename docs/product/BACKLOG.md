# Product questions and surprising behavior

[Specification](PRODUCT.md) · [Decisions](DECISIONS.md)

## Requested improvements

- **[Show what each Amazon charge bought](../iterations/amazon_items_on_charges.md).** An Amazon charge says only “Amazon.com”. It should show the items bought and what each cost, for all orders Amazon still lists. Needs one check of Amazon's pages before building.
- **See whether the order reader recognizes Amazon's real robot check.** Can be checked the next time Amazon shows one to the extension: **Banks → Whole Foods orders** should say “Amazon robot check”. It was built from made-up pages. If it says “Amazon's order page changed” instead, the extension still opens one page a day; add the real page's wording to `read_orders_on_page.js`.

## Checks to make later

- **The daily bank pull signs in.** Its code with signed tokens was shipped to the home server on January 1, 2027. After the 06:00 run on January 2, `docker compose logs postgrest-finances` in `~/infra` there should name the role `finances_with_token` for the run's requests, not `finances_without_token`. Check it before Finances requires tokens (feedback db4201d4): requiring them would stop a pull that is not signed in.

## What should the owner decide?

1. **Recurring payments.** Should a person be able to confirm, split, dismiss or add a commitment before the first renewal? A regular café purchase can look like a subscription. A transfer might be a loan payment. The current [schedule](RULES.md#recurring-payments) keeps transfers visible but outside the estimate.
2. **Spending left out of the plan.** Should a rule apply to every matching payment when just one move was exceptional? Current scope includes past and future winners. Should a person be able to keep a bill in the plan and mark just one payment as exceptional?
3. **Preview scope.** Should the default comparison use only repeating spending? Today a category preview uses the whole annual rate and starts from the live non-housing base even when the saved plan has a custom override. Saving a scenario freezes the substituted amount.
4. **One-offs.** Should there be a manual correction and context from nearby life events? Two annual payments under different payees can lack the evidence required to count as regular. [Existing limitations](../what_changed.md)

## Discrepancies and risks

| Observation | Why it matters |
| --- | --- |
| The disconnect control says local bank data. The delete operation clears all transaction and account rows on synced tables | Manual and imported rows are in scope too. It is unclear whether the deletion also reaches other devices |
| Copilot's flag is independent of Leave out of plan. A monthly aggregation skips flagged rows, while cash flow follows categories | Comparing figures from different paths could produce different answers. Which current surfaces use that monthly aggregation needs confirmation |
| Overview ends at covered history while Plan ends today | A stale feed can drop older days from Plan before new transactions arrive |
| The planned age uses 35–70 and can fall back to 70. The earliest age search can run through the year before the horizon | An age on a control can differ from the earliest feasible age. Check the actual shortfall |
| A generic CSV row's identity includes position | Reordering the same file can change which rows look new |
