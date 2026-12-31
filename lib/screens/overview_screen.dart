import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/duck_logo.dart';
import 'package:stocklite/widgets/shared_widgets.dart';
import 'package:stocklite/widgets/weekly_chart.dart';

/// Screen 01 — Shop Overview (Plum & Milk v3.0 Owner & Admin view).
class OverviewScreen extends StatelessWidget {
  final StockStore store;
  final VoidCallback onOpenFileStock;
  final VoidCallback onOpenRecordSale;
  final VoidCallback onOpenLowStock;

  const OverviewScreen({
    super.key,
    required this.store,
    required this.onOpenFileStock,
    required this.onOpenRecordSale,
    required this.onOpenLowStock,
  });

  @override
  Widget build(BuildContext context) {
    final int lowCount = store.lowStockProducts.length;
    final double stockValue = store.totalStockValue;
    final double profit = store.totalGrossProfit;
    final double rev = store.totalRevenue;
    final WeeklySeriesData weekly = store.weeklyAnalytics();
    final double margin = rev <= 0 ? 0 : (profit / rev) * 100;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          // Brand Header Bar
          Row(
            children: [
              const BrandMarkTile(size: 40),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Shop Overview',
                      style: AppText.display(20),
                    ),
                    Text(
                      store.shopName,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              store.isOnline && store.pendingSyncCount == 0
                  ? StatusPill.online()
                  : StatusPill.offline(store.pendingSyncCount),
            ],
          ),
          const SizedBox(height: 16),

          // Executive Dark Plum Hero Financial Card
          SectionCard(
            color: AppColors.plum,
            borderColor: AppColors.plumElevated,
            radius: AppRadii.lg,
            elevated: true,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'TOTAL STOCK VALUE',
                      style: AppText.microLabel(color: AppColors.milkMutedText),
                    ),
                    if (store.canViewCost)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.plumElevated,
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          border: Border.all(color: AppColors.plumRimOnDark),
                        ),
                        child: Text(
                          '${margin.toStringAsFixed(1)}% avg margin',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.warmGold,
                            fontFeatures: AppText.tabular,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  formatMoney(stockValue, store.currency, showDecimals: false),
                  style: AppText.money(30, color: AppColors.milk),
                ),
                const SizedBox(height: 14),
                Container(height: 1, color: AppColors.dividerOnDark),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'GROSS PROFIT',
                            style: AppText.microLabel(
                              color: AppColors.milkMutedText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            store.canViewCost
                                ? formatMoney(profit, store.currency)
                                : 'Hidden',
                            style: AppText.money(
                              16,
                              color: AppColors.warmGold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 34,
                      color: AppColors.dividerOnDark,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'LOGGED REVENUE',
                            style: AppText.microLabel(
                              color: AppColors.milkMutedText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            formatMoney(rev, store.currency),
                            style: AppText.money(16, color: AppColors.milk),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Primary Quick Actions (Side-by-side above the fold)
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  onPressed: onOpenRecordSale,
                  icon: const Icon(Icons.point_of_sale_outlined, size: 18),
                  label: const Text('Record Sale'),
                ),
              ),
              if (store.canRestock) ...[
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: onOpenFileStock,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('File Stock'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),

          // Secondary KPI Pair
          Row(
            children: [
              Expanded(
                child: KpiCard(
                  label: 'Active Catalog',
                  value: '${store.products.length} items',
                  caption: 'Custom decimal units',
                  captionColor: AppColors.textMuted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KpiCard(
                  label: 'Low Stock',
                  value: '',
                  onTap: onOpenLowStock,
                  caption: lowCount > 0 ? 'Tap to review alerts' : 'All stocked',
                  captionColor:
                      lowCount > 0 ? AppColors.danger : AppColors.success,
                  trailing: StatusPill(
                    label: '$lowCount alerts',
                    background: lowCount > 0
                        ? AppColors.dangerSoft
                        : AppColors.successSoft,
                    textColor:
                        lowCount > 0 ? AppColors.danger : AppColors.success,
                    borderColor: lowCount > 0
                        ? AppColors.dangerBorder
                        : AppColors.successBorder,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Weekly Analytics Chart Card
          SectionCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Weekly Analytics',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.plum,
                        letterSpacing: -0.2,
                      ),
                    ),
                    Text(
                      'LAST 7 DAYS',
                      style: AppText.microLabel(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                WeeklyAnalyticsChart(
                  dayLabels: weekly.dayLabels,
                  revenuePoints: weekly.revenuePoints,
                  costPoints: weekly.costPoints,
                  showCost: store.canViewCost,
                  revenueLegend:
                      'Revenue (${formatMoney(weekly.totalRevenue, store.currency)})',
                  costLegend: store.canViewCost
                      ? 'Cost (${formatMoney(weekly.totalCost, store.currency)})'
                      : 'Cost (Hidden)',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
