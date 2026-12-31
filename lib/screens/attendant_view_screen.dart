import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/sale_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/duck_logo.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Screen 16 — Restricted Attendant View (Plum & Milk v3.0).
class AttendantViewScreen extends StatelessWidget {
  final StockStore store;
  final VoidCallback onOpenRecordSale;
  final ValueChanged<Sale> onOpenReceipt;

  const AttendantViewScreen({
    super.key,
    required this.store,
    required this.onOpenRecordSale,
    required this.onOpenReceipt,
  });

  @override
  Widget build(BuildContext context) {
    final List<Sale> mySales = store.salesForCurrentUser();
    final double myTotal = mySales
        .where((s) => !s.isVoided)
        .fold(0.0, (sum, s) => sum + s.totalRevenue);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Row(
            children: [
              const BrandMarkTile(size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Shop Overview', style: AppText.display(20)),
                    Text(
                      '${store.shopName} • ${store.currentUser.firstName}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const StatusPill(
                label: 'ATTENDANT',
                background: AppColors.milkWarm,
                textColor: AppColors.plumMid,
                borderColor: AppColors.borderStrong,
              ),
            ],
          ),
          const SizedBox(height: 14),
          SectionCard(
            color: AppColors.milkWarm,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  store.isOnline ? Icons.cloud_done_outlined : Icons.cloud_off,
                  size: 16,
                  color: store.isOnline ? AppColors.success : AppColors.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    store.pendingSyncCount > 0
                        ? '${store.connectionLabel} • ${store.pendingSyncCount} change(s) queued to sync'
                        : '${store.connectionLabel} • All changes synced',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: KpiCard(
                  label: "Today's Sales",
                  value: formatMoney(myTotal, store.currency, showDecimals: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KpiCard(
                  label: 'Items in Stock',
                  value: '${store.products.length} items',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!store.canViewCost)
            SectionCard(
              color: AppColors.milkWarm,
              borderColor: AppColors.borderStrong,
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
              child: const Column(
                children: [
                  Icon(Icons.lock_outline, size: 22, color: AppColors.plumMid),
                  SizedBox(height: 8),
                  Text(
                    'Cost & Profit Hidden',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.plum,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Managed by shop owner',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: onOpenRecordSale,
            icon: const Icon(Icons.point_of_sale_outlined, size: 18),
            label: const Text('Record Sale'),
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('MY RECENT SALES', style: AppText.microLabel()),
                const SizedBox(height: 10),
                if (mySales.isEmpty)
                  const Text(
                    'No sales recorded yet. Tap Record Sale above to start.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  )
                else
                  ...mySales.take(5).toList().asMap().entries.map((entry) {
                    final int idx = entry.key;
                    final Sale s = entry.value;
                    return Column(
                      children: [
                        if (idx > 0) const Divider(),
                        InkWell(
                          onTap: () => onOpenReceipt(s),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${s.receiptNo} • ${s.items.length} item(s)',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.plum,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        formatMoney(
                                          s.totalRevenue,
                                          store.currency,
                                        ),
                                        style: AppText.money(14),
                                      ),
                                    ],
                                  ),
                                ),
                                s.syncStatus == SyncStatus.pending
                                    ? StatusPill.pending()
                                    : StatusPill.synced(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
