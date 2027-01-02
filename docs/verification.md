# Finances verification notes

The suites below passed during the initial review and the Recurring payments change. The snapshot check used a private December 21, 2026 export and checked ledger integrity. It cannot establish whether every subscription was detected. The navigation tests use fictional households at three widths. Other linked screenshots are component examples. Treat behavior outside the listed checks as inferred from source unless documented otherwise.

| Checked suite | Observable contract |
| --- | --- |
| [Recurring payments](../test/domain/transactions/recurring_payments_test.dart) · [Snapshot](../test/real_data/recurring_payments_real_data_test.dart) | Mixed schedules, price changes, expiry, transfers and distinct debit evidence |
| [Reconciliation](../test/domain/trends/spending_reconciliation_test.dart) | Money, equity, spending left out of the plan and Plan agree to the cent |
| [Rules](../test/domain/categories/rule_match_index_test.dart) | Match priority, retargeting, Leave out of plan and deletion |
| [Preview](../test/domain/retirement/spending_preview_test.dart) | Embedded expense, extra travel, shortfall and two more years |
| [Dining detail](../test/ui/trends/category_comparison_detail_test.dart) | Both explanations appear in the rendered detail |
| [More](../test/ui/more/more_screen_test.dart) | Each card's figures, what needs attention, the way back, and no More in the sidebar |
| [Household journeys and screenshots](../test/ui/trends/readme_screenshot_generator_test.dart) | Navigation, resize, cancellation and three widths |

Recheck from the repository root with these commands. The last includes the normally skipped image comparisons. Review any mismatches before updating images.

```sh
flutter test --no-pub test/domain/trends/spending_reconciliation_test.dart test/domain/categories/rule_match_index_test.dart test/domain/retirement/spending_preview_test.dart test/ui/trends/category_comparison_detail_test.dart
flutter test --no-pub test/domain/transactions/recurring_payments_test.dart test/real_data/recurring_payments_real_data_test.dart
flutter test --no-pub --run-skipped test/ui/trends/readme_screenshot_generator_test.dart
```

The December 29, 2026 revision of the [reading guide](product/PRODUCT.md) and the Life Events screen notes was checked against the screen source and the fixture Overview screenshot. No test run or device check was done for it.

The later change the same day (year in plan, worth-it answers, navigation) is
covered by [year in plan](../test/domain/retirement/year_in_plan_test.dart),
the dining detail test and regenerated screenshots. Migration 042 was applied to the
home server and PowerSync began replicating the table. Saving an answer in the
running app was not exercised.

## Open checks

Live token claims, partial outages, suggestion service availability, simultaneous edits, scheduled execution and native device appearance remain unverified. Disconnect and erase was not exercised. Its effect on other devices is unresolved.

## Traceability

| Product topic | Implementation and examples |
| --- | --- |
| [Reading guide](product/PRODUCT.md) | [owner's design principles](../README.md) |
| [Three views of the same money](product/DOMAIN.md) | [Rule control](../lib/ui/widgets/exclude_from_lifestyle_costs_switch.dart) |
| [Time and plans](product/DOMAIN.md) | [Accounts](../lib/domain/accounts/) · [Transactions](../lib/domain/transactions/transaction.dart) · [Asset examples](../test/domain/accounts/owned_asset_valuation_test.dart) · [Life plan](../lib/domain/retirement/life_plan.dart) · [Scenario examples](../test/domain/retirement/retirement_scenario_test.dart) |
| [5. Audit or maintain data with an agent](product/FEATURES.md) | [Navigation](../lib/ui/finance_navigation.dart) · [Historical series](../lib/ui/trends/trend_chart_catalog.dart) · [Agent operations](../lib/agent_api/) · [Access and categorization guidance](../AGENTS.md) · [Scheduled pull](../scheduled_bank_pull/README.md) |
| [Review upcoming payments](product/WORKFLOWS.md) | [Payment page](../lib/ui/recurring/recurring_payments_screen.dart) |
| [Connect, refresh and recover](product/WORKFLOWS.md) | [Pull](../lib/use_cases/simplefin_pull/pull_simplefin_transactions.dart) · [Window examples](../test/use_cases/simplefin_pull/simplefin_pull_windows_test.dart) · [Dropped pending charges](../test/use_cases/simplefin_pull/simplefin_dropped_holds_test.dart) · [Connection controls](../lib/ui/banks/banks_advanced_section.dart) · [Server](../scheduled_bank_pull/README.md) |
| [Fill gaps and remove duplicates](product/WORKFLOWS.md) | [CSV](../lib/use_cases/csv_import/csv_importer.dart) · [Duplicate examples](../test/use_cases/csv_import/remove_copilot_duplicates_test.dart) · [Empower imports](../lib/data/empower/) · [Import tests](../test/data/empower/) |
| [Reconcile a balance](product/WORKFLOWS.md) | [Account cases](../test/domain/accounts/) · [Assets](../lib/ui/owned_assets/) |
| [Investigate a change](product/WORKFLOWS.md) | [Navigation test](../test/ui/trends/readme_screenshot_generator_test.dart) · [Date controls](../lib/ui/trends/comparison_date_controls.dart) · [Life events](../lib/ui/life_events/) |
| [Correct a charge](product/WORKFLOWS.md) | [Filters](../lib/ui/activity/activity_visible_transactions.dart) · [Search tests](../test/ui/activity/activity_search_test.dart) · [Rule changes](../lib/use_cases/categories/categorizer.dart) · [Suggestions](../lib/ui/activity/suggest_categories_sheet.dart) |
| [Try a plan](product/WORKFLOWS.md) | [Options](../lib/ui/retirement/spending_options_table.dart) · [Preview logic](../lib/domain/retirement/spending_preview.dart) · [Scenario tests](../test/domain/retirement/retirement_scenario_test.dart) · [Scenario bar](../test/ui/retirement/scenario_bar_test.dart) |
| [Recurring payments](product/RULES.md) | [Detection](../lib/domain/transactions/recurring_payments.dart) · [Checked examples](../test/domain/transactions/recurring_payments_test.dart) · [Private snapshot checks](../test/real_data/recurring_payments_real_data_test.dart) |
| [Who wins a transaction?](product/RULES.md) | [Matching](../lib/domain/categories/rule_match_index.dart) · [Historical changes](../lib/domain/categories/rule_change_plan.dart) · [Merge](../lib/data/repositories/categories_repository.dart) · [Checked cases](../test/domain/categories/rule_match_index_test.dart) |
| [Whole Foods orders charged through Amazon](product/RULES.md) | [Matching](../lib/domain/amazon_orders/whole_foods_charge_matches.dart) · [Matching examples](../test/domain/amazon_orders/whole_foods_charge_matches_test.dart) · [Labeling](../test/use_cases/amazon_orders/label_whole_foods_charges_test.dart) · [Reminder](../test/ui/amazon_orders/amazon_orders_reminder_test.dart) · [Extension in Chrome](../amazon_order_reader/test/read_in_chrome.test.mjs) |
| [From postings to money left over](product/RULES.md) | [checked example](../test/domain/trends/spending_reconciliation_test.dart) |
| [From postings to money left over](product/RULES.md) | [Flows](../lib/domain/categories/cash_flow_breakdown.dart) · [Principal](../lib/domain/accounts/mortgage_principal.dart) · [Targets](../lib/domain/categories/conscious_spending_area.dart) · [Allocation](../lib/domain/categories/conscious_spending_numbers.dart) |
| [Which days count?](product/RULES.md) | [Dates](../lib/domain/trends/comparison_periods.dart) · [Coverage](../lib/domain/trends/spending_comparison.dart) · [Reconciliation](../lib/domain/trends/spending_history.dart) · [Date selection](../lib/ui/trends/spending_comparison_provider.dart) |
| [What repeats?](product/RULES.md) | [Detection](../lib/domain/trends/one_off_charges.dart) · [Reasons](../lib/domain/trends/repeating_difference.dart) · [Boundary examples](../test/domain/trends/spending_comparison_test.dart) |
| [Reading rates and balances](product/RULES.md) | [Pace](../lib/domain/trends/hann_annual_pace_kernel.dart) · [Monthly windows](../lib/domain/categories/category_spend_pace.dart) · [Prices](../lib/ui/trends/comparison_cash_flow.dart) · [Balance history](../lib/ui/trends/net_worth_trend.dart) |
| [Retirement in today's dollars](product/RULES.md) | [Starting point](../lib/domain/retirement/retirement_starting_point.dart) · [Defaults](../lib/domain/retirement/retirement_assumptions.dart) · [Projection](../lib/domain/retirement/retirement.dart) · [Age search](../lib/domain/retirement/planned_retirement_age.dart) · [Turning points](../lib/domain/retirement/retirement_turning_point.dart) · [Turning point examples](../test/domain/retirement/retirement_turning_point_test.dart) · [Chart dragging](../test/ui/retirement/retirement_chart_turning_points_test.dart) · [Draw order](../lib/domain/retirement/year_drawdown.dart) · [Roth comparison](../lib/domain/retirement/roth_conversion_comparison.dart) · [Checked verdicts](../test/domain/retirement/roth_tradeoff_test.dart) · [Tax examples](../test/domain/taxes/) · [Checked preview](../test/domain/retirement/spending_preview_test.dart) |
| [Existing design commitments](product/DECISIONS.md) | [Owner principles](../README.md) · [Principal](../lib/domain/accounts/mortgage_principal.dart) · [Note guidance](../AGENTS.md) · [Scheduled pull](../scheduled_bank_pull/README.md) |
| [What should the owner decide?](product/BACKLOG.md) | [Preview calculation](../lib/domain/retirement/spending_preview.dart) |
| [Discrepancies and risks](product/BACKLOG.md) | [disconnect control](../lib/ui/banks/banks_advanced_section.dart) · [delete operation](../lib/data/repositories/accounts_repository.dart) · [synced tables](../db/powersync.yaml) |
| [Discrepancies and risks](product/BACKLOG.md) | [Copilot's flag](../lib/domain/transactions/transaction.dart) · [monthly aggregation](../lib/data/repositories/transactions_repository.dart) · [cash flow](../lib/domain/categories/cash_flow_breakdown.dart) |
| [Discrepancies and risks](product/BACKLOG.md) | [Overview](../lib/ui/trends/spending_comparison_provider.dart) · [Plan](../lib/domain/retirement/retirement_starting_point.dart) |
| [Discrepancies and risks](product/BACKLOG.md) | [planned age](../lib/domain/retirement/planned_retirement_age.dart) · [earliest age search](../lib/domain/retirement/retirement.dart) |
| [Discrepancies and risks](product/BACKLOG.md) | [identity](../lib/use_cases/csv_import/csv_importer.dart) |
| [Activity](product/SCREENS.md) | [Screen](../lib/ui/activity/activity_screen.dart) |
| [Categories](product/SCREENS.md) | [Detail](../lib/ui/categories/category_detail_screen.dart) |
| [Life Events](product/SCREENS.md) | [Screen](../lib/ui/life_events/life_events_screen.dart) |
| [Settings](product/SCREENS.md) | [Screen](../lib/ui/settings/settings_screen.dart) |
