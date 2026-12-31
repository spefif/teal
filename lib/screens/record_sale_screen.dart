import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/sale_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Screen 04 — Record Sale (Plum & Milk v3.0): multi-item mixed-unit bill builder.
class RecordSaleScreen extends StatefulWidget {
  final StockStore store;
  final String? initialProductId;
  final VoidCallback onOpenFileStock;

  const RecordSaleScreen({
    super.key,
    required this.store,
    this.initialProductId,
    required this.onOpenFileStock,
  });

  @override
  State<RecordSaleScreen> createState() => _RecordSaleScreenState();
}

class _RecordSaleScreenState extends State<RecordSaleScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final String? initId = widget.initialProductId;
    if (initId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.store.addProductToBill(initId);
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _editExactQty(CartLine line) async {
    final TextEditingController ctrl =
        TextEditingController(text: formatQty(line.quantity));
    final double? nextQty = await showDialog<double>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: Text('${line.productName} (${line.unitLabel})'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Exact quantity (${line.unitLabel})',
              hintText: 'e.g., 2.5',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(
                double.tryParse(ctrl.text.trim()) ?? line.quantity,
              ),
              child: const Text('Update'),
            ),
          ],
        );
      },
    );
    ctrl.dispose();
    if (nextQty != null) {
      final bool ok = widget.store.setBillLineQty(line.productId, nextQty);
      if (!ok && mounted) {
        showAppSnack(
          context,
          'Only ${formatUnitDisplay(line.availableStock, line.unitLabel)} available in stock.',
          isError: true,
        );
      }
    }
  }

  Future<void> _openPickerSheet() async {
    final List<Product> products = widget.store.products;
    if (products.isEmpty) {
      widget.onOpenFileStock();
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.milkPure,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          builder: (_, ScrollController scrollCtrl) {
            return ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.all(18),
              children: [
                Text('Select item for bill', style: AppText.display(17)),
                const SizedBox(height: 12),
                ...products.map((Product p) {
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(vertical: 4),
                    leading: InitialBadge(initials: p.initials, size: 38),
                    title: Text(
                      p.name,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.plum,
                      ),
                    ),
                    subtitle: Text(
                      '${formatUnitDisplay(p.quantity, p.unitLabel)} • ${formatMoney(p.sellingPrice, widget.store.currency)}/${p.unitLabel}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                        fontFeatures: AppText.tabular,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.add_circle,
                      color: AppColors.plum,
                    ),
                    onTap: () {
                      final bool ok = widget.store.addProductToBill(p.id);
                      Navigator.of(ctx).pop();
                      if (!ok && mounted) {
                        showAppSnack(
                          context,
                          '${p.name} has reached its available stock limit (${formatUnitDisplay(p.quantity, p.unitLabel)}).',
                          isError: true,
                        );
                      }
                    },
                  );
                }),
              ],
            );
          },
        );
      },
    );
  }

  void _completeSale() {
    final Sale? sale = widget.store.commitRecordSale();
    if (sale == null) {
      showAppSnack(context, 'Select at least one item first.', isError: true);
      return;
    }
    showAppSnack(
      context,
      'Recorded ${sale.receiptNo} (${formatMoney(sale.totalRevenue, widget.store.currency)}) • Saved locally.',
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, _) {
        final StockStore store = widget.store;
        final CurrencyOption c = store.currency;
        final List<CartLine> lines = store.cartLines;

        return Scaffold(
          appBar: AppBar(
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Record Sale'),
                Text(
                  'Multi-item customer bill',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton.icon(
                onPressed: _openPickerSheet,
                icon: const Icon(Icons.add, size: 17, color: AppColors.plum),
                label: const Text(
                  'Add Item',
                  style: TextStyle(
                    color: AppColors.plum,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
                children: [
                  if (store.products.isNotEmpty) ...[
                    TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(
                          Icons.search,
                          size: 19,
                          color: AppColors.textHint,
                        ),
                        hintText: 'Quick add product by name or SKU...',
                      ),
                      onSubmitted: (String value) {
                        final Product? found =
                            store.findProductBySkuOrBarcode(value);
                        if (found != null) {
                          final bool ok = store.addProductToBill(found.id);
                          if (!ok) {
                            showAppSnack(
                              context,
                              '${found.name} is at its available stock limit.',
                              isError: true,
                            );
                          }
                          _searchController.clear();
                        } else {
                          showAppSnack(
                            context,
                            'No matching item found.',
                            isError: true,
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: store.products.take(6).map((Product p) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 7),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(AppRadii.pill),
                              onTap: () {
                                final bool ok = store.addProductToBill(p.id);
                                if (!ok) {
                                  showAppSnack(
                                    context,
                                    '${p.name} is at its available stock limit (${formatUnitDisplay(p.quantity, p.unitLabel)}).',
                                    isError: true,
                                  );
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.milkWarm,
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.pill),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Text(
                                  '+ ${p.name}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.plum,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (lines.isEmpty)
                    EmptyStateCard(
                      icon: Icons.point_of_sale_outlined,
                      title: 'No items in this bill yet',
                      subtitle:
                          'Tap any product above or pick from your catalog to build the customer bill together.',
                      actionLabel: 'Pick Items',
                      onAction: _openPickerSheet,
                    )
                  else ...[
                    ...lines.map((CartLine line) {
                      final double step = (line.unitLabel == 'pair' ||
                              line.unitLabel == 'piece')
                          ? 1.0
                          : 0.5;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SectionCard(
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      line.productName,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.plum,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    formatMoney(line.lineTotal, c),
                                    style: AppText.money(14.5),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      Icons.close,
                                      size: 16,
                                      color: AppColors.textMuted,
                                    ),
                                    onPressed: () =>
                                        store.removeBillLine(line.productId),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  _qtyButton(
                                    Icons.remove,
                                    () => store.setBillLineQty(
                                      line.productId,
                                      line.quantity - step,
                                    ),
                                  ),
                                  InkWell(
                                    borderRadius:
                                        BorderRadius.circular(AppRadii.sm),
                                    onTap: () => _editExactQty(line),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 5,
                                      ),
                                      child: Text(
                                        formatUnitDisplay(
                                          line.quantity,
                                          line.unitLabel,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.plum,
                                          fontFeatures: AppText.tabular,
                                        ),
                                      ),
                                    ),
                                  ),
                                  _qtyButton(
                                    Icons.add,
                                    () {
                                      final bool ok = store.setBillLineQty(
                                        line.productId,
                                        line.quantity + step,
                                      );
                                      if (!ok) {
                                        showAppSnack(
                                          context,
                                          'Max stock reached (${formatUnitDisplay(line.availableStock, line.unitLabel)}).',
                                          isError: true,
                                        );
                                      }
                                    },
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${formatMoney(line.unitPrice, c)}/${line.unitLabel} • ${formatQty(line.availableStock)} left',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted,
                                      fontFeatures: AppText.tabular,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 6),
                    const FieldLabel('Payment Method'),
                    Row(
                      children: PaymentMethod.values.map((PaymentMethod pm) {
                        final bool sel = store.cartPaymentMethod == pm;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: pm == PaymentMethod.posCard ? 0 : 8,
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(AppRadii.md),
                              onTap: () => store.setCartPaymentMethod(pm),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 11),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: sel
                                      ? AppColors.plum
                                      : AppColors.milkPure,
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.md),
                                  border: Border.all(
                                    color: sel
                                        ? AppColors.plum
                                        : AppColors.borderStrong,
                                  ),
                                ),
                                child: Text(
                                  pm.label,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: sel
                                        ? AppColors.milk
                                        : AppColors.plumDeep,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    // Executive Plum Live Bill Summary
                    SectionCard(
                      color: AppColors.plum,
                      borderColor: AppColors.plumElevated,
                      radius: AppRadii.lg,
                      elevated: true,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'LIVE BILL SUMMARY',
                            style: AppText.microLabel(
                              color: AppColors.milkMutedText,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _sumRow('Items', '${lines.length} product(s)'),
                          const SizedBox(height: 6),
                          _sumRow(
                            'Total Bill',
                            formatMoney(store.cartTotal, c, showDecimals: true),
                            bold: true,
                            valueSize: 16,
                          ),
                          if (store.canViewCost) ...[
                            const SizedBox(height: 6),
                            _sumRow(
                              'Cost of Goods',
                              formatMoney(
                                store.cartCost,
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
                            _sumRow(
                              'Net Gross Profit',
                              '${formatMoney(store.cartProfit, c, showDecimals: true, signed: true)} (${store.cartMarginPercent.toStringAsFixed(1)}%)',
                              bold: true,
                              valueColor: store.cartProfit >= 0
                                  ? AppColors.warmGold
                                  : AppColors.dangerBorder,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.terracotta,
                        foregroundColor: AppColors.milkPure,
                      ),
                      onPressed: _completeSale,
                      child: const Text('Record Sale & Deduct Stock'),
                    ),
                    const SizedBox(height: 10),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 14,
                          color: AppColors.success,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Saved locally • Auto-syncs when online',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.success,
                          ),
                        ),
                      ],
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

  Widget _qtyButton(IconData icon, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.sm),
      onTap: onTap,
      child: Container(
        width: 30,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.milkWarm,
          borderRadius: BorderRadius.circular(AppRadii.sm),
          border: Border.all(color: AppColors.borderStrong),
        ),
        child: Icon(icon, size: 15, color: AppColors.plum),
      ),
    );
  }

  Widget _sumRow(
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
            fontSize: 12,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: AppColors.milkMutedText,
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: valueSize,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor,
              fontFeatures: AppText.tabular,
            ),
          ),
        ),
      ],
    );
  }
}
