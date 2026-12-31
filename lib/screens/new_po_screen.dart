import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/supplier_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';
import 'package:stocklite/widgets/unit_selector.dart';

/// Screen 14 — New Purchase Order (100% dynamic fields).
class NewPoScreen extends StatefulWidget {
  final StockStore store;
  const NewPoScreen({super.key, required this.store});

  @override
  State<NewPoScreen> createState() => _NewPoScreenState();
}

class _NewPoScreenState extends State<NewPoScreen> {
  final TextEditingController _qtyController = TextEditingController();
  final TextEditingController _costController = TextEditingController();
  late final TextEditingController _etaController;
  final TextEditingController _unitController =
      TextEditingController(text: 'piece');

  Supplier? _selectedSupplier;
  Product? _selectedProduct;
  String _unit = 'piece';

  @override
  void initState() {
    super.initState();
    _etaController = TextEditingController(
      text: formatDateShort(DateTime.now().add(const Duration(days: 3))),
    );
    if (widget.store.suppliers.isNotEmpty) {
      _selectedSupplier = widget.store.suppliers.first;
    }
    if (widget.store.products.isNotEmpty) {
      _selectedProduct = widget.store.products.first;
      _unit = _selectedProduct!.unitLabel;
      _unitController.text = _unit;
      _costController.text = formatQty(_selectedProduct!.costPrice);
    }
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _costController.dispose();
    _etaController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  Future<void> _addSupplierInline() async {
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController phoneCtrl = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Add Supplier'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Supplier Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone (Optional)'),
            ),
          ],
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
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final Supplier added = widget.store.addSupplier(
        name: nameCtrl.text,
        phone: phoneCtrl.text,
      );
      setState(() => _selectedSupplier = added);
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  void _save() {
    final Supplier? sup = _selectedSupplier;
    final Product? prod = _selectedProduct;
    final double qty = double.tryParse(_qtyController.text.trim()) ?? 0;
    final double cost = double.tryParse(_costController.text.trim()) ?? 0;
    if (sup == null || prod == null || qty <= 0) {
      showAppSnack(
        context,
        'Choose a supplier, product, and quantity > 0.',
        isError: true,
      );
      return;
    }
    widget.store.createPurchaseOrder(
      supplier: sup,
      product: prod,
      unitLabel: _unit,
      qtyOrdered: qty,
      unitCost: cost,
      etaLabel: _etaController.text,
    );
    showAppSnack(context, 'Purchase order saved locally & queued for sync.');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final CurrencyOption c = widget.store.currency;
    final double qty = double.tryParse(_qtyController.text.trim()) ?? 0;
    final double cost = double.tryParse(_costController.text.trim()) ?? 0;
    final double totalCost = qty * cost;
    final double currentStock = _selectedProduct?.quantity ?? 0;
    final double afterReceipt = currentStock + qty;

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('New Purchase Order'),
            Text(
              'Restock from supplier',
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const FieldLabel('Supplier'),
                  TextButton(
                    onPressed: _addSupplierInline,
                    child: const Text(
                      '+ Add Supplier',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.plum,
                      ),
                    ),
                  ),
                ],
              ),
              if (widget.store.suppliers.isEmpty)
                const Text(
                  'No suppliers added yet. Tap + Add Supplier above.',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: widget.store.suppliers.map((Supplier s) {
                    final bool sel = _selectedSupplier?.id == s.id;
                    return FilterChipPill(
                      label: s.name,
                      active: sel,
                      onTap: () => setState(() => _selectedSupplier = s),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 16),
              const FieldLabel('Product'),
              if (widget.store.products.isEmpty)
                const Text(
                  'File at least one product in Inventory before creating a PO.',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: widget.store.products.map((Product p) {
                    final bool sel = _selectedProduct?.id == p.id;
                    return FilterChipPill(
                      label: p.name,
                      active: sel,
                      onTap: () => setState(() {
                        _selectedProduct = p;
                        _unit = p.unitLabel;
                        _unitController.text = _unit;
                        _costController.text = formatQty(p.costPrice);
                      }),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 16),
              const FieldLabel('Quantity & Unit'),
              TextField(
                controller: _qtyController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontFeatures: AppText.tabular),
                decoration: InputDecoration(
                  hintText: '0',
                  suffixText: _unit,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              UnitSelector(
                selectedUnit: _unit,
                customController: _unitController,
                compact: true,
                onSelected: (String u) => setState(() => _unit = u),
              ),
              const SizedBox(height: 16),
              const FieldLabel('Unit Cost'),
              TextField(
                controller: _costController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontFeatures: AppText.tabular),
                decoration: InputDecoration(
                  prefixText: '${c.symbol} ',
                  suffixText: 'per $_unit',
                  hintText: '0',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              const FieldLabel('Expected Delivery'),
              TextField(
                controller: _etaController,
                decoration: const InputDecoration(hintText: 'Expected date'),
              ),
              const SizedBox(height: 18),
              SectionCard(
                color: AppColors.plum,
                borderColor: AppColors.plumElevated,
                radius: AppRadii.lg,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PO SUMMARY',
                      style: AppText.microLabel(color: AppColors.milkMutedText),
                    ),
                    const SizedBox(height: 10),
                    _sumRow('Order Qty', formatUnitDisplay(qty, _unit)),
                    const SizedBox(height: 6),
                    _sumRow(
                      'Total PO Cost',
                      formatMoney(totalCost, c, showDecimals: true),
                      bold: true,
                      valueColor: AppColors.warmGold,
                    ),
                    const SizedBox(height: 6),
                    _sumRow(
                      'Stock After Receipt',
                      formatUnitDisplay(afterReceipt, _unit),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _save,
                child: const Text('Save Purchase Order'),
              ),
              const SizedBox(height: 10),
              const Text(
                '✓ Saves locally first • Syncs silently in background',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.success,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sumRow(
    String k,
    String v, {
    bool bold = false,
    Color valueColor = AppColors.milk,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          k,
          style: const TextStyle(fontSize: 12, color: AppColors.milkMutedText),
        ),
        Text(
          v,
          style: TextStyle(
            fontSize: 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            color: valueColor,
            fontFeatures: AppText.tabular,
          ),
        ),
      ],
    );
  }
}
