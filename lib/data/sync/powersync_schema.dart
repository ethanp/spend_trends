import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/app_identity.dart';
import 'package:powersync/powersync.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mirrors [infra/finances] Postgres tables. PowerSync adds `id` automatically.
const Schema financesSchema = Schema([
  Table('accounts', [
    Column.text('external_id'),
    Column.text('name'),
    Column.text('currency'),
    Column.integer('balance_cents'),
    Column.integer('balance_as_of'),
    Column.text('conn_id'),
    Column.text('conn_name'),
    Column.integer('last_synced_at'),
    Column.text('status'),
    Column.text('status_message'),
    Column.text('user_label'),
    Column.text('conn_user_label'),
    Column.text('account_kind'),
    Column.text('belongs_to_account_id'),
    Column.text('tax_treatment'),
    Column.integer('tax_basis_cents'),
    Column.integer('tax_basis_as_of'),
  ]),
  Table('categories', [
    Column.text('name'),
    Column.integer('sort_order'),
    Column.integer('archived'),
    Column.text('color_token'),
    Column.text('conscious_spending_area'),
  ]),
  Table('transactions', [
    Column.text('account_id'),
    Column.text('external_id'),
    Column.integer('posted_at'),
    Column.integer('amount_cents'),
    Column.text('raw_description'),
    Column.text('normalized_merchant'),
    Column.integer('pending'),
    Column.text('category_id'),
    Column.text('category_rule_id'),
    Column.text('note'),
    Column.text('transaction_type'),
    Column.integer('excluded'),
    Column.text('recurring_series'),
    Column.integer('imported_at'),
    Column.integer('excluded_from_lifestyle_costs'),
  ]),
  Table('categorization_rules', [
    Column.text('match_type'),
    Column.text('pattern'),
    Column.text('category_id'),
    Column.text('account_id'),
    Column.text('note'),
    Column.integer('excludes_from_lifestyle_costs'),
  ]),
  Table('life_events', [
    Column.text('title'),
    Column.integer('started_on'),
    Column.integer('ended_on'),
    Column.text('note'),
    Column.text('kind'),
    Column.text('details_json'),
  ]),
  Table('sync_state', [Column.text('key'), Column.text('value')]),
  Table('simplefin_pulls', [
    Column.integer('started_at'),
    Column.integer('finished_at'),
    Column.text('kind'),
    Column.text('status'),
    Column.integer('account_count'),
    Column.integer('transaction_count'),
    Column.text('errors_json'),
  ]),
  Table('simplefin_pull_accounts', [
    Column.text('pull_id'),
    Column.text('account_id'),
    Column.text('account_external_id'),
    Column.text('conn_id'),
    Column.text('account_label'),
    Column.integer('transaction_count'),
    Column.text('status'),
    Column.text('error_message'),
  ]),
  Table('owned_assets', [
    Column.text('name'),
    Column.text('asset_kind'),
    Column.text('note'),
    Column.integer('sold_on'),
  ]),
  Table('owned_asset_valuations', [
    Column.text('owned_asset_id'),
    Column.integer('value_cents'),
    Column.integer('valued_on'),
  ]),
  Table('retirement_settings', [Column.text('settings_json')]),
  Table('retirement_scenarios', [
    Column.text('note'),
    Column.integer('fire_age'),
    Column.text('assumptions_json'),
    Column.integer('saved_on'),
  ]),
  Table('spending_verdicts', [
    Column.text('category_id'),
    Column.text('worth'),
    Column.text('note'),
    Column.integer('yearly_cents'),
    Column.integer('answered_on'),
  ]),
  Table('amazon_whole_foods_orders', [
    Column.text('ordered_on'),
    Column.integer('total_cents'),
    Column.text('recognized_by'),
    Column.text('whole_foods_line'),
    Column.text('labeled_transaction_ids'),
  ]),
  Table('amazon_order_reads', [
    Column.integer('started_at'),
    Column.integer('finished_at'),
    Column.text('outcome'),
    Column.integer('orders_on_amazon'),
    Column.integer('orders_read'),
  ]),
  Table('account_balance_snapshots', [
    Column.text('account_id'),
    Column.integer('balance_cents'),
    Column.integer('recorded_on'),
  ]),
  Table('imported_net_worth_days', [
    Column.integer('recorded_on'),
    Column.integer('net_worth_cents'),
  ]),
]);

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
}) => DotEnvSyncBootstrap.build(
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
