import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/sale_models.dart';

enum PoStatus {
  pending('PENDING'),
  received('RECEIVED');

  final String label;
  const PoStatus(this.label);

  static PoStatus fromString(String? s) =>
      (s ?? '').toUpperCase() == 'RECEIVED'
          ? PoStatus.received
          : PoStatus.pending;
}

class Supplier {
  final String id;
  final String name;
  final String contactPhone;
  final String email;
  final String notes;
  final SyncStatus syncStatus;

  const Supplier({
    required this.id,
    required this.name,
    this.contactPhone = '',
    this.email = '',
    this.notes = '',
    this.syncStatus = SyncStatus.pending,
  });

  String get initials => initialsFromName(name);

  Supplier copyWith({SyncStatus? syncStatus}) => Supplier(
        id: id,
        name: name,
        contactPhone: contactPhone,
        email: email,
        notes: notes,
        syncStatus: syncStatus ?? this.syncStatus,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'contact_phone': contactPhone,
        'email': email,
        'notes': notes,
        'sync_status': syncStatus.label,
      };

  Map<String, dynamic> toSupabaseRow(String shopId) => <String, dynamic>{
        'id': id,
        'shop_id': shopId,
        'name': name,
        'contact_phone': contactPhone,
        'email': email,
        'notes': notes,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  factory Supplier.fromJson(
    Map<String, dynamic> j, {
    SyncStatus defaultSyncStatus = SyncStatus.synced,
  }) =>
      Supplier(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        contactPhone: (j['contact_phone'] ?? '').toString(),
        email: (j['email'] ?? '').toString(),
        notes: (j['notes'] ?? '').toString(),
        syncStatus: j['sync_status'] != null
            ? SyncStatus.fromString(j['sync_status'].toString())
            : defaultSyncStatus,
      );
}

class PurchaseOrder {
  final String id;
  final String supplierId;
  final String supplierName;
  final String productId;
  final String productName;
  final String unitLabel;
  final double qtyOrdered;
  final double unitCost;
  final PoStatus status;
  final String etaLabel;
  final SyncStatus syncStatus;
  final DateTime createdAt;

  const PurchaseOrder({
    required this.id,
    required this.supplierId,
    required this.supplierName,
    required this.productId,
    required this.productName,
    required this.unitLabel,
    required this.qtyOrdered,
    required this.unitCost,
    this.status = PoStatus.pending,
    this.etaLabel = 'TBD',
    this.syncStatus = SyncStatus.pending,
    required this.createdAt,
  });

  double get totalCost => qtyOrdered * unitCost;
  String get supplierInitials => initialsFromName(supplierName);

  PurchaseOrder copyWith({
    PoStatus? status,
    SyncStatus? syncStatus,
  }) {
    return PurchaseOrder(
      id: id,
      supplierId: supplierId,
      supplierName: supplierName,
      productId: productId,
      productName: productName,
      unitLabel: unitLabel,
      qtyOrdered: qtyOrdered,
      unitCost: unitCost,
      status: status ?? this.status,
      etaLabel: etaLabel,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'supplier_id': supplierId,
        'supplier_name': supplierName,
        'product_id': productId,
        'product_name': productName,
        'unit_label': unitLabel,
        'qty_ordered': qtyOrdered,
        'unit_cost': unitCost,
        'status': status.label,
        'eta_label': etaLabel,
        'sync_status': syncStatus.label,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toSupabaseRow(String shopId) => <String, dynamic>{
        'id': id,
        'shop_id': shopId,
        'supplier_id': supplierId,
        'supplier_name': supplierName,
        'product_id': productId,
        'product_name': productName,
        'unit_label': unitLabel,
        'qty_ordered': qtyOrdered,
        'unit_cost': unitCost,
        'status': status.label,
        'eta_label': etaLabel,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory PurchaseOrder.fromJson(
    Map<String, dynamic> j, {
    SyncStatus defaultSyncStatus = SyncStatus.synced,
  }) =>
      PurchaseOrder(
        id: (j['id'] ?? '').toString(),
        supplierId: (j['supplier_id'] ?? '').toString(),
        supplierName: (j['supplier_name'] ?? '').toString(),
        productId: (j['product_id'] ?? '').toString(),
        productName: (j['product_name'] ?? '').toString(),
        unitLabel: (j['unit_label'] ?? 'piece').toString(),
        qtyOrdered: (j['qty_ordered'] is num)
            ? (j['qty_ordered'] as num).toDouble()
            : double.tryParse((j['qty_ordered'] ?? '0').toString()) ?? 0,
        unitCost: (j['unit_cost'] is num)
            ? (j['unit_cost'] as num).toDouble()
            : double.tryParse((j['unit_cost'] ?? '0').toString()) ?? 0,
        status: PoStatus.fromString(j['status']?.toString()),
        etaLabel: (j['eta_label'] ?? 'TBD').toString(),
        syncStatus: j['sync_status'] != null
            ? SyncStatus.fromString(j['sync_status'].toString())
            : defaultSyncStatus,
        createdAt: DateTime.tryParse((j['created_at'] ?? '').toString())
                ?.toLocal() ??
            DateTime.now(),
      );
}
