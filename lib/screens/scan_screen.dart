import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Screen 10 — Barcode & SKU Lookup (100% live catalog lookup).
class ScanScreen extends StatefulWidget {
  final StockStore store;
  final ValueChanged<String> onOpenSaleForProduct;
  final ValueChanged<Product> onOpenProductDetail;

  const ScanScreen({
    super.key,
    required this.store,
    required this.onOpenSaleForProduct,
    required this.onOpenProductDetail,
  });

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final TextEditingController _skuController = TextEditingController();
  Product? _matched;

  @override
  void dispose() {
    _skuController.dispose();
    super.dispose();
  }

  void _lookup(String query) {
    final Product? found = widget.store.findProductBySkuOrBarcode(query);
    setState(() => _matched = found);
    if (found == null) {
      showAppSnack(context, 'No item found for "$query".', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Product? item = _matched;

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Scan & Lookup'),
            Text(
              'Enter SKU, barcode, or item name',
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
                height: 220,
                decoration: BoxDecoration(
                  color: AppColors.milkWarm,
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                  border: Border.all(color: AppColors.borderStrong),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Positioned.fill(
                      child: Padding(
                        padding: EdgeInsets.all(22),
                        child: CustomPaint(painter: _ScannerBracketPainter()),
                      ),
                    ),
                    const Divider(
                      color: AppColors.plum,
                      thickness: 1.5,
                      height: 1.5,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.plum,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                      child: Text(
                        item != null
                            ? '${item.sku} • Matched'
                            : 'Ready to scan or type SKU',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.milk,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _skuController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  prefixIcon:
                      Icon(Icons.search, size: 19, color: AppColors.textHint),
                  hintText: 'Type SKU, barcode, or product name...',
                ),
                onSubmitted: _lookup,
              ),
              if (item != null) ...[
                const SizedBox(height: 14),
                SectionCard(
                  child: Row(
                    children: [
                      InitialBadge(initials: item.initials),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.plum,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${formatUnitDisplay(item.quantity, item.unitLabel)} in stock • ${formatMoney(item.sellingPrice, widget.store.currency)} / ${item.unitLabel}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textMuted,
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
                ElevatedButton(
                  onPressed: () => widget.onOpenSaleForProduct(item.id),
                  child: const Text('Record Sale'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => widget.onOpenProductDetail(item),
                  child: const Text('View Inventory Details'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ScannerBracketPainter extends CustomPainter {
  const _ScannerBracketPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = AppColors.plum
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const double len = 28;
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, 0)
        ..lineTo(len, 0),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, len),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - len)
        ..lineTo(0, size.height)
        ..lineTo(len, size.height),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, size.height)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width, size.height - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
