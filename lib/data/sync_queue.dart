import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:stocklite/config/supabase_config.dart';
import 'package:stocklite/data/local_db.dart';
import 'package:stocklite/models/device_models.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/sale_models.dart';
import 'package:stocklite/models/stock_movement.dart';
import 'package:stocklite/models/supplier_models.dart';
import 'package:stocklite/models/team_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SyncResult {
  final bool succeeded;
  final int uploadedCount;
  final bool deviceRevoked;
  final bool memberDeactivated;
  final String? updatedShopName;
  final String? updatedCurrencyCode;
  final String message;

  const SyncResult({
    required this.succeeded,
    this.uploadedCount = 0,
    this.deviceRevoked = false,
    this.memberDeactivated = false,
    this.updatedShopName,
    this.updatedCurrencyCode,
    required this.message,
  });
}

class _PullOutcome {
  final bool deviceRevoked;
  final bool memberDeactivated;
  final String? shopName;
  final String? currencyCode;

  const _PullOutcome({
    this.deviceRevoked = false,
    this.memberDeactivated = false,
    this.shopName,
    this.currencyCode,
  });
}

/// Real connectivity-aware Supabase Background Outbox Sync Engine (v4.2).
///
/// - Listens to live OS connectivity via `connectivity_plus`.
/// - Pushes local PENDING records asynchronously in FK-safe order with
///   `ignoreDuplicates: true` on append-only tables.
/// - Pulls the entire shop snapshot in ONE single fast `pull_shop_snapshot()` RPC
///   with server-side cost masking and device revocation checks.
/// - Never overwrites unsynced local PENDING changes or deletes failed uploads.
class SupabaseSyncService {
  final LocalDatabase db;
  final Connectivity _connectivity = Connectivity();

  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _hasNetwork = true;
  bool _isMobileDataOnly = false;
  String _connectionLabel = 'Checking network...';
  bool _isSyncing = false;
  DateTime? lastSyncedAt;
  String? lastError;

  SupabaseSyncService({required this.db});

  bool get isOnline => _hasNetwork;
  bool get isMobileDataOnly => _isMobileDataOnly;
  String get connectionLabel => _connectionLabel;
  bool get isSyncing => _isSyncing;

  SupabaseClient? get _client {
    if (!SupabaseConfig.isConfigured) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  int get pendingProductsCount =>
      db.products.where((Product p) => p.syncStatus != 'SYNCED').length;

  int get pendingSalesCount =>
      db.sales.where((Sale s) => s.syncStatus == SyncStatus.pending).length;

  int get pendingSuppliersCount =>
      db.suppliers.where((Supplier s) => s.syncStatus == SyncStatus.pending).length;

  int get pendingOrdersCount => db.purchaseOrders
      .where((PurchaseOrder po) => po.syncStatus == SyncStatus.pending)
      .length;

  int get pendingMovementsCount => db.movements
      .where((StockMovement m) => m.syncStatus == SyncStatus.pending)
      .length;

  int get pendingMembersCount => db.teamMembers
      .where((TeamMember m) => m.syncStatus == SyncStatus.pending)
      .length;

  int get pendingDeviceLogsCount =>
      db.deviceSessions
          .where((DeviceSessionRecord d) => d.syncStatus == SyncStatus.pending)
          .length +
      db.appOpenLogs
          .where((AppOpenLog l) => l.syncStatus == SyncStatus.pending)
          .length;

  int get totalPendingCount =>
      pendingProductsCount +
      pendingSalesCount +
      pendingSuppliersCount +
      pendingOrdersCount +
      pendingMovementsCount +
      pendingMembersCount +
      pendingDeviceLogsCount;

  Future<void> startConnectivityWatch({
    required void Function() onStatusChanged,
    required void Function() onReconnected,
  }) async {
    try {
      final List<ConnectivityResult> initial =
          await _connectivity.checkConnectivity();
      _applyConnectivity(initial);
      onStatusChanged();
    } catch (_) {
      _hasNetwork = true;
      _connectionLabel = 'Online';
    }

    await _connSub?.cancel();
    _connSub = _connectivity.onConnectivityChanged.listen(
      (List<ConnectivityResult> results) {
        final bool wasOnline = _hasNetwork;
        _applyConnectivity(results);
        onStatusChanged();
        if (!wasOnline && _hasNetwork) {
          onReconnected();
        }
      },
    );
  }

  void _applyConnectivity(List<ConnectivityResult> results) {
    final List<ConnectivityResult> active = results
        .where((ConnectivityResult r) => r != ConnectivityResult.none)
        .toList();
    if (active.isEmpty) {
      _hasNetwork = false;
      _isMobileDataOnly = false;
      _connectionLabel = 'Offline';
      return;
    }
    _hasNetwork = true;
    final bool hasWifi = active.contains(ConnectivityResult.wifi) ||
        active.contains(ConnectivityResult.ethernet);
    final bool hasMobile = active.contains(ConnectivityResult.mobile);
    _isMobileDataOnly = hasMobile && !hasWifi;
    if (active.contains(ConnectivityResult.wifi)) {
      _connectionLabel = 'Wi-Fi';
    } else if (active.contains(ConnectivityResult.ethernet)) {
      _connectionLabel = 'Ethernet';
    } else if (hasMobile) {
      _connectionLabel = 'Mobile Data';
    } else {
      _connectionLabel = 'Online';
    }
  }

  void dispose() {
    _connSub?.cancel();
  }

  Future<SyncResult> syncWithSupabase({
    required String shopId,
    required String currentDeviceId,
    required String currentMemberId,
    required bool isOwner,
    required bool allowMobileData,
    bool manualTrigger = false,
  }) async {
    if (_isSyncing) {
      return const SyncResult(succeeded: true, message: 'Sync already running...');
    }
    if (shopId.isEmpty) {
      return const SyncResult(succeeded: false, message: 'No active shop workspace.');
    }
    if (!_hasNetwork) {
      lastError = null;
      return const SyncResult(
        succeeded: false,
        message: 'Device is offline • Changes safely queued locally.',
      );
    }
    if (_isMobileDataOnly && !allowMobileData && !manualTrigger) {
      return const SyncResult(
        succeeded: false,
        message: 'Paused on mobile data • Will sync automatically on Wi-Fi.',
      );
    }

    final SupabaseClient? client = _client;
    if (client == null) {
      lastError = 'Supabase server URL & publishable key are not configured yet.';
      return SyncResult(succeeded: false, message: lastError!);
    }

    if (client.auth.currentSession == null) {
      lastError = 'Cloud session expired • Sign in again to resume syncing.';
      return SyncResult(succeeded: false, message: lastError!);
    }

    _isSyncing = true;
    int uploaded = 0;

    Object? failure;
    Future<void> attempt(Future<void> Function() job) async {
      try {
        await job();
      } catch (e) {
        failure ??= e;
      }
    }

    // Insert first, then update: an upsert needs read access to cost columns.
    Future<void> save(String table, Map<String, dynamic> row) async {
      await client.from(table).upsert(row, onConflict: 'id', ignoreDuplicates: true);
      await client.from(table).update(row).eq('id', row['id'] as Object);
    }

    try {
      // 1. Push pending Team Members FIRST (Owner-only) so any invited member IDs exist on server
      if (isOwner) {
        for (final TeamMember m in db.teamMembers.toList()) {
          if (m.syncStatus == SyncStatus.pending) {
            await attempt(() async {
            await client
                .from('team_members')
                .upsert(m.toSupabaseRow(shopId), onConflict: 'id');
            db.saveMember(m.copyWith(syncStatus: SyncStatus.synced));
            uploaded++;
            });
          }
        }
      }

      // 2. Push pending Suppliers
      for (final Supplier s in db.suppliers.toList()) {
        if (s.syncStatus == SyncStatus.pending) {
          await attempt(() async {
          await save('suppliers', s.toSupabaseRow(shopId));
          db.saveSupplier(s.copyWith(syncStatus: SyncStatus.synced));
          uploaded++;
          });
        }
      }

      // 3. Push pending Products (server lock_qty trigger protects stock & cost_price)
      for (final Product p in db.products.toList()) {
        if (p.syncStatus != 'SYNCED') {
          await attempt(() async {
          await save('products', p.toSupabaseRow(shopId));
          db.saveProduct(p.copyWith(syncStatus: 'SYNCED'));
          uploaded++;
          });
        }
      }

      // 4. Push pending Sales + Sale Items (server trigger stamps true COGS automatically)
      for (final Sale s in db.sales.toList()) {
        if (s.syncStatus == SyncStatus.pending) {
          await attempt(() async {
          await client.from('sales').upsert(
                s.toSupabaseRow(shopId),
                onConflict: 'id',
                ignoreDuplicates: true,
              );
          if (s.isVoided) {
            await client
                .from('sales')
                .update(<String, dynamic>{'is_voided': true}).eq('id', s.id);
          }
          if (s.items.isNotEmpty) {
            await client.from('sale_items').upsert(
                  s.items
                      .map((SaleItem i) => i.toJson(shopId: shopId))
                      .toList(),
                  onConflict: 'id',
                  ignoreDuplicates: true,
                );
          }
          db.saveSale(s.copyWith(syncStatus: SyncStatus.synced));
          uploaded++;
          });
        }
      }

      // 5. Push pending Purchase Orders
      for (final PurchaseOrder po in db.purchaseOrders.toList()) {
        if (po.syncStatus == SyncStatus.pending) {
          await attempt(() async {
          await save('purchase_orders', po.toSupabaseRow(shopId));
          db.savePurchaseOrder(po.copyWith(syncStatus: SyncStatus.synced));
          uploaded++;
          });
        }
      }

      // 6. Push pending Stock Movements (append-only delta ledger)
      for (final StockMovement m in db.movements.toList()) {
        if (m.syncStatus == SyncStatus.pending) {
          await attempt(() async {
          await client.from('stock_movements').upsert(
                m.toSupabaseRow(shopId),
                onConflict: 'id',
                ignoreDuplicates: true,
              );
          db.appendMovement(m.copyWith(syncStatus: SyncStatus.synced));
          uploaded++;
          });
        }
      }

      // 7. Push pending Device Sessions & App Open GPS Logs
      for (final DeviceSessionRecord d in db.deviceSessions.toList()) {
        if (d.syncStatus == SyncStatus.pending) {
          await attempt(() async {
          if (isOwner && d.memberId != currentMemberId) {
            await client.rpc(
              'set_device_revoked',
              params: <String, dynamic>{
                'p_session_id': d.id,
                'p_revoked': d.isRevoked,
              },
            );
          } else {
            await client.from('device_sessions').upsert(
                  d.toSupabaseRow(),
                  onConflict: 'shop_id,member_id,device_id',
                );
          }
          db.saveDeviceSession(d.copyWith(syncStatus: SyncStatus.synced));
          uploaded++;
          });
        }
      }
      for (final AppOpenLog log in db.appOpenLogs.toList()) {
        if (log.syncStatus == SyncStatus.pending) {
          await attempt(() async {
          await client.from('app_open_logs').upsert(
                log.toSupabaseRow(),
                onConflict: 'id',
                ignoreDuplicates: true,
              );
          db.appendAppOpenLog(log.copyWith(syncStatus: SyncStatus.synced));
          uploaded++;
          });
        }
      }

      // 8. Pull latest server snapshot in ONE fast RPC call
      final _PullOutcome pulled = await _pullShopSnapshot(
        currentDeviceId: currentDeviceId,
      );

      if (pulled.deviceRevoked || pulled.memberDeactivated) {
        return SyncResult(
          succeeded: false,
          deviceRevoked: pulled.deviceRevoked,
          memberDeactivated: pulled.memberDeactivated,
          message: pulled.memberDeactivated
              ? 'Your account was deactivated by the shop Owner.'
              : 'This device was revoked by the shop Owner.',
        );
      }

      await db.persistToDisk(shopId);
      if (failure != null) {
        lastError = 'Some uploads failed: $failure';
        return SyncResult(succeeded: false, message: lastError!);
      }
      lastSyncedAt = DateTime.now();
      lastError = null;
      return SyncResult(
        succeeded: true,
        uploadedCount: uploaded,
        updatedShopName: pulled.shopName,
        updatedCurrencyCode: pulled.currencyCode,
        message: uploaded > 0
            ? 'Synced $uploaded update(s) with Supabase.'
            : 'Up to date with Supabase.',
      );
    } catch (e) {
      // Even if a push failed because this device was revoked or member deactivated,
      // check snapshot status so the app signs out cleanly instead of looping errors.
      try {
        final _PullOutcome status = await _pullShopSnapshot(
          currentDeviceId: currentDeviceId,
        );
        if (status.deviceRevoked || status.memberDeactivated) {
          return SyncResult(
            succeeded: false,
            deviceRevoked: status.deviceRevoked,
            memberDeactivated: status.memberDeactivated,
            message: status.memberDeactivated
                ? 'Your account was deactivated by the shop Owner.'
                : 'This device was revoked by the shop Owner.',
          );
        }
      } catch (_) {}

      lastError =
          'Background sync paused (${_shortError(e)}). Pending records kept safely on device.';
      return SyncResult(succeeded: false, message: lastError!);
    } finally {
      _isSyncing = false;
    }
  }

  /// Single fast RPC pull (`pull_shop_snapshot`) returning cost-masked data per RBAC.
  Future<_PullOutcome> _pullShopSnapshot({
    required String currentDeviceId,
  }) async {
    final SupabaseClient? client = _client;
    if (client == null) return const _PullOutcome();

    final dynamic raw = await client.rpc(
      'pull_shop_snapshot',
      params: <String, dynamic>{'p_device_id': currentDeviceId},
    );
    if (raw is! Map) return const _PullOutcome();

    final Map<String, dynamic> snap = Map<String, dynamic>.from(raw);
    if (snap['deactivated'] == true) {
      return const _PullOutcome(memberDeactivated: true);
    }
    if (snap['revoked'] == true) {
      return const _PullOutcome(deviceRevoked: true);
    }

    final Set<String> pendingProductIds = db.products
        .where((Product p) => p.syncStatus != 'SYNCED')
        .map((Product p) => p.id)
        .toSet();
    final Set<String> pendingSaleIds = db.sales
        .where((Sale s) => s.syncStatus == SyncStatus.pending)
        .map((Sale s) => s.id)
        .toSet();
    final Set<String> pendingMemberIds = db.teamMembers
        .where((TeamMember m) => m.syncStatus == SyncStatus.pending)
        .map((TeamMember m) => m.id)
        .toSet();
    final Set<String> pendingSupplierIds = db.suppliers
        .where((Supplier s) => s.syncStatus == SyncStatus.pending)
        .map((Supplier s) => s.id)
        .toSet();
    final Set<String> pendingPoIds = db.purchaseOrders
        .where((PurchaseOrder po) => po.syncStatus == SyncStatus.pending)
        .map((PurchaseOrder po) => po.id)
        .toSet();
    final Set<String> pendingDeviceIds = db.deviceSessions
        .where((DeviceSessionRecord d) => d.syncStatus == SyncStatus.pending)
        .map((DeviceSessionRecord d) => d.id)
        .toSet();

    for (final dynamic row in (snap['team_members'] as List<dynamic>? ?? const <dynamic>[])) {
      if (row is Map) {
        final TeamMember m = TeamMember.fromJson(Map<String, dynamic>.from(row));
        if (!pendingMemberIds.contains(m.id)) db.saveMember(m);
      }
    }
    for (final dynamic row in (snap['suppliers'] as List<dynamic>? ?? const <dynamic>[])) {
      if (row is Map) {
        final Supplier s = Supplier.fromJson(Map<String, dynamic>.from(row));
        if (!pendingSupplierIds.contains(s.id)) db.saveSupplier(s);
      }
    }
    for (final dynamic row in (snap['products'] as List<dynamic>? ?? const <dynamic>[])) {
      if (row is Map) {
        final Product p = Product.fromJson(Map<String, dynamic>.from(row));
        if (!pendingProductIds.contains(p.id)) {
          final double unsent = db.movements
              .where((StockMovement m) =>
                  m.productId == p.id && m.syncStatus == SyncStatus.pending)
              .fold(0.0, (double t, StockMovement m) => t + m.deltaQty);
          final double localQty = (p.quantity + unsent).clamp(0.0, 9999999.0);
          db.saveProduct(p.copyWith(quantity: localQty));
        }
      }
    }
    for (final dynamic row in (snap['sales'] as List<dynamic>? ?? const <dynamic>[])) {
      if (row is Map) {
        final Map<String, dynamic> sMap = Map<String, dynamic>.from(row);
        final List<SaleItem> items =
            (sMap['sale_items'] as List<dynamic>? ?? const <dynamic>[])
                .whereType<Map>()
                .map((Map m) => SaleItem.fromJson(Map<String, dynamic>.from(m)))
                .toList();
        final Sale s = Sale.fromJson(sMap, overrideItems: items);
        if (!pendingSaleIds.contains(s.id)) db.saveSale(s);
      }
    }
    for (final dynamic row in (snap['purchase_orders'] as List<dynamic>? ?? const <dynamic>[])) {
      if (row is Map) {
        final PurchaseOrder po =
            PurchaseOrder.fromJson(Map<String, dynamic>.from(row));
        if (!pendingPoIds.contains(po.id)) db.savePurchaseOrder(po);
      }
    }
    for (final dynamic row in (snap['device_sessions'] as List<dynamic>? ?? const <dynamic>[])) {
      if (row is Map) {
        final DeviceSessionRecord d =
            DeviceSessionRecord.fromJson(Map<String, dynamic>.from(row));
        if (!pendingDeviceIds.contains(d.id)) db.saveDeviceSession(d);
      }
    }
    for (final dynamic row in (snap['app_open_logs'] as List<dynamic>? ?? const <dynamic>[])) {
      if (row is Map) {
        db.appendAppOpenLog(
          AppOpenLog.fromJson(Map<String, dynamic>.from(row)),
        );
      }
    }

    String? shopName;
    String? currencyCode;
    final dynamic shopObj = snap['shop'];
    if (shopObj is Map) {
      shopName = shopObj['name']?.toString();
      currencyCode = shopObj['currency_code']?.toString();
    }

    return _PullOutcome(
      shopName: shopName,
      currencyCode: currencyCode,
    );
  }

  String _shortError(Object e) {
    final String s = e.toString();
    return s.length > 70 ? '${s.substring(0, 70)}...' : s;
  }
}
