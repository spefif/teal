import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/sale_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Screen 08 — Profit Reports (Plum & Milk v3.0).
class ReportsScreen extends StatefulWidget {
  final StockStore store;
  const ReportsScreen({super.key, required this.store});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  int _days = 7;

  @override
  Widget build(BuildContext context) {
    final CurrencyOption c = widget.store.currency;
    final DateTime cutoff = DateTime.now().subtract(Duration(days: _days));
    final List<Sale> periodSales = widget.store.activeSales
        .where((s) => s.createdAt.isAfter(cutoff))
        .toList();

    final double revenue =
        periodSales.fold(0.0, (sum, s) => sum + s.totalRevenue);
    final double profit =
        periodSales.fold(0.0, (sum, s) => sum + s.totalProfit);
    final double margin = revenue <= 0 ? 0 : (profit / revenue) * 100;
    final Map<PaymentMethod, double> breakdown =
        widget.store.paymentBreakdown(days: _days);
    final List<MapEntry<String, double>> topItems =
        widget.store.topSellingRevenue(days: _days);

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Profit Reports'),
            Text(
              'Owner & Admin view',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.milkWarm,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    _periodTab('Today', 1),
                    _periodTab('7 Days', 7),
                    _periodTab('30 Days', 30),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SectionCard(
                color: AppColors.plum,
                borderColor: AppColors.plumElevated,
                radius: AppRadii.lg,
                elevated: true,
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'GROSS REVENUE',
                            style: AppText.microLabel(
                              color: AppColors.milkMutedText,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            formatMoney(revenue, c),
                            style: AppText.money(21, color: AppColors.milk),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 44,
                      color: AppColors.dividerOnDark,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'NET GROSS PROFIT',
                            style: AppText.microLabel(
                              color: AppColors.milkMutedText,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.store.canViewCost
                                ? formatMoney(profit, c)
                                : 'Hidden',
                            style: AppText.money(21, color: AppColors.warmGold),
                          ),
                          if (widget.store.canViewCost)
                            Text(
                              '${margin.toStringAsFixed(1)}% margin',
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppColors.milkMutedText,
                                fontFeatures: AppText.tabular,
                              ),
                            ),
                        ],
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
                    Text('PAYMENT BREAKDOWN', style: AppText.microLabel()),
                    const SizedBox(height: 14),
                    _barRow(
                      'Transfer',
                      breakdown[PaymentMethod.transfer] ?? 0,
                      revenue,
                      AppColors.plum,
                      c,
                    ),
                    const SizedBox(height: 14),
                    _barRow(
                      'Cash',
                      breakdown[PaymentMethod.cash] ?? 0,
                      revenue,
                      AppColors.plumMid,
                      c,
                    ),
                    const SizedBox(height: 14),
                    _barRow(
                      'POS Card',
                      breakdown[PaymentMethod.posCard] ?? 0,
                      revenue,
                      AppColors.terracotta,
                      c,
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
                    Text('TOP SELLING ITEMS', style: AppText.microLabel()),
                    const SizedBox(height: 10),
                    if (topItems.isEmpty)
                      const Text(
                        'No sales recorded in this period yet.',
                        style:
                            TextStyle(fontSize: 12, color: AppColors.textMuted),
                      )
                    else
                      ...topItems.take(5).toList().asMap().entries.map((entry) {
                        final int idx = entry.key;
                        final MapEntry<String, double> e = entry.value;
                        return Column(
                          children: [
                            if (idx > 0) const Divider(),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      e.key,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.plumDeep,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    formatMoney(e.value, c),
                                    style: AppText.money(13),
                                  ),
                                ],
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
        ),
      ),
    );
  }

  Widget _periodTab(String label, int days) {
    final bool active = _days == days;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.sm),
        onTap: () => setState(() => _days = days),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppColors.plum : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadii.sm),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.w700 : FontWeight.w600,
              color: active ? AppColors.milk : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _barRow(
    String label,
    double amount,
    double total,
    Color barColor,
    CurrencyOption c,
  ) {
    final double ratio = total <= 0 ? 0 : (amount / total).clamp(0.0, 1.0);
    final int pct = (ratio * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.plum,
              ),
            ),
            Text(
              '${formatMoney(amount, c)} • $pct%',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
                fontFeatures: AppText.tabular,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            backgroundColor: AppColors.milkWarm,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}
