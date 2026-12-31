import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/sale_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Screen 06 — Receipt Detail & Void/Restore Stock (Plum & Milk v3.0).
class ReceiptDetailScreen extends StatelessWidget {
  final StockStore store;
  final String saleId;

  const ReceiptDetailScreen({
    super.key,
    required this.store,
    required this.saleId,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (BuildContext context, _) {
        Sale? sale;
        for (final Sale s in store.sales) {
          if (s.id == saleId) {
            sale = s;
            break;
          }
        }
        if (sale == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Receipt')),
            body: const Center(child: Text('Receipt not found.')),
          );
        }
        final CurrencyOption c = store.currency;
        final Sale activeSale = sale;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Receipt ${activeSale.receiptNo}'),
                Text(
                  'Recorded by ${activeSale.recordedByName} • ${formatTimeShort(activeSale.createdAt)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: activeSale.syncStatus == SyncStatus.pending
                      ? StatusPill.pending()
                      : StatusPill.synced(),
                ),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                children: [
                  SectionCard(
                    color: AppColors.milkWarm,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 16,
                          color: AppColors.plumMid,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${activeSale.paymentMethod.label} • Saved locally on device',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('LINE ITEMS', style: AppText.microLabel()),
                        const SizedBox(height: 10),
                        ...activeSale.items.asMap().entries.map((entry) {
                          final int idx = entry.key;
                          final SaleItem item = entry.value;
                          return Column(
                            children: [
                              if (idx > 0)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 10),
                                  child: Divider(),
                                ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.productName,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.plum,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${formatUnitDisplay(item.quantitySold, item.unitLabel)} × ${formatMoney(item.unitPrice, c)}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.textMuted,
                                            fontFeatures: AppText.tabular,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    formatMoney(item.lineTotal, c),
                                    style: AppText.money(14),
                                  ),
                                ],
                              ),
                            ],
                          );
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    color: AppColors.plum,
                    borderColor: AppColors.plumElevated,
                    radius: AppRadii.lg,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _row(
                          'Total Paid',
                          formatMoney(
                            activeSale.totalRevenue,
                            c,
                            showDecimals: true,
                          ),
                          bold: true,
                          valueSize: 16,
                        ),
                        if (store.canViewCost) ...[
                          const SizedBox(height: 7),
                          _row(
                            'Cost of Goods',
                            formatMoney(
                              activeSale.totalCogs,
                              c,
                              showDecimals: true,
                            ),
                            valueColor: AppColors.milkMutedText,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Container(
                              height: 1,
                              color: AppColors.dividerOnDark,
                            ),
                          ),
                          _row(
                            'Gross Profit',
                            '${formatMoney(activeSale.totalProfit, c, showDecimals: true, signed: true)} (${activeSale.marginPercent.toStringAsFixed(1)}%)',
                            bold: true,
                            valueColor: AppColors.warmGold,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () => showAppSnack(
                      context,
                      'Receipt ${activeSale.receiptNo} ready to share.',
                    ),
                    child: const Text('Share Receipt'),
                  ),
                  if (store.canVoidSales && !activeSale.isVoided) ...[
                    const SizedBox(height: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        backgroundColor: AppColors.dangerSoft,
                        side: const BorderSide(color: AppColors.dangerBorder),
                      ),
                      onPressed: () {
                        store.voidSaleAndRestoreStock(activeSale.id);
                        showAppSnack(
                          context,
                          'Voided ${activeSale.receiptNo} & restored stock locally.',
                        );
                      },
                      child: const Text('Void & Restore Stock'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _row(
    String label,
    String value, {
    bool bold = false,
    double valueSize = 12.5,
    Color valueColor = AppColors.milk,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: AppColors.milkMutedText,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: valueSize,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            color: valueColor,
            fontFeatures: AppText.tabular,
          ),
        ),
      ],
    );
  }
}
