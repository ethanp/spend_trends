# Finances in my life

**I want to use money thoughtfully to maximize life.** Finances (formerly Spend
Trends) is where I check that the money coming in holds up against the money
going out, judge that against a plan for financial independence, and work out
which spending buys the life I want. The years on the way there count too.

## What the numbers stand for

```mermaid
flowchart LR
  In[Money in] --> Out[Money out: the life I live now]
  In --> Left[Left over: freedom later]
  Out -->|what I expect to carry forward| Plan
  Left --> Plan
  Events[Homes, jobs, children] --> Plan
  Plan --> Age[FIRE age: when work becomes optional]
  Out --> Worth{Was it worth it?}
  Worth -->|my answer is kept| Out
```

Spending more is not a failure. A weekly dinner with my wife can be the best
money of the week. The app's job is to show what that dinner costs an ordinary
year and what it does to the plan. The judgment stays mine.

## When I open it

| What is going on | What I want to know | Where | What I can do next |
| --- | --- | --- | --- |
| An ordinary check-in | Are we still on course? | [Overview](#are-we-on-course) | Follow a change or a life event |
| A year feels more expensive | What changed, will it happen again, was it worth it? | [Explore](#what-changed) | Read the charges, try the change in Plan |
| Life turned a page | What did the move, job or child change? | [Life Events](#the-chapters-of-my-life) | Compare before and after |
| A choice is coming | Can we afford it, and what does it cost in working years? | [Plan](#what-could-we-do) | Preview it, save it as an option |
| Money keeps leaving on schedule | What have we already committed to? | [Recurring](#what-have-we-committed-to) | Check the charges behind each estimate |
| Something looks wrong | Can I trust this? | [Activity and upkeep](#keeping-it-true) | Correct it once, as a rule |

Each screen leads with the thing I am most likely to do there: open what
changed from the year columns, read the charges behind a change, preview a
spending change on Plan, add an event, pull from the bank.

## Are we on course?

Overview opens first. It reads from the past year toward the rest of my life.

1. **The FIRE age in the top bar** says when work could become optional at this
   rate. If no retirement age lasts, it says when cash would run out instead.
2. **A column for each year** shows what was left over above the line and what
   went out below it.
3. **Money in and out over time** shows the direction, with homes, jobs and
   milestones above it, so a shift has a place in my life. It is smoothed
   because pay and bills are lumpy. The newest stretch is dashed because it can
   still move.
4. **What this year means for the plan** says whether the year was enough: the
   FIRE age, how it compares with the year before's pay and spending, how much
   more could be spent at the same age, and how much less buys a year.
5. **The financial plan** shows where this leads, in today's dollars.

## What changed?

Explore ranks categories by the part of the change that repeats, because that
is the part that says what an ordinary year now costs. One-off charges are
named. Each category opens into its months, payees and purchases.

The dates can be the last 365 days against the 365 before, a custom pair, two
chapters of my life, or the time before and after an event. Below the ranking
are the history line and cash flow on those dates.

A category also asks **Was it worth it?** My answer and a note are kept with
what a year of it cost then, so the next look can show me what I said.

## The chapters of my life

Life Events holds the dates that explain the money: homes, rentals, jobs,
children and milestones, on one timeline. Picking one shows its recorded facts.
**Compare** puts the time before it beside the time after. Homes, jobs and
children also feed the plan.

## What could we do?

Plan starts from the live household and lets me change the future: where we
live and when, what we spend, how long we work, what markets do. A previewed
change leaves the saved plan alone, and an option worth keeping can be saved as
a scenario. Its answers are one modeled path, useful for comparing choices more
than for promising a date.

The main chart has two views. **Account totals** shows where the savings go,
and stops at each [turning point](RULES.md#turning-points) to say what happens at that age.
**Tax each year** answers one question: once retired, is it worth moving
traditional money to Roth each year and paying the tax early? It draws the tax
at every age both ways, then says which one wins, by how much, and whether it
changes when I can retire. When the plan is not doing the better one, a button
switches it.

Below the plan is where things stand today: where my income goes over its own
trailing windows, and the way to net worth and the other long-run charts.

## What have we committed to?

Recurring (under More on the phone) lists rent, utilities, loans and subscriptions
with a monthly and annual estimate. These are the costs that continue unless we
act.

## Keeping it true

Banks pull on their own, and a categorization decision becomes a rule that
keeps applying. Activity is for checking a charge and writing down what it was.
The less time I spend here, the better the app is doing its job.

## What it does not know

- Whether something was worth it. It only keeps what I answer.
- How often we went somewhere or how much we enjoyed it. It sees charges.
- Anything an account it isn't connected to did. Missing history is flagged
  rather than read as spending less.

## A question to follow

Open the [two Dining screens](SCREENS.md#explore). Both households spent $1,200
last year and $3,600 this year. In one, six dinners on vacation cost $400 each.
In the other, two more $100 charges appeared every month. The first household
might budget for another trip. The second might want to know what keeping those
dinners costs in years of work.

1. Check the [split between repeating and one-off](RULES.md#what-repeats). Does
   it describe the purchases fairly?
2. Follow [the comparison into Activity and Plan](WORKFLOWS.md#investigate-a-change).
   What would happen if the extra $2,400 never recurred?
3. Check the [open questions](BACKLOG.md) before treating an estimate as a
   commitment.

## Reading guide

| Product question | Go to |
| --- | --- |
| What can I do, including outside the screens? | [Features](FEATURES.md) |
| What does each number represent? | [Domain](DOMAIN.md) |
| What happens next, including on failure? | [Workflows](WORKFLOWS.md) |
| Can I reproduce the result? | [Rules and worked examples](RULES.md) |
| What will I see and select? | [Screens](SCREENS.md) |
| Which tradeoffs were deliberate? | [Decisions](DECISIONS.md) |
| What needs a decision or more evidence? | [Backlog](BACKLOG.md) |

The [design principles and comparison promises](../../README.md#why) are what
any change should keep.

[Verification notes](../verification.md)
