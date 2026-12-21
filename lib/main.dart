import 'package:ethan_sync/ethan_sync.dart';
import 'package:finances/agent_api/finances_agent_api_routes.dart';
import 'package:finances/app_identity.dart';
import 'package:finances/ui/finance_navigation.dart';
import 'package:finances/data/sync/powersync_schema.dart';

void main() {
  SyncedAppLaunch(
    appName: AppIdentity.displayName,
    syncConfig: (preferences) =>
        buildFinancesSyncConfig(preferences: preferences),
    home: const FinanceNavigation(),
    beforeRunApp: (container) => AgentApiServer.startFromEnv(
      defaultPort: FinancesAgentApiRoutes.defaultPort,
      mountRoutes: FinancesAgentApiRoutes(container: container).mount,
    ),
  ).launch();
}
