import 'package:finances/app_identity.dart';
import 'package:finances/data/sync/powersync_schema.dart';
import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _log = ELogger('FinancesSync');

/// FK graph for upload ordering (table → tables it references).
const _fkDependencies = <String, Set<String>>{
  'accounts': {},
  'categories': {},
  'sync_state': {},
  'simplefin_pulls': {},
  'simplefin_pull_accounts': {'simplefin_pulls'},
  'life_events': {},
  'transactions': {'accounts', 'categories'},
  'categorization_rules': {'categories', 'accounts'},
};

/// Non-PK unique constraints for PostgREST `on_conflict`.
const _conflictColumns = <String, String>{
  'accounts': 'external_id',
  'transactions': 'account_id,external_id',
  'sync_state': 'key',
};

/// The app passes [preferences] (cached path under Application Support); the scheduled
/// bank pull on the home server passes its own [databasePath] and
/// [ConnectionSettings.oneShotRun].
SyncConfig buildFinancesSyncConfig({
  SharedPreferences? preferences,
  Future<String> Function()? databasePath,
  ConnectionSettings connection = const ConnectionSettings.alwaysOn(),
}) {
  return DotEnvSyncBootstrap.build(
    preferences: preferences,
    databasePath: databasePath,
    connection: connection,
    appName: AppIdentity.syncAppName,
    localDatabaseStem: AppIdentity.localDatabaseStem,
    powersyncPort: 8083,
    postgrestPort: 3006,
    schema: financesSchema,
    upload: UploadSettings(
      strategy: TieredBatchUploadStrategy(dependencies: _fkDependencies),
      conflictColumns: _conflictColumns,
    ),
    onSyncError: _log.warn,
  );
}
