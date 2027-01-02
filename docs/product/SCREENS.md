# Screen guide

[Specification](PRODUCT.md) · [Workflows](WORKFLOWS.md)

## Recurring payments

![Recurring payment schedule on Mac](../../screenshots/recurring_960.png)

1. **Recurring** opens the whole schedule. On the phone it is under **More**. Read the date under the estimates before interpreting “ongoing”.
2. The amount at right is the latest charge. Look under the frequency for the expected date. On a phone the frequency moves below the account.
3. Select a row to expand its recorded payments. Select it again to collapse. Transfers and unresolved imported series appear in a separate review section when present.

[Phone](../../screenshots/recurring_430.png) · [Wide Mac](../../screenshots/recurring_1512.png) · [Calculation](RULES.md#recurring-payments)

## Overview

![Annual household comparison](../../screenshots/overview_1512.png)

Read above the axis for money left over, below for money out. Select the columns to open what changed. The latest year shows $57,600 left over and $38,400 out. Follow an event into Explore. The dashed chart edge is provisional. The FIRE figure belongs to the projection. Without history, the money and plan charts are withheld.

[Phone](../../screenshots/overview_430.png) · [Medium Mac](../../screenshots/overview_960.png)

## Explore

| Six dinners on one trip | Two extra charges every month |
| --- | --- |
| ![One trip](../../screenshots/explore_trip_430.png) | ![More monthly charges](../../screenshots/explore_monthly_430.png) |
| Six $400 entries explain the one-off amount | Average stays $100 while count rises from 12 to 36 |

Check the date ranges above the split. Scroll to the monthly bars and merchant rows. **View in Activity**, under the headline change, opens the comparison subset. **Preview in Plan** carries the category rates. Back preserves the dates.

[Trip at 960](../../screenshots/explore_trip_960.png) · [Monthly at 960](../../screenshots/explore_monthly_960.png) · [Trip at 1512](../../screenshots/explore_trip_1512.png) · [Monthly at 1512](../../screenshots/explore_monthly_1512.png)

## Life Events

On a wide screen the timeline runs across, with the picked event's facts below
it. On the phone it runs down, and tapping an event opens the same facts in a
sheet. **Compare** opens the time before and after an event that has begun.
**Edit** changes its dates and figures, and **Notes** shows what was written
about it.

## Plan and management

At 720 logical pixels and up, the sidebar lists all destinations. Narrower screens have Overview, Explore, Plan, Events, Activity and More. More is a page with a card for Recurring, Banks, Categories and Settings. Each says how it stands before you open it: the estimated monthly total, when the banks last updated or which need a sign-in, and how many charges have no category. The back arrow, or More again, returns to the cards. Re-selecting the active destination returns its navigation stack to the root.

| Destination | What to inspect or change | Screenshot |
| --- | --- | --- |
| Plan | Read the projection, drag across it to its [turning points](RULES.md#turning-points), and inspect shortfall before comparing assumptions | [Chart](../../test/ui/retirement/goldens/retirement_chart_macos_quarter_monitor.png) · [A turning point](../../test/ui/retirement/goldens/retirement_chart_turning_point_iphone_14_pro_max.png) · [No solvent age](../../test/ui/retirement/goldens/retirement_chart_no_age_lasts.png) |
| Plan choices | Try a move, review spending rates, and switch or save scenarios in the bar below the assumptions | [Residence](../../test/ui/retirement/goldens/residence_sequencer_macos_quarter_monitor.png) · [Preview](../../test/ui/retirement/goldens/spending_preview_phone.png) |
| Activity | Search, open a transaction, edit a note or inspect who else a proposed rule would affect | — |
| Banks | Check balances, rename the institution, inspect accounts and owned assets | [Rename](../../test/ui/banks/goldens/bank_name_rename_field_editing.png) |
| Categories | Select a category to review pace, rules and editing actions | — |
| Life Events | Add a day or range, edit details or open a before/after comparison | — |
| Settings | Connection actions depend on access status. CSV, migration, sync and diagnostics are separate | — |
