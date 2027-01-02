# Show what each Amazon charge bought

**Status: proposed.** Nothing here is built. Two facts about Amazon's pages must be [checked first](#check-first).

**Found on January 1, 2027.** Amazon showed a robot check to a test extension built to open eight recent order pages and an invoice, a few seconds apart. Earlier that day 15 order pages passed. The daily and history reads below open far more, so this design needs another way to read before it is built. A read must stop at the check, never try to pass it.

Seen on the payments list: its first page held 42 payments, each with its date (“Dec 31, 2026”), card, order number and signed amount. Whether Whole Foods refunds are among them was not confirmed.

[Backlog](../product/BACKLOG.md) · [How Whole Foods orders work today](../product/RULES.md#whole-foods-orders-charged-through-amazon) · [The extension](../../amazon_order_reader/README.md)

## Problem

An Amazon charge says only “Amazon.com” and a random code. Nothing in Finances says what it bought. The extension already reads every recent order, but sends only the Whole Foods ones and only their totals.

## Outcome

Every Amazon charge with a certain order match shows the items bought and what each cost.

## Settled

- **Items have their own data model.** They are never written into a transaction's note, which stays the person's.
- **All Amazon orders are covered**, not only Whole Foods.
- **All history** that Amazon still lists is read, not only the last three months.
- **The category does not change because of an item.** Whole Foods orders keep moving to Groceries as they do today.

Why not the note: categorization rules search it. An item such as “365 by Whole Foods Market Dried Mango” in a note would match the “whole foods” rule, and 1,224 existing contains rules are longer than “amazon.com” and so would beat it.

## Before and after

| Behavior | Before | After |
| --- | --- | --- |
| Row title | “Amazon.com*KY26…” | Names of the first items, with “Amazon · 2 items” under them |
| Opened charge | Bank text, amount, date | Also each item, its quantity and its price |
| Search | Bank text and notes | Also item names |
| Agent API | No items | Items come with the transaction |
| Orders sent to the home server | Whole Foods only | All of them, with item names and prices |
| No certain match | Bank text | Unchanged |
| Category and note | | Unchanged |

## What a charge shows

Made-up purchases:

| Charge | Title | Under it |
| --- | --- | --- |
| Pays a whole order | USB-C cable, Desk lamp | Amazon · 2 items |
| Pays part of an order | Water filter, 3-pack | Amazon · part of a $58.20 order |
| Whole Foods | Whole Foods: Salmon, Eggs, Spinach +21 | Amazon · 24 items |
| No certain match | Amazon.com*KY26X | No certain order match |

The phone and the Mac use the same two lines. Opening the first charge lists:

| Item | Price |
| --- | ---: |
| USB-C cable, 6 ft, braided (2 × $8.49) | $16.98 |
| Desk lamp with dimmer | $25.55 |
| Tax, shipping and discounts | $3.51 |
| **Charged** | **$46.04** |

Item prices leave out tax, shipping and discounts, so the last line before the total is what remains. It is calculated only when the charge pays the whole order. When it pays part of one and Amazon does not say which items, the whole order's items are listed under the order's total, never divided by guesswork.

## Data model

Replaces `amazon_whole_foods_orders`. It was empty on January 1, 2027. Check again before dropping it.

| Table | Row | Written by |
| --- | --- | --- |
| `amazon_orders` | Order number, day, total, whether it is from the Whole Foods store, when its items were read | Extension |
| `amazon_order_items` | Order, position, name, quantity, price each | Extension |
| `amazon_order_charges` | Transaction, order | Finances, or the extension if the payments page names the order |

- A charge belongs to at most one order. An order can have several charges.
- A row's title is derived from these tables each time. No copy of it is stored.
- Saving an order again replaces its items, so a changed order leaves no old ones behind.
- A charge that returns under a new bank id is matched again. Links to deleted transactions are removed.
- An order whose items could not be read has none, and “not read yet” stays distinct from “has no items”.

## Reading

1. **Daily.** Read the order list as today, then open the details page of each order whose items are not saved yet.
2. **History.** Go back a year at a time. There are about 1,800 Amazon charges, so at 5 seconds a page this takes two to three hours. Read it in batches over several days, save after each order, and continue where the last batch stopped.
3. **Failures.** An order page that fails is tried again on a later read. It does not make the daily read of the order list count as failed.
4. The extension's name, description, README and the **Whole Foods orders** section on Banks all say “Whole Foods”. Rename them to Amazon orders, `firstOrderDay` in `whole_foods_orders.js` goes, and so does the promise that other orders never leave Chrome.

## Matching

Today's rules stay: the exact amount, or two to four charges on one day and card that add up to it, posted within 10 days, and only when a single match is possible.

Comparing all orders makes a wrong Whole Foods match less likely, because other orders can now compete for a charge. It also leaves more small charges uncertain. An order that ships in parts on different days is not matched by these rules at all.

If the payments page names the order for each charge, use that first and fall back to amounts and dates only for charges it does not cover.

## Check first

Claude cannot open amazon.com, so both need one run of a read-only test extension in the owner's Chrome:

1. **Does an order's details page show each item's name, quantity and price?** Check an ordinary order, one shipped in parts, and a Whole Foods order, whose weighed items may change price after ordering.
2. **Does the payments page name the order and exact amount of each charge?** An earlier look found it went back about 11 months.

`plans/finances/whole_foods_refund_reading_test` in the workspace already opens both pages, but reports only refund lines for Whole Foods orders. Extend it rather than starting over. The same run can answer the blocked refunds item (feedback `20536d9e-9af0-433c-bc63-668a63663a3c`).

Also unverified: the address of older years' order lists, and how far back Amazon goes.

## Acceptance examples

- A $46.04 charge matching one order shows both items, and the lines add up to $46.04.
- Two orders of $10.95 in the same week and one $10.95 charge: the charge keeps its bank text.
- An order of $58.20 charged as $35.16 and $23.04 on one day: both charges open to the same order.
- A charge for an item with “Whole Foods” in its name, not from the Whole Foods store, stays in Shopping.
- A note the person wrote is the same before and after matching.
- Searching “desk lamp” finds its charge.
- The history read is stopped halfway and continues without reading saved orders again.

## Code

- Extension: `amazon_order_reader/`. `read_orders_on_page.js` reads the list and `daily_order_read.js` runs the read.
- Matching: `lib/domain/amazon_orders/whole_foods_charge_matches.dart`, called on each bank pull by `lib/use_cases/amazon_orders/label_whole_foods_charges.dart`. The 06:00 pull on the home server has its own copy, updated by `scheduled_bank_pull/deploy.sh`.
- Row: `lib/ui/activity/activity_transaction_tile.dart` and `lib/ui/widgets/transaction_list_row.dart`. Opened charge: `lib/ui/activity/recategorize_form.dart`. Search: `lib/ui/activity/activity_search.dart`.
