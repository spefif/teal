import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Screen 13 — Product Detail (Plum & Milk v3.0).
class ProductDetailScreen extends StatelessWidget {
  final StockStore store;
  final String productId;
  final VoidCallback onRecordSale;

  const ProductDetailScreen({
    super.key,
    required this.store,
    required this.productId,
    required this.onRecordSale,
  });

  Future<void> _showRestockDialog(BuildContext context, Product p) async {
    final TextEditingController ctrl = TextEditingController();
    final double? addQty = await showDialog<double>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: Text('Restock ${p.name}'),
          content: TextField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Quantity to add (${p.unitLabel})',
              hintText: 'e.g., 10.5',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                final double v = double.tryParse(ctrl.text.trim()) ?? 0;
                Navigator.of(ctx).pop(v > 0 ? v : null);
              },
              child: const Text('Add Stock'),
            ),
          ],
        );
      },
    );
    ctrl.dispose();
    if (addQty != null && addQty > 0) {
      store.restockProduct(p.id, addQty);
      if (context.mounted) {
        showAppSnack(
          context,
          'Added ${formatUnitDisplay(addQty, p.unitLabel)} to ${p.name}.',
        );
      }
    }
  }

  Future<void> _showEditDialog(BuildContext context, Product p) async {
    final TextEditingController nameCtrl = TextEditingController(text: p.name);
    final TextEditingController sellCtrl =
        TextEditingController(text: formatQty(p.sellingPrice));
    final TextEditingController costCtrl =
        TextEditingController(text: formatQty(p.costPrice));
    final TextEditingController thrCtrl =
        TextEditingController(text: formatQty(p.lowStockThreshold));

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('Edit Item Details'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Product Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: costCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Cost Price (${store.currency.symbol})',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: sellCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Selling Price (${store.currency.symbol})',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: thrCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Low-Stock Threshold (${p.unitLabel})',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (saved == true) {
      store.updateProduct(
        p.copyWith(
          name: nameCtrl.text.trim().isEmpty ? p.name : nameCtrl.text.trim(),
          costPrice: double.tryParse(costCtrl.text.trim()) ?? p.costPrice,
          sellingPrice: double.tryParse(sellCtrl.text.trim()) ?? p.sellingPrice,
          lowStockThreshold:
              double.tryParse(thrCtrl.text.trim()) ?? p.lowStockThreshold,
        ),
      );
      if (context.mounted) {
        showAppSnack(context, 'Updated item details.');
      }
    }
    nameCtrl.dispose();
    sellCtrl.dispose();
    costCtrl.dispose();
    thrCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (BuildContext context, _) {
        final Product? p = store.findProductById(productId);
        if (p == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Product Detail')),
            body: const Center(child: Text('Product not found.')),
          );
        }
        final CurrencyOption c = store.currency;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name),
                Text(
                  '${p.sku} • ${p.category}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            actions: [
              if (p.isLowStock)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Center(child: StatusPill.lowStock()),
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
                    color: AppColors.plum,
                    borderColor: AppColors.plumElevated,
                    radius: AppRadii.lg,
                    elevated: true,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        InitialBadge(
                          initials: p.initials,
                          size: 48,
                          background: AppColors.plumElevated,
                          textColor: AppColors.milk,
                          borderColor: AppColors.plumRimOnDark,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${formatMoney(p.sellingPrice, c)} / ${p.unitLabel}',
                                style: AppText.money(20, color: AppColors.milk),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                store.canViewCost
                                    ? 'Cost ${formatMoney(p.costPrice, c)} • +${p.markupPercent.toStringAsFixed(1)}% markup'
                                    : 'Unit price • Decimals allowed',
                                style: const TextStyle(
                                  fontSize: 12,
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
                  const SizedBox(height: 12),
                  SectionCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('STOCK LEVEL', style: AppText.microLabel()),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              formatUnitDisplay(p.quantity, p.unitLabel),
                              style: AppText.money(
                                24,
                                color: p.isLowStock
                                    ? AppColors.danger
                                    : AppColors.plum,
                              ),
                            ),
                            Text(
                              'Alert ≤ ${formatUnitDisplay(p.lowStockThreshold, p.unitLabel)}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textMuted,
                                fontFeatures: AppText.tabular,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          child: LinearProgressIndicator(
                            value: p.stockRatio,
                            minHeight: 8,
                            backgroundColor: AppColors.milkWarm,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              p.isLowStock ? AppColors.danger : AppColors.plum,
                            ),
                          ),
                        ),
                        if (p.hasOversell) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.dangerSoft,
                              borderRadius: BorderRadius.circular(AppRadii.sm),
                              border: Border.all(color: AppColors.dangerBorder),
                            ),
                            child: Text(
                              'Offline oversell detected: ${formatUnitDisplay(p.oversellDeficit, p.unitLabel)} sold beyond recorded stock across devices. Restock or recount to clear.',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.danger,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (store.canRestock) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _showRestockDialog(context, p),
                            child: const Text('Restock'),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: ElevatedButton(
                          onPressed: onRecordSale,
                          child: const Text('Record Sale'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ITEM DETAILS', style: AppText.microLabel()),
                        const SizedBox(height: 10),
                        _detailRow('Measurement Unit', p.unitLabel),
                        const Divider(),
                        _detailRow('Supplier', p.supplierName),
                        const Divider(),
                        _detailRow(
                          'Last Restocked',
                          formatDateShort(p.lastRestockedAt),
                        ),
                        const Divider(),
                        _detailRow('Decimal Quantities', 'Allowed'),
                      ],
                    ),
                  ),
                  if (store.isAdminOrOwner) ...[
                    const SizedBox(height: 18),
                    OutlinedButton(
                      onPressed: () => _showEditDialog(context, p),
                      child: const Text('Edit Item Details'),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: TextButton(
                        onPressed: () {
                          store.archiveProduct(p.id);
                          showAppSnack(context, 'Archived ${p.name}.');
                          Navigator.of(context).pop();
                        },
                        child: const Text(
                          'Archive Product',
                          style: TextStyle(
                            color: AppColors.danger,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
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

  Widget _detailRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            k,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          Text(
            v,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.plum,
            ),
          ),
        ],
      ),
    );
  }
}
