import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/sale_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Screen 05 — Sales Log & Background Outbox Status.
class SalesLogScreen extends StatefulWidget {
  final StockStore store;
  final ValueChanged<Sale> onOpenReceipt;

  const SalesLogScreen({
    super.key,
    required this.store,
    required this.onOpenReceipt,
  });

  @override
  State<SalesLogScreen> createState() => _SalesLogScreenState();
}

class _SalesLogScreenState extends State<SalesLogScreen> {
  String _filter = 'ALL';

  @override
  Widget build(BuildContext context) {
    final List<Sale> base = widget.store.salesForCurrentUser();
    final int pendingCount =
        base.where((Sale s) => s.syncStatus == SyncStatus.pending).length;

    final List<Sale> filtered = base.where((Sale s) {
      if (_filter == 'PENDING') return s.syncStatus == SyncStatus.pending;
      if (_filter == 'CASH') return s.paymentMethod == PaymentMethod.cash;
      if (_filter == 'TRANSFER') {
        return s.paymentMethod == PaymentMethod.transfer;
      }
      return true;
    }).toList();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Sales Log', style: AppText.display(20)),
                    Text(
                      '${base.length} receipt(s) recorded',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              pendingCount > 0
                  ? StatusPill(
                      label: '$pendingCount pending sync',
                      background: AppColors.warningSoft,
                      textColor: AppColors.warning,
                      borderColor: AppColors.warningBorder,
                    )
                  : StatusPill.synced(),
            ],
          ),
          const SizedBox(height: 12),
          SectionCard(
            color: AppColors.milkWarm,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.schedule, size: 15, color: AppColors.plumMid),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${widget.store.connectionLabel} • Sales save locally first and sync silently to Supabase',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChipPill(
                  label: 'All (${base.length})',
                  active: _filter == 'ALL',
                  onTap: () => setState(() => _filter = 'ALL'),
                ),
                const SizedBox(width: 8),
                FilterChipPill(
                  label: 'Pending ($pendingCount)',
                  active: _filter == 'PENDING',
                  onTap: () => setState(() => _filter = 'PENDING'),
                ),
                const SizedBox(width: 8),
                FilterChipPill(
                  label: 'Cash',
                  active: _filter == 'CASH',
                  onTap: () => setState(() => _filter = 'CASH'),
                ),
                const SizedBox(width: 8),
                FilterChipPill(
                  label: 'Transfer',
                  active: _filter == 'TRANSFER',
                  onTap: () => setState(() => _filter = 'TRANSFER'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (filtered.isEmpty)
            const EmptyStateCard(
              icon: Icons.receipt_long_outlined,
              title: 'No receipts yet',
              subtitle: 'Recorded sales appear here instantly—even offline.',
            )
          else
            ...filtered.map((Sale s) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  onTap: () => widget.onOpenReceipt(s),
                  child: SectionCard(
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${s.receiptNo} • ${s.items.length} item(s)${s.isVoided ? " • VOID" : ""}',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: s.isVoided
                                    ? AppColors.danger
                                    : AppColors.plum,
                                decoration: s.isVoided
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            Text(
                              formatMoney(
                                s.totalRevenue,
                                widget.store.currency,
                                showDecimals: true,
                              ),
                              style: AppText.money(14),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${s.recordedByName} • ${formatDateTimeShort(s.createdAt)} • ${s.paymentMethod.label}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                            s.syncStatus == SyncStatus.pending
                                ? StatusPill.pending()
                                : StatusPill.synced(),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
