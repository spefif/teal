import 'dart:math';

enum CurrencyOption {
  ngn('NGN', '₦', 'Nigerian Naira'),
  usd('USD', r'$', 'US Dollar'),
  gbp('GBP', '£', 'British Pound');

  final String code;
  final String symbol;
  final String label;

  const CurrencyOption(this.code, this.symbol, this.label);

  static CurrencyOption fromCode(String? code) {
    final String upper = (code ?? '').toUpperCase();
    for (final CurrencyOption opt in CurrencyOption.values) {
      if (opt.code == upper) return opt;
    }
    return CurrencyOption.ngn;
  }
}

const List<String> presetMeasurementUnits = [
  'piece',
  'kg',
  'g',
  'L',
  'congo',
  'paint',
  'derica',
  'bag',
  'carton',
  'dozen',
  'metre',
  'pair',
];

const List<String> defaultProductCategories = [
  'Grains',
  'Apparel',
  'Footwear',
  'Hardware',
  'Liquids',
  'Provisions',
  'General',
];

class Product {
  final String id;
  final String name;
  final String sku;
  final String barcode;
  final String category;
  final String unitLabel;
  final double costPrice;
  final double sellingPrice;
  final double quantity;
  final double oversellDeficit;
  final double lowStockThreshold;
  final String? supplierId;
  final String supplierName;
  final DateTime lastRestockedAt;
  final bool isArchived;
  final String syncStatus; // 'PENDING' | 'SYNCED'

  const Product({
    required this.id,
    required this.name,
    required this.sku,
    this.barcode = '',
    required this.category,
    required this.unitLabel,
    required this.costPrice,
    required this.sellingPrice,
    required this.quantity,
    this.oversellDeficit = 0,
    required this.lowStockThreshold,
    this.supplierId,
    this.supplierName = '',
    required this.lastRestockedAt,
    this.isArchived = false,
    this.syncStatus = 'PENDING',
  });

  bool get isLowStock => !isArchived && quantity <= lowStockThreshold;
  bool get hasOversell => !isArchived && oversellDeficit > 0;
  double get stockValueAtSell => quantity * sellingPrice;
  double get stockValueAtCost => quantity * costPrice;
  double get unitProfit => sellingPrice - costPrice;
  double get markupPercent =>
      costPrice <= 0 ? 0 : ((sellingPrice - costPrice) / costPrice) * 100;
  double get stockRatio => lowStockThreshold <= 0
      ? 1.0
      : (quantity / (lowStockThreshold * 2)).clamp(0.0, 1.0);

  String get initials => initialsFromName(name);

  Product copyWith({
    String? name,
    String? sku,
    String? barcode,
    String? category,
    String? unitLabel,
    double? costPrice,
    double? sellingPrice,
    double? quantity,
    double? oversellDeficit,
    double? lowStockThreshold,
    String? supplierId,
    String? supplierName,
    DateTime? lastRestockedAt,
    bool? isArchived,
    String? syncStatus,
  }) {
    return Product(
      id: id,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      barcode: barcode ?? this.barcode,
      category: category ?? this.category,
      unitLabel: unitLabel ?? this.unitLabel,
      costPrice: costPrice ?? this.costPrice,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      quantity: quantity ?? this.quantity,
      oversellDeficit: oversellDeficit ?? this.oversellDeficit,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      supplierId: supplierId ?? this.supplierId,
      supplierName: supplierName ?? this.supplierName,
      lastRestockedAt: lastRestockedAt ?? this.lastRestockedAt,
      isArchived: isArchived ?? this.isArchived,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toJson({String? shopId}) => <String, dynamic>{
        'id': id,
        if (shopId != null) 'shop_id': shopId,
        'name': name,
        'sku': sku,
        'barcode': barcode,
        'category': category,
        'unit_label': unitLabel,
        'cost_price': costPrice,
        'selling_price': sellingPrice,
        'quantity': quantity,
        'oversell_deficit': oversellDeficit,
        'low_stock_threshold': lowStockThreshold,
        'supplier_id': supplierId,
        'supplier_name': supplierName,
        'last_restocked_at': lastRestockedAt.toUtc().toIso8601String(),
        'is_archived': isArchived,
        'sync_status': syncStatus,
      };

  Map<String, dynamic> toSupabaseRow(String shopId) {
    final Map<String, dynamic> row = toJson(shopId: shopId);
    row.remove('sync_status');
    row.remove('oversell_deficit');
    row['updated_at'] = DateTime.now().toUtc().toIso8601String();
    return row;
  }

  factory Product.fromJson(
    Map<String, dynamic> j, {
    String defaultSyncStatus = 'SYNCED',
  }) {
    return Product(
      id: (j['id'] ?? '').toString(),
      name: (j['name'] ?? '').toString(),
      sku: (j['sku'] ?? '').toString(),
      barcode: (j['barcode'] ?? '').toString(),
      category: (j['category'] ?? 'General').toString(),
      unitLabel: (j['unit_label'] ?? 'piece').toString(),
      costPrice: _toDouble(j['cost_price']),
      sellingPrice: _toDouble(j['selling_price']),
      quantity: _toDouble(j['quantity']),
      oversellDeficit: _toDouble(j['oversell_deficit']),
      lowStockThreshold: _toDouble(j['low_stock_threshold'], fallback: 5),
      supplierId: j['supplier_id']?.toString(),
      supplierName: (j['supplier_name'] ?? '').toString(),
      lastRestockedAt: _parseDate(j['last_restocked_at']),
      isArchived: j['is_archived'] == true,
      syncStatus: (j['sync_status'] ?? defaultSyncStatus).toString(),
    );
  }
}

double _toDouble(dynamic value, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

DateTime _parseDate(dynamic value) {
  if (value is String && value.isNotEmpty) {
    final DateTime? parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed.toLocal();
  }
  return DateTime.now();
}

String generateClientId(String prefix) {
  final Random rng = Random.secure();
  final int micros = DateTime.now().microsecondsSinceEpoch;
  final int a = rng.nextInt(0xFFFFFF);
  final int b = rng.nextInt(0xFFFFFF);
  return '${prefix}_${micros.toRadixString(36)}_${a.toRadixString(36)}${b.toRadixString(36)}';
}

String initialsFromName(String name) {
  final List<String> parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return 'TL';
  if (parts.length == 1) {
    final String word = parts.first.toUpperCase();
    return word.length >= 2 ? word.substring(0, 2) : word;
  }
  return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
}

String formatQty(double qty, {bool forceOneDecimal = false}) {
  if (!forceOneDecimal && qty == qty.roundToDouble()) {
    return qty.round().toString();
  }
  final String s = qty.toStringAsFixed(2);
  if (forceOneDecimal) {
    return qty.toStringAsFixed(1);
  }
  return s.replaceAll(RegExp(r'\.?0+\$'), '');
}

String formatUnitDisplay(double qty, String unitLabel) {
  final String q = formatQty(qty);
  if (unitLabel == 'pair' && qty != 1) return '$q pairs';
  if (unitLabel == 'metre' && qty != 1) return '$q metres';
  if (unitLabel == 'piece' && qty != 1) return '$q pieces';
  if (unitLabel == 'bag' && qty != 1) return '$q bags';
  if (unitLabel == 'carton' && qty != 1) return '$q cartons';
  return '$q $unitLabel';
}

String formatMoney(
  double amount,
  CurrencyOption currency, {
  bool showDecimals = false,
  bool signed = false,
}) {
  final bool neg = amount < 0;
  final double absVal = amount.abs();
  final String fixed =
      showDecimals ? absVal.toStringAsFixed(2) : absVal.round().toString();
  final List<String> parts = fixed.split('.');
  final String intPart = parts[0];
  final StringBuffer buf = StringBuffer();
  for (int i = 0; i < intPart.length; i++) {
    final int rev = intPart.length - i;
    buf.write(intPart[i]);
    if (rev > 1 && rev % 3 == 1) {
      buf.write(',');
    }
  }
  final String number = parts.length > 1 ? '$buf.${parts[1]}' : buf.toString();
  final String prefix = neg ? '-' : (signed && absVal > 0 ? '+' : '');
  return '$prefix${currency.symbol}$number';
}

String formatTimeShort(DateTime dt) {
  final int h24 = dt.hour;
  final int h12 = h24 % 12 == 0 ? 12 : h24 % 12;
  final String m = dt.minute.toString().padLeft(2, '0');
  final String period = h24 >= 12 ? 'PM' : 'AM';
  return '$h12:$m $period';
}

String formatDateShort(DateTime dt) {
  const List<String> months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
}

String formatDateTimeShort(DateTime dt) =>
    '${formatDateShort(dt)} • ${formatTimeShort(dt)}';
