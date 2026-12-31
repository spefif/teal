enum SyncStatus {
  pending('PENDING'),
  synced('SYNCED');

  final String label;
  const SyncStatus(this.label);

  static SyncStatus fromString(String? s) =>
      (s ?? '').toUpperCase() == 'SYNCED' ? SyncStatus.synced : SyncStatus.pending;
}

enum PaymentMethod {
  cash('Cash'),
  transfer('Transfer'),
  posCard('POS Card');

  final String label;
  const PaymentMethod(this.label);

  static PaymentMethod fromLabel(String? s) {
    for (final PaymentMethod m in PaymentMethod.values) {
      if (m.label.toLowerCase() == (s ?? '').toLowerCase()) return m;
    }
    return PaymentMethod.cash;
  }
}

class CartLine {
  final String productId;
  final String productName;
  final String unitLabel;
  final double unitCost;
  final double unitPrice;
  final double availableStock;
  final double quantity;

  const CartLine({
    required this.productId,
    required this.productName,
    required this.unitLabel,
    required this.unitCost,
    required this.unitPrice,
    required this.availableStock,
    required this.quantity,
  });

  double get lineTotal => quantity * unitPrice;
  double get lineCost => quantity * unitCost;
  double get lineProfit => lineTotal - lineCost;

  CartLine copyWith({double? quantity}) {
    return CartLine(
      productId: productId,
      productName: productName,
      unitLabel: unitLabel,
      unitCost: unitCost,
      unitPrice: unitPrice,
      availableStock: availableStock,
      quantity: quantity ?? this.quantity,
    );
  }
}

class SaleItem {
  final String id;
  final String saleId;
  final String productId;
  final String productName;
  final String unitLabel;
  final double quantitySold;
  final double unitCost;
  final double unitPrice;

  const SaleItem({
    required this.id,
    required this.saleId,
    required this.productId,
    required this.productName,
    required this.unitLabel,
    required this.quantitySold,
    required this.unitCost,
    required this.unitPrice,
  });

  double get lineTotal => quantitySold * unitPrice;
  double get lineCost => quantitySold * unitCost;

  Map<String, dynamic> toJson({String? shopId}) => <String, dynamic>{
        'id': id,
        if (shopId != null) 'shop_id': shopId,
        'sale_id': saleId,
        'product_id': productId,
        'product_name': productName,
        'unit_label': unitLabel,
        'quantity_sold': quantitySold,
        'unit_cost': unitCost,
        'unit_price': unitPrice,
      };

  factory SaleItem.fromJson(Map<String, dynamic> j) => SaleItem(
        id: (j['id'] ?? '').toString(),
        saleId: (j['sale_id'] ?? '').toString(),
        productId: (j['product_id'] ?? '').toString(),
        productName: (j['product_name'] ?? '').toString(),
        unitLabel: (j['unit_label'] ?? 'piece').toString(),
        quantitySold: _num(j['quantity_sold']),
        unitCost: _num(j['unit_cost']),
        unitPrice: _num(j['unit_price']),
      );
}

class Sale {
  final String id;
  final String receiptNo;
  final String recordedById;
  final String recordedByName;
  final List<SaleItem> items;
  final double discountAmount;
  final String customerName;
  final PaymentMethod paymentMethod;
  final SyncStatus syncStatus;
  final bool isVoided;
  final DateTime createdAt;

  const Sale({
    required this.id,
    required this.receiptNo,
    required this.recordedById,
    required this.recordedByName,
    required this.items,
    this.discountAmount = 0,
    this.customerName = '',
    required this.paymentMethod,
    this.syncStatus = SyncStatus.pending,
    this.isVoided = false,
    required this.createdAt,
  });

  double get subtotal => items.fold(0.0, (sum, i) => sum + i.lineTotal);
  double get totalRevenue =>
      (subtotal - discountAmount).clamp(0.0, double.infinity);
  double get totalCogs => items.fold(0.0, (sum, i) => sum + i.lineCost);
  double get totalProfit => totalRevenue - totalCogs;
  double get marginPercent =>
      totalRevenue <= 0 ? 0 : (totalProfit / totalRevenue) * 100;

  Sale copyWith({
    SyncStatus? syncStatus,
    bool? isVoided,
  }) {
    return Sale(
      id: id,
      receiptNo: receiptNo,
      recordedById: recordedById,
      recordedByName: recordedByName,
      items: items,
      discountAmount: discountAmount,
      customerName: customerName,
      paymentMethod: paymentMethod,
      syncStatus: syncStatus ?? this.syncStatus,
      isVoided: isVoided ?? this.isVoided,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'receipt_no': receiptNo,
        'recorded_by_id': recordedById,
        'recorded_by_name': recordedByName,
        'items': items.map((SaleItem i) => i.toJson()).toList(),
        'discount_amount': discountAmount,
        'customer_name': customerName,
        'payment_method': paymentMethod.label,
        'sync_status': syncStatus.label,
        'is_voided': isVoided,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toSupabaseRow(String shopId) => <String, dynamic>{
        'id': id,
        'shop_id': shopId,
        'receipt_no': receiptNo,
        'recorded_by_id': recordedById.isEmpty ? null : recordedById,
        'recorded_by_name': recordedByName,
        'total_revenue': totalRevenue,
        'total_cogs': totalCogs,
        'total_profit': totalProfit,
        'payment_method': paymentMethod.label,
        'discount_amount': discountAmount,
        'customer_name': customerName,
        'is_voided': isVoided,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory Sale.fromJson(
    Map<String, dynamic> j, {
    List<SaleItem>? overrideItems,
    SyncStatus defaultSyncStatus = SyncStatus.synced,
  }) {
    final List<SaleItem> parsedItems = overrideItems ??
        ((j['items'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(SaleItem.fromJson)
            .toList());
    return Sale(
      id: (j['id'] ?? '').toString(),
      receiptNo: (j['receipt_no'] ?? '').toString(),
      recordedById: (j['recorded_by_id'] ?? '').toString(),
      recordedByName: (j['recorded_by_name'] ?? '').toString(),
      items: parsedItems,
      discountAmount: _num(j['discount_amount']),
      customerName: (j['customer_name'] ?? '').toString(),
      paymentMethod: PaymentMethod.fromLabel(j['payment_method']?.toString()),
      syncStatus: j['sync_status'] != null
          ? SyncStatus.fromString(j['sync_status'].toString())
          : defaultSyncStatus,
      isVoided: j['is_voided'] == true,
      createdAt: DateTime.tryParse((j['created_at'] ?? '').toString())
              ?.toLocal() ??
          DateTime.now(),
    );
  }
}

double _num(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0;
  return 0;
}
