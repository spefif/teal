import 'package:stocklite/models/sale_models.dart';

enum MovementReason {
  sale('SALE'),
  restockPo('RESTOCK_PO'),
  voidSale('VOID'),
  initStock('INIT'),
  manualAdjust('ADJUST');

  final String code;
  const MovementReason(this.code);

  static MovementReason fromCode(String? code) {
    for (final MovementReason r in MovementReason.values) {
      if (r.code == (code ?? '').toUpperCase()) return r;
    }
    return MovementReason.manualAdjust;
  }
}

class StockMovement {
  final String id;
  final String productId;
  final String actorId;
  final double deltaQty;
  final MovementReason reason;
  final String? refId;
  final SyncStatus syncStatus;
  final DateTime createdAt;

  const StockMovement({
    required this.id,
    required this.productId,
    required this.actorId,
    required this.deltaQty,
    required this.reason,
    this.refId,
    this.syncStatus = SyncStatus.pending,
    required this.createdAt,
  });

  StockMovement copyWith({SyncStatus? syncStatus}) {
    return StockMovement(
      id: id,
      productId: productId,
      actorId: actorId,
      deltaQty: deltaQty,
      reason: reason,
      refId: refId,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'product_id': productId,
        'actor_id': actorId,
        'delta_qty': deltaQty,
        'reason': reason.code,
        'ref_id': refId,
        'sync_status': syncStatus.label,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toSupabaseRow(String shopId) => <String, dynamic>{
        'id': id,
        'shop_id': shopId,
        'product_id': productId,
        'actor_id': actorId.isEmpty ? null : actorId,
        'delta_qty': deltaQty,
        'reason': reason.code,
        'ref_id': refId,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory StockMovement.fromJson(
    Map<String, dynamic> j, {
    SyncStatus defaultSyncStatus = SyncStatus.synced,
  }) {
    return StockMovement(
      id: (j['id'] ?? '').toString(),
      productId: (j['product_id'] ?? '').toString(),
      actorId: (j['actor_id'] ?? '').toString(),
      deltaQty: (j['delta_qty'] is num)
          ? (j['delta_qty'] as num).toDouble()
          : double.tryParse((j['delta_qty'] ?? '0').toString()) ?? 0,
      reason: MovementReason.fromCode(j['reason']?.toString()),
      refId: j['ref_id']?.toString(),
      syncStatus: j['sync_status'] != null
          ? SyncStatus.fromString(j['sync_status'].toString())
          : defaultSyncStatus,
      createdAt: DateTime.tryParse((j['created_at'] ?? '').toString())
              ?.toLocal() ??
          DateTime.now(),
    );
  }
}
