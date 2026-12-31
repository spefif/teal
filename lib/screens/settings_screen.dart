import 'package:material_ui/material_ui.dart';
import 'package:stocklite/data/sync_queue.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/team_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Screen 12 — Real Supabase Sync & Settings (Plum & Milk v4.0).
/// Zero simulated online/offline controls and zero demo account switchers.
class SettingsScreen extends StatelessWidget {
  final StockStore store;
  final VoidCallback onOpenScan;
  final VoidCallback onOpenSuppliers;
  final VoidCallback onOpenReports;
  final VoidCallback onOpenTeam;
  final VoidCallback onOpenDevices;
  final VoidCallback onOpenFileStock;
  final VoidCallback onEditShopName;

  const SettingsScreen({
    super.key,
    required this.store,
    required this.onOpenScan,
    required this.onOpenSuppliers,
    required this.onOpenReports,
    required this.onOpenTeam,
    required this.onOpenDevices,
    required this.onOpenFileStock,
    required this.onEditShopName,
  });

  @override
  Widget build(BuildContext context) {
    final TeamMember user = store.currentUser;
    final DateTime? lastSync = store.lastSyncedAt;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
        children: [
          Text('Sync & Settings', style: AppText.display(20)),
          Text(
            '${store.shopName} • ${user.role.label}',
            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
          const SizedBox(height: 14),
          SectionCard(
            color: AppColors.plum,
            borderColor: AppColors.plumElevated,
            radius: AppRadii.lg,
            child: Row(
              children: [
                InitialBadge(
                  initials: user.initials,
                  size: 44,
                  background: AppColors.plumElevated,
                  textColor: AppColors.milk,
                  borderColor: AppColors.plumRimOnDark,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              user.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.milk,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusPill(
                            label: user.role.label,
                            background: AppColors.milk,
                            textColor: AppColors.plum,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        user.email.isNotEmpty ? user.email : user.accessSummary,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.milkMutedText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        store.fastVerifiedLocally
                            ? 'Encrypted on this device • Fast local unlock active'
                            : 'Verified with Supabase • Saved encrypted on device',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.warmGold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('SUPABASE BACKGROUND SYNC', style: AppText.microLabel()),
                const SizedBox(height: 6),
                Text(
                  store.isOnline
                      ? '● ${store.connectionLabel} • ${lastSync != null ? "Last synced ${formatTimeShort(lastSync)}" : "Ready to sync"}'
                      : '● Offline • Saving locally on device',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color:
                        store.isOnline ? AppColors.success : AppColors.warning,
                  ),
                ),
                const SizedBox(height: 10),
                _metaRow(
                  'Queued Changes:',
                  '${store.pendingSyncCount} item(s) waiting in outbox',
                ),
                const SizedBox(height: 5),
                _metaRow(
                  'Sync Mode:',
                  'Local-first • Silent background push',
                ),
                if (store.lastSyncError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    store.lastSyncError!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(40),
                  ),
                  onPressed: store.isSyncing
                      ? null
                      : () async {
                          final SyncResult res = await store.runBackgroundSync(
                            manualTrigger: true,
                          );
                          if (context.mounted) {
                            showAppSnack(
                              context,
                              res.message,
                              isError: !res.succeeded,
                            );
                          }
                        },
                  child: Text(
                    store.isSyncing ? 'Syncing in background...' : 'Sync Now',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TOOLS & SECURITY', style: AppText.microLabel()),
                const SizedBox(height: 6),
                _navRow('Scan & Lookup (SKU)', onOpenScan),
                if (store.canRestock) _navRow('File New Stock', onOpenFileStock),
                if (store.canManagePos)
                  _navRow('Suppliers & Purchase Orders', onOpenSuppliers),
                if (store.canViewReports)
                  _navRow('Profit & Margin Reports', onOpenReports),
                if (store.isAdminOrOwner)
                  _navRow(
                    'Devices & Login Locations (${store.activeDeviceSessions.length} active)',
                    onOpenDevices,
                  ),
                if (store.isAdminOrOwner)
                  _navRow(
                    'Team & Roles (${store.teamMembers.length} member(s))',
                    onOpenTeam,
                  ),
                if (store.isOwner)
                  _navRow('Shop Profile (${store.shopName})', onEditShopName),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Auto-Sync on Mobile Data',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.plumDeep,
                        ),
                      ),
                      AppToggle(
                        value: store.autoSyncOnMobileData,
                        onChanged: store.setAutoSyncOnMobileData,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (store.isOwner) ...[
            const SizedBox(height: 12),
            SectionCard(
              color: AppColors.milkWarm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Display Currency'),
                  Wrap(
                    spacing: 8,
                    children: CurrencyOption.values.map((CurrencyOption opt) {
                      final bool sel = store.currency == opt;
                      return FilterChipPill(
                        label: '${opt.symbol} ${opt.code}',
                        active: sel,
                        onTap: () => store.setCurrency(opt),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Center(
            child: TextButton(
              onPressed: () => store.signOut(),
              child: const Text(
                'Sign Out of This Device',
                style: TextStyle(
                  color: AppColors.danger,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaRow(String k, String v) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          k,
          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
        ),
        Flexible(
          child: Text(
            v,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.plum,
            ),
          ),
        ),
      ],
    );
  }

  Widget _navRow(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.plumDeep,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.textHint),
          ],
        ),
      ),
    );
  }
}
