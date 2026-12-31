import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/supplier_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';
import 'package:stocklite/widgets/unit_selector.dart';

/// Screen 02 — File New Stock (zero prefilled static text).
class FileStockScreen extends StatefulWidget {
  final StockStore store;
  const FileStockScreen({super.key, required this.store});

  @override
  State<FileStockScreen> createState() => _FileStockScreenState();
}

class _FileStockScreenState extends State<FileStockScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _skuController = TextEditingController();
  final TextEditingController _unitController =
      TextEditingController(text: 'piece');
  final TextEditingController _costController = TextEditingController();
  final TextEditingController _sellController = TextEditingController();
  final TextEditingController _qtyController = TextEditingController();
  final TextEditingController _thresholdController =
      TextEditingController(text: '5');
  final TextEditingController _supplierController = TextEditingController();

  String _selectedUnit = 'piece';
  String _selectedCategory = 'General';
  String? _selectedSupplierId;

  double get _cost => double.tryParse(_costController.text.trim()) ?? 0;
  double get _sell => double.tryParse(_sellController.text.trim()) ?? 0;
  double get _qty => double.tryParse(_qtyController.text.trim()) ?? 0;
  double get _threshold =>
      double.tryParse(_thresholdController.text.trim()) ?? 5;

  @override
  void dispose() {
    _nameController.dispose();
    _skuController.dispose();
    _unitController.dispose();
    _costController.dispose();
    _sellController.dispose();
    _qtyController.dispose();
    _thresholdController.dispose();
    _supplierController.dispose();
    super.dispose();
  }

  void _save() {
    final String name = _nameController.text.trim();
    if (name.isEmpty) {
      showAppSnack(context, 'Enter a product name first.', isError: true);
      return;
    }
    if (_qty <= 0 || _sell <= 0) {
      showAppSnack(
        context,
        'Enter a selling price and quantity greater than 0.',
        isError: true,
      );
      return;
    }
    widget.store.addProduct(
      name: name,
      sku: _skuController.text,
      category: _selectedCategory,
      unitLabel: _selectedUnit,
      costPrice: _cost,
      sellingPrice: _sell,
      quantity: _qty,
      lowStockThreshold: _threshold,
      supplierId: _selectedSupplierId,
      supplierName: _supplierController.text,
    );
    showAppSnack(
      context,
      'Added ${formatUnitDisplay(_qty, _selectedUnit)} of $name to inventory.',
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final CurrencyOption c = widget.store.currency;
    final double totalCost = _cost * _qty;
    final double projRev = _sell * _qty;
    final double projProfit = projRev - totalCost;
    final double markup = totalCost <= 0 ? 0 : (projProfit / totalCost) * 100;
    final List<Supplier> existingSuppliers = widget.store.suppliers;

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('File New Stock'),
            Text(
              'Custom units & decimal stock',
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
              const FieldLabel('Product Name'),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration:
                    const InputDecoration(hintText: 'Enter product name'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              const FieldLabel('Measurement Unit'),
              UnitSelector(
                selectedUnit: _selectedUnit,
                customController: _unitController,
                onSelected: (String u) => setState(() => _selectedUnit = u),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FieldLabel('Cost Price'),
                        TextField(
                          controller: _costController,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          style: const TextStyle(fontFeatures: AppText.tabular),
                          decoration: InputDecoration(
                            prefixText: '${c.symbol} ',
                            suffixText: '/ $_selectedUnit',
                            hintText: '0',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FieldLabel('Selling Price'),
                        TextField(
                          controller: _sellController,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          style: const TextStyle(fontFeatures: AppText.tabular),
                          decoration: InputDecoration(
                            prefixText: '${c.symbol} ',
                            suffixText: '/ $_selectedUnit',
                            hintText: '0',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FieldLabel('Quantity Purchased'),
                        TextField(
                          controller: _qtyController,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          style: const TextStyle(fontFeatures: AppText.tabular),
                          decoration: InputDecoration(
                            suffixText: _selectedUnit,
                            hintText: '0',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FieldLabel('Low-Stock Alert'),
                        TextField(
                          controller: _thresholdController,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          style: const TextStyle(fontFeatures: AppText.tabular),
                          decoration: InputDecoration(suffixText: _selectedUnit),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const FieldLabel('Category'),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: defaultProductCategories.map((String cat) {
                  final bool sel = _selectedCategory == cat;
                  return FilterChipPill(
                    label: cat,
                    active: sel,
                    onTap: () => setState(() => _selectedCategory = cat),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FieldLabel('SKU / Barcode (Optional)'),
                        TextField(
                          controller: _skuController,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            hintText: 'Auto-generated if empty',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FieldLabel('Supplier (Optional)'),
                        TextField(
                          controller: _supplierController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'Supplier name',
                          ),
                          onChanged: (_) => _selectedSupplierId = null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (existingSuppliers.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: existingSuppliers.map((Supplier s) {
                    return FilterChipPill(
                      label: s.name,
                      active: _selectedSupplierId == s.id,
                      onTap: () => setState(() {
                        _selectedSupplierId = s.id;
                        _supplierController.text = s.name;
                      }),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 18),
              SectionCard(
                color: AppColors.plum,
                borderColor: AppColors.plumElevated,
                radius: AppRadii.lg,
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _summaryRow(
                      'Total Stock Cost',
                      formatMoney(totalCost, c, showDecimals: true),
                      valueColor: AppColors.milk,
                    ),
                    const SizedBox(height: 7),
                    _summaryRow(
                      'Projected Revenue',
                      formatMoney(projRev, c, showDecimals: true),
                      valueColor: AppColors.milkMutedText,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Container(
                        height: 1,
                        color: AppColors.dividerOnDark,
                      ),
                    ),
                    _summaryRow(
                      'Projected Profit',
                      '${formatMoney(projProfit, c, showDecimals: true, signed: true)} (${markup.toStringAsFixed(1)}%)',
                      valueColor: projProfit >= 0
                          ? AppColors.warmGold
                          : AppColors.dangerBorder,
                      bold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _save,
                child: const Text('Add to Live Inventory'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    bool bold = false,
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
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: valueColor,
              fontFeatures: AppText.tabular,
            ),
          ),
        ),
      ],
    );
  }
}
