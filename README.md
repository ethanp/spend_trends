# Finances

[Functional specification](docs/product/PRODUCT.md) · [Screen guide](docs/product/SCREENS.md)

## Why

**I want to use money thoughtfully to maximize life.** That means making sure the money coming in holds up against the money going out, judged against a financial plan, and understanding how the cost of living my life changes so I can choose where money buys me more enjoyment and more freedom. I want to enjoy the years I spend working toward financial independence, too.

Suppose I spent $2,400 more on dining out this year. Was it one memorable trip, or has dinner out become a weekly ritual? Only one of those changes what an ordinary year costs me. And if that weekly dinner is the time I most look forward to with my wife, I might happily spend the money again.

Finances should make it easy to see what changed, understand why, and decide for myself whether it was worth it.

## How that guides design

- **Start with money in against money out, beside the plan.** Neither number means much alone: what matters is whether the gap between them gets the plan where it needs to go. Judge it over years, not this month.
- **Explain what changed.** Keep one-off purchases visible and make it easy to tell them apart from recurring costs.
- **Make it inviting to follow a question.** Let me go from a change in total spending to the category behind it and the individual purchases that explain it, without losing the original comparison.
- **Leave the judgment to me.** Show the size and direction of a change. Coloring every increase red or celebrating every decrease would answer a question only I can answer.
- **Keep upkeep small.** Automate imports and reuse categorization decisions. Ask for my attention when a correction would change what I take away from a trend.

When deciding what to add, emphasize, or remove, ask **what will I understand about my life after using this, and what might I choose differently?**

## What comparisons promise

Keep these true when changing Overview, Explore or Plan.

- Money in is take-home pay plus payroll contributions. Money out is spending, costs left out of the plan included, less the mortgage principal that becomes home equity. What is left over is what went to investments, equity and cash.
- The money in and out chart smooths both lines with a centered kernel, because pay and spending are spiky. A posting counts in full on the day it lands, so the newest values move with today's money. The last six months are dashed, and money in there can dip between paychecks. The headline stays on actual postings.
- Totals and category changes come from the same entries and reconcile to the cent.
- Lifestyle costs, excluded costs, principal paid into home equity, investments, transfers and savings stay distinct. An excluded cost is not assumed to be a home improvement. Unclassified spending still counts.
- Actual postings stay apart from smoothed estimates. Unequal periods show a common annual rate, labeled, beside actual totals.
- Incomplete history or a change in which accounts contributed is flagged, and no change is claimed. The Overview's
  year columns mark only an empty month, since cards and jobs change over years.
- Charges show what was paid, not a visit count, a permanent habit or how much something was enjoyed.
- Inflation adjustment uses only a published price series with a stated base date, never a forecast, and nominal dollars stay available.
- A Plan preview never changes the saved plan.
- Committed fixtures and screenshots use made-up households, never real accounts or amounts.

The acceptance example is a household whose dining rises $2,400, once from a single trip and once from two extra charges a month. The first drill-down from either must tell them apart.

## What it does

Finances is a personal spending analysis app for macOS and iPhone.

- **Overview** shows a column for each year, what was left over above the axis and what was spent below it, what the year means for the plan, how money in and out moved over time, and the retirement plan chart, with the FIRE age in the top bar. The default comparison uses the last 365 days of bank history and the 365 days before them, and says so when that history stops short of today.
- **What changed**, on Explore, splits each category into what repeats and what was one-off, and lists the one-off charges by name ([how](docs/what_changed.md)).
- **Explore** ranks what changed follows a change down to charges and refunds, and keeps your answer to whether it was worth it. Choose dates, compare life chapters, or select an event on the chart. The history line estimates a smoothed pace. The comparison uses actual postings, with a common annual rate for periods of different lengths.
- **Plan** shows how a temporary expense, a lasting change in spending, or two more working years would affect the retirement projection. Previewing a choice leaves the saved plan intact.
- **Activity** lets you check and correct transactions. Open it from a comparison to stay within those dates, or use the main tab for the full history.
- **Recurring** lists likely recurring payments across accounts, including rent, subscriptions, utilities and loan payments. Expand a row to check the charges behind the estimate.
- **Keep history categorized without babysitting every swipe** — assign a merchant once, add “contains” rules, merge duplicate categories, and optionally let the home-server LLM suggest labels for unknowns.
- **Pull in real bank activity** — connect via [SimpleFIN Bridge](https://beta-bridge.simplefin.org/) for ongoing sync, or load past exports (Copilot CSV / generic CSV) when you need history a bank connection doesn’t cover.
- **Use the same picture on Mac and iPhone** — local PowerSync store syncs to home-server Postgres so categorization and trends stay shared across devices.

Use **More** on iPhone or the sidebar on Mac for Recurring, Banks, Categories and Settings.

Historical purchasing power uses the [BLS monthly US CPI-U, all items, via FRED](https://fred.stlouisfed.org/series/CPIAUCNS). The bundled series spans January 2021 through November 2026. October 2025 has no observation. Comparisons without full price coverage retain nominal dollars.

### Screenshots

![Overview on Mac](screenshots/overview_1512.png)

The same $2,400 increase in dining can come from one trip or two additional charges every month.

| One trip | Two extra charges a month |
| --- | --- |
| ![Trip](screenshots/explore_trip_430.png) | ![Monthly](screenshots/explore_monthly_430.png) |

Regenerate from fixtures (skipped in plain `flutter test`):

```bash
flutter test --run-skipped --update-goldens -t readme-screenshot
```

## How it works

```
SimpleFIN Bridge ──HTTP──► App (claim + /accounts)
                              │
                              ▼
              PowerSync DB (spend_trends_powersync.db)
                              │
              ┌───────────────┼───────────────┐
              ▼               ▼               ▼
        Overview & Explore   Activity      Plan
                              │
                    ethan_sync ↔ Postgres
                    optional: llm-proxy
```

1. Buy SimpleFIN Bridge (~$15/yr) and create a Setup Token in their UI.
2. Set `POWERSYNC_JWT_SECRET` in `.env` and the home-server hosts in `../ethan_sync/home_server.env` (required), then run the app.
3. In **Banks**, paste the Setup Token and choose **Connect**. The app claims an Access URL (`https://user:pass@…/simplefin`), saves it to keychain, and you should also put it in `.env` as `SIMPLEFIN_ACCESS_URL` so it survives reinstall.
4. Sync (or import) loads transactions into PowerSync. Choosing a category creates or updates a rule that can change earlier matches.
5. Lifestyle cost deducts excluded spending and principal that builds home equity from spending. Transfers and investments stay separate. Changes upload via PostgREST and download on other devices.

## Code layout

Four layers, each grouped by subject inside (`accounts/`, `categories/`, …):

| Dir | Role |
|-----|------|
| `domain/` | Plain Dart models and rules: transactions, categories, accounts, trend math, retirement. No Flutter, Riverpod, or database. |
| `use_cases/` | Operations that change data: categorize, SimpleFIN pull, CSV import, manual balances, retirement assumptions. |
| `data/` | PowerSync repositories + their read providers, SimpleFIN client, Copilot CSV / Empower parsers, LLM prompt. |
| `ui/` | One folder per tab (`activity/`, `banks/`, `trends/`, …) plus `widgets/` and `theme/`. |
| `agent_api/` | Loopback HTTP API for agent categorization audits (macOS). |
| `scheduled/` | The daily bank pull the home server runs headless (see `scheduled_bank_pull/README.md`). |

Dependencies point one way: `ui`, `agent_api`, and `scheduled` → `use_cases` → `domain`;
anything but `domain` may use `data`. `test/layer_dependencies_test.dart`
fails on an import that breaks this. `test/` mirrors `lib/`.

## Setup

Keep bank Access URLs, Setup Tokens, JWT secrets, and LLM tokens out of git. Use the local `.env` (gitignored) and the device keychain.

Sibling path packages (same layout as your other Flutter apps):

- `../ethan_utils`
- `../ethan_sync`
- `../ethan_ui`

```bash
cd ~/code/my-code/Active/Flutter/finances
cp .env.example .env
# Required: POWERSYNC_JWT_SECRET (hosts: ../ethan_sync/home_server.env)
# Optional: SIMPLEFIN_ACCESS_URL (after first Connect), LLM_APP_SECRET
flutter pub get
flutter run -d macos
# or
flutter run -d iphone
```

### `.env` keys

| Key | Required | Purpose |
|-----|----------|---------|
| `POWERSYNC_JWT_SECRET` | Yes | ethan_sync JWT (raw secret; infra `FINANCES_POWERSYNC_JWT_KEY` is its base64url form) |
| `SIMPLEFIN_ACCESS_URL` | After claim | Claimed Access URL (not Setup Token) |
| `LLM_APP_NAME` | Optional | Usually `spend_trends` |
| `LLM_APP_SECRET` | Optional | Must match infra `LLM_SPEND_TRENDS_SECRET` |
| `AGENT_API_TOKEN` | Optional | Turns on the agent API (macOS); any random string |
| `AGENT_API_PORT` | Optional | Agent API port, default `8791` |

`.env` is gitignored and listed as a Flutter asset (same pattern as your other apps). Keep real values only on your machine.

## Agent API

While the macOS app is open, it serves a loopback-only HTTP API on
`127.0.0.1:$AGENT_API_PORT` so a local agent can audit and adjust
categorization. A hot restart can leave that port stuck on a dead listener;
the app then binds a free port and writes the one it serves on to
`~/Library/Application Support/com.ethan.spend_trends/agent_api_port`, which
`scripts/agent_api` and the `finances` MCP server
(`scripts/finances_mcp.mjs`, registered in the workspace `.mcp.json`)
read. Agents use the MCP tools (`get_context`, `get_retirement`,
`plan_rules`, `apply_rules`, `request`, …). Routes call the same repositories and `Categorizer` the UI
uses; writes go through PowerSync and sync to other devices. Every route
except `/health` needs `Authorization: Bearer $AGENT_API_TOKEN`.

```bash
scripts/agent_api GET /context
scripts/agent_api GET '/transactions/totals?groupBy=merchant&area=fixedCosts&since=2026-01-01'
scripts/agent_api POST /transactions/notes '{"query":{"search":"cinco mud","since":"2026-01-01"},"note":"Old house utility","dryRun":true}'
```

Start with `GET /context`. It returns a guide to category roles, rules,
conscious spending areas, lifestyle costs, every category with counts and
trailing-year spend, accounts, and the full endpoint list (the source of
truth; this table is a map).

| Need | Endpoint |
|------|----------|
| Find rows | `GET /transactions` with any of `ids`, `category`, `area`, `account`, `accountKind`, `rule`, `search`, `note`, `hasNote`, `excludedFromLifestyleCosts`, `since`, `until`, `minAmountCents`, `maxAmountCents`, `direction` (lists comma-separated) |
| Total them | `GET /transactions/totals?groupBy=category\|area\|merchant\|account\|accountKind\|month\|rule` plus the same filters |
| Where a window's pay went | `GET /cash-flow?since=&until=`, and `GET /conscious-spending` (the dashboard card) |
| Balance history | `GET /accounts/<id>/balances?every=month\|day` |
| Note many rows | `POST /transactions/notes {ids \| query, note, mode, dryRun}`; re-runs rules once, so a contains rule on the note phrase takes them |
| Rules | `GET /rules?search=&category=`, `POST /rules/plan` (dry run), `POST /rules`, `PATCH`/`DELETE /rules/<id>` |
| Duplicate imports | `GET /duplicates` (preview), `POST /duplicates/remove {linked, sameAccount}` |
| Categories, groups | `GET /categories`, `POST /categories`, `PATCH /categories/<id>`, `POST /categories/<id>/merge`, `POST /groups` |
| Banks, accounts, imports | `POST /banks/pull`, `PATCH /accounts/<id>`, `POST /accounts/manual`, `POST /accounts`, `POST /transactions/import` |
| Empower history | `GET`/`POST /imports/empower`, `POST /imports/empower/tax-basis`; the pull itself is in [docs/empower_transactions_pull.md](docs/empower_transactions_pull.md) |
| Retirement | `GET /retirement`, `PATCH /retirement/assumptions` |

Writes that delete or rewrite rows take a dry run or preview first; use it.

## Infra

Server schema lives in this repo under `db/` and syncs to `../../infra/finances/` for Docker mounts (PowerSync **8083**, PostgREST **3006**). Register `LLM_SPEND_TRENDS_SECRET` on the shared llm-proxy for category suggestions.

## Icon

Source art: `assets/icon/app_icon.png`. Refresh platform assets with:

```bash
dart run flutter_launcher_icons
```

## Platforms

- **macOS** — primary; sandbox off for keychain + network (see Runner entitlements).
- **iOS** — supported.
- **Android** — not a target (personal Apple-device app).
