import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Screen 03 — Live Inventory (Plum & Milk v3.0).
class InventoryScreen extends StatefulWidget {
  final StockStore store;
  final bool initialLowStockOnly;
  final ValueChanged<Product> onOpenProductDetail;
  final ValueChanged<String> onSelectProductForSale;
  final VoidCallback onOpenFileStock;

  const InventoryScreen({
    super.key,
    required this.store,
    this.initialLowStockOnly = false,
    required this.onOpenProductDetail,
    required this.onSelectProductForSale,
    required this.onOpenFileStock,
  });

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  late String _activeFilter;

  @override
  void initState() {
    super.initState();
    _activeFilter = widget.initialLowStockOnly ? 'LOW' : 'ALL';
  }

  @override
  void didUpdateWidget(covariant InventoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialLowStockOnly && !oldWidget.initialLowStockOnly) {
      setState(() => _activeFilter = 'LOW');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<Product> all = widget.store.products;
    final int lowCount = widget.store.lowStockProducts.length;
    final String query = _searchController.text.trim().toLowerCase();
    final CurrencyOption c = widget.store.currency;

    final List<String> cats = <String>{
      for (final Product p in all) p.category,
    }.toList()
      ..sort();

    final List<Product> filtered = all.where((Product p) {
      if (_activeFilter == 'LOW' && !p.isLowStock) return false;
      if (_activeFilter != 'ALL' &&
          _activeFilter != 'LOW' &&
          p.category != _activeFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      return p.name.toLowerCase().contains(query) ||
          p.sku.toLowerCase().contains(query) ||
          p.unitLabel.toLowerCase().contains(query);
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
                    Text('Live Inventory', style: AppText.display(20)),
                    Text(
                      '${all.length} products in stock',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.store.canRestock)
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  onTap: widget.onOpenFileStock,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.plum,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add, size: 15, color: AppColors.milk),
                        SizedBox(width: 4),
                        Text(
                          'File Stock',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.milk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              prefixIcon:
                  Icon(Icons.search, size: 20, color: AppColors.textHint),
              hintText: 'Search items, SKU, or unit...',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChipPill(
                  label: 'All (${all.length})',
                  active: _activeFilter == 'ALL',
                  onTap: () => setState(() => _activeFilter = 'ALL'),
                ),
                const SizedBox(width: 8),
                FilterChipPill(
                  label: 'Low Stock ($lowCount)',
                  active: _activeFilter == 'LOW',
                  isDanger: true,
                  onTap: () => setState(() => _activeFilter = 'LOW'),
                ),
                ...cats.map(
                  (String cat) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: FilterChipPill(
                      label: cat,
                      active: _activeFilter == cat,
                      onTap: () => setState(() => _activeFilter = cat),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (filtered.isEmpty)
            EmptyStateCard(
              icon: Icons.inventory_2_outlined,
              title: all.isEmpty ? 'No stock filed yet' : 'No matching items',
              subtitle: all.isEmpty
                  ? 'Add your first item with any measurement unit (paint, congo, kg, metre).'
                  : 'Try clearing your search or switching filters.',
              actionLabel: widget.store.canRestock && all.isEmpty
                  ? '+ File New Stock'
                  : null,
              onAction: widget.onOpenFileStock,
            )
          else
            ...filtered.map((Product p) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  onTap: () => widget.onOpenProductDetail(p),
                  child: SectionCard(
                    padding: const EdgeInsets.all(13),
                    child: Row(
                      children: [
                        InitialBadge(initials: p.initials, size: 42),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.plum,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                widget.store.canViewCost
                                    ? 'Cost ${formatMoney(p.costPrice, c)} • ${p.sku}'
                                    : '${p.sku} • ${p.category}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                  fontFeatures: AppText.tabular,
                                ),
                              ),
                              if (p.hasOversell) ...[
                                const SizedBox(height: 6),
                                StatusPill(
                                  label:
                                      'OVERSELL (-${formatQty(p.oversellDeficit)} ${p.unitLabel}) • AUDIT',
                                  background: AppColors.dangerSoft,
                                  textColor: AppColors.danger,
                                  borderColor: AppColors.dangerBorder,
                                ),
                              ] else if (p.isLowStock) ...[
                                const SizedBox(height: 6),
                                StatusPill.lowStock(),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatMoney(p.sellingPrice, c),
                              style: AppText.money(14),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              formatUnitDisplay(p.quantity, p.unitLabel),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: p.isLowStock
                                    ? AppColors.danger
                                    : AppColors.textSecondary,
                                fontFeatures: AppText.tabular,
                              ),
                            ),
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
