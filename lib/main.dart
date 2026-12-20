import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/agent_api/finances_agent_api_routes.dart';
import 'package:finances/app_identity.dart';
import 'package:finances/ui/activity/activity_screen.dart';
import 'package:finances/ui/banks/banks_screen.dart';
import 'package:finances/ui/categories/categories_screen.dart';
import 'package:finances/ui/life_events/life_events_screen.dart';
import 'package:finances/ui/retirement/retirement_screen.dart';
import 'package:finances/ui/settings/settings_screen.dart';
import 'package:finances/ui/trends/trends_screen.dart';
import 'package:finances/data/sync/powersync_schema.dart';

const _mainTabs = <EMainTab>[
  EMainTab(icon: Icons.bar_chart, label: 'Trends', screen: TrendsScreen()),
  EMainTab(
    icon: Icons.trending_up,
    label: 'Retirement',
    screen: RetirementScreen(),
  ),
  EMainTab(icon: Icons.account_balance, label: 'Banks', screen: BanksScreen()),
  EMainTab(icon: Icons.flag, label: 'Life Events', screen: LifeEventsScreen()),
  EMainTab(icon: Icons.list, label: 'Activity', screen: ActivityScreen()),
  EMainTab(icon: Icons.label, label: 'Categories', screen: CategoriesScreen()),
  EMainTab(icon: Icons.settings, label: 'Settings', screen: SettingsScreen()),
];

void main() {
  SyncedAppLaunch(
    appName: AppIdentity.displayName,
    syncConfig: (preferences) =>
        buildFinancesSyncConfig(preferences: preferences),
    home: const EMainTabScreen(tabs: _mainTabs),
    beforeRunApp: (container) => AgentApiServer.startFromEnv(
      defaultPort: FinancesAgentApiRoutes.defaultPort,
      mountRoutes: FinancesAgentApiRoutes(container: container).mount,
    ),
  ).launch();
}
