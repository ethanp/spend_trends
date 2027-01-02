import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/app_identity.dart';
import 'package:finances/ui/banks/banks_advanced_section.dart';
import 'package:finances/ui/settings/copilot_import_tile.dart';
import 'package:finances/ui/settings/remove_duplicate_transactions_tile.dart';
import 'package:finances/ui/settings/settings_action_row.dart';
import 'package:finances/ui/settings/sync_status_tile.dart';

class const SettingsScreen({final VoidCallback? onBack})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: EAppHeader(
        title: 'Settings',
        leading: onBack == null
            ? const ESyncPhaseIcon()
            : BackButton(onPressed: onBack),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        bottom: false,
        child: EPageList(
          padding: const EdgeInsets.fromLTRB(
            ELayout.spaceLg,
            ELayout.spaceMd,
            ELayout.spaceLg,
            32,
          ),
          children: [
            EReadableMeasure(
              maxWidth: ELayout.contentMaxWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BanksAdvancedSection(),
                  ELayout.vSpace.xl,
                  const SyncStatusTile(),
                  ELayout.vSpace.xl,
                  const ESettingsSection(
                    title: 'Copilot migration',
                    children: [
                      ESettingsRowGroup(
                        children: [
                          CopilotImportTile(),
                          RemoveDuplicateTransactionsTile(),
                        ],
                      ),
                    ],
                  ),
                  ELayout.vSpace.xl,
                  ESettingsSection(
                    title: 'Diagnostics',
                    children: [
                      ESettingsRowGroup(
                        children: [
                          EAppLogRow(
                            eyebrow: AppIdentity.displayName,
                            accent: SettingsSectionStyle.sync.accent,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
