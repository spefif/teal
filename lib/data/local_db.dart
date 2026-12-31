import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stocklite/models/device_models.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/sale_models.dart';
import 'package:stocklite/models/stock_movement.dart';
import 'package:stocklite/models/supplier_models.dart';
import 'package:stocklite/models/team_models.dart';

/// Fast local-first storage backed by memory + persistent disk cache (SharedPreferences)
/// so every tap is instantaneous (<5ms) across Chrome, Android, iOS, Windows & macOS,
/// and survives app restarts even while completely offline.
abstract class LocalDatabase {
  List<Product> get products;
  List<Sale> get sales;
  List<Supplier> get suppliers;
  List<PurchaseOrder> get purchaseOrders;
  List<TeamMember> get teamMembers;
  List<StockMovement> get movements;
  List<DeviceSessionRecord> get deviceSessions;
  List<AppOpenLog> get appOpenLogs;

  void saveProduct(Product product);
  void saveSale(Sale sale);
  void saveSupplier(Supplier supplier);
  void savePurchaseOrder(PurchaseOrder order);
  void saveMember(TeamMember member);
  void appendMovement(StockMovement movement);
  void saveDeviceSession(DeviceSessionRecord session);
  void appendAppOpenLog(AppOpenLog log);
  void clearAll();

  Future<void> loadFromDisk(String shopId);
  Future<void> persistToDisk(String shopId);
  Future<void> clearDiskForShop(String shopId);
}

class PersistentLocalDatabase implements LocalDatabase {
  final List<Product> _products = [];
  final List<Sale> _sales = [];
  final List<Supplier> _suppliers = [];
  final List<PurchaseOrder> _purchaseOrders = [];
  final List<TeamMember> _teamMembers = [];
  final List<StockMovement> _movements = [];
  final List<DeviceSessionRecord> _deviceSessions = [];
  final List<AppOpenLog> _appOpenLogs = [];

  @override
  List<Product> get products => List.unmodifiable(_products);

  @override
  List<Sale> get sales => List.unmodifiable(_sales);

  @override
  List<Supplier> get suppliers => List.unmodifiable(_suppliers);

  @override
  List<PurchaseOrder> get purchaseOrders => List.unmodifiable(_purchaseOrders);

  @override
  List<TeamMember> get teamMembers => List.unmodifiable(_teamMembers);

  @override
  List<StockMovement> get movements => List.unmodifiable(_movements);

  @override
  List<DeviceSessionRecord> get deviceSessions =>
      List.unmodifiable(_deviceSessions);

  @override
  List<AppOpenLog> get appOpenLogs => List.unmodifiable(_appOpenLogs);

  @override
  void saveProduct(Product product) {
    final int idx = _products.indexWhere((p) => p.id == product.id);
    if (idx >= 0) {
      _products[idx] = product;
    } else {
      _products.insert(0, product);
    }
  }

  @override
  void saveSale(Sale sale) {
    final int idx = _sales.indexWhere((s) => s.id == sale.id);
    if (idx >= 0) {
      _sales[idx] = sale;
    } else {
      _sales.insert(0, sale);
    }
    _sales.sort((Sale a, Sale b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  void saveSupplier(Supplier supplier) {
    final int idx = _suppliers.indexWhere((s) => s.id == supplier.id);
    if (idx >= 0) {
      _suppliers[idx] = supplier;
    } else {
      _suppliers.insert(0, supplier);
    }
  }

  @override
  void savePurchaseOrder(PurchaseOrder order) {
    final int idx = _purchaseOrders.indexWhere((po) => po.id == order.id);
    if (idx >= 0) {
      _purchaseOrders[idx] = order;
    } else {
      _purchaseOrders.insert(0, order);
    }
    _purchaseOrders
        .sort((PurchaseOrder a, PurchaseOrder b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  void saveMember(TeamMember member) {
    final int idx = _teamMembers.indexWhere((m) => m.id == member.id);
    if (idx >= 0) {
      _teamMembers[idx] = member;
    } else {
      _teamMembers.add(member);
    }
  }

  @override
  void appendMovement(StockMovement movement) {
    final int idx = _movements.indexWhere((m) => m.id == movement.id);
    if (idx >= 0) {
      _movements[idx] = movement;
    } else {
      _movements.insert(0, movement);
    }
  }

  @override
  void saveDeviceSession(DeviceSessionRecord session) {
    final int idx = _deviceSessions.indexWhere((d) =>
        d.id == session.id ||
        (d.memberId == session.memberId && d.deviceId == session.deviceId));
    if (idx >= 0) {
      _deviceSessions[idx] = session;
    } else {
      _deviceSessions.insert(0, session);
    }
    _deviceSessions.sort(
      (DeviceSessionRecord a, DeviceSessionRecord b) =>
          b.lastOpenedAt.compareTo(a.lastOpenedAt),
    );
  }

  @override
  void appendAppOpenLog(AppOpenLog log) {
    final int idx = _appOpenLogs.indexWhere((l) => l.id == log.id);
    if (idx >= 0) {
      _appOpenLogs[idx] = log;
    } else {
      _appOpenLogs.insert(0, log);
    }
    _appOpenLogs
        .sort((AppOpenLog a, AppOpenLog b) => b.createdAt.compareTo(a.createdAt));
    if (_appOpenLogs.length > 200) {
      _appOpenLogs.removeRange(200, _appOpenLogs.length);
    }
  }

  @override
  void clearAll() {
    _products.clear();
    _sales.clear();
    _suppliers.clear();
    _purchaseOrders.clear();
    _teamMembers.clear();
    _movements.clear();
    _deviceSessions.clear();
    _appOpenLogs.clear();
  }

  String _diskKey(String shopId) => 'teal_local_cache_v4_$shopId';

  @override
  Future<void> loadFromDisk(String shopId) async {
    if (shopId.isEmpty) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_diskKey(shopId));
      if (raw == null || raw.isEmpty) return;
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;

      clearAll();
      for (final dynamic item in (decoded['products'] as List<dynamic>? ?? const <dynamic>[])) {
        if (item is Map<String, dynamic>) {
          _products.add(Product.fromJson(item, defaultSyncStatus: 'PENDING'));
        }
      }
      for (final dynamic item in (decoded['sales'] as List<dynamic>? ?? const <dynamic>[])) {
        if (item is Map<String, dynamic>) {
          _sales.add(Sale.fromJson(item, defaultSyncStatus: SyncStatus.pending));
        }
      }
      for (final dynamic item in (decoded['suppliers'] as List<dynamic>? ?? const <dynamic>[])) {
        if (item is Map<String, dynamic>) {
          _suppliers.add(Supplier.fromJson(item, defaultSyncStatus: SyncStatus.pending));
        }
      }
      for (final dynamic item in (decoded['purchase_orders'] as List<dynamic>? ?? const <dynamic>[])) {
        if (item is Map<String, dynamic>) {
          _purchaseOrders.add(PurchaseOrder.fromJson(item, defaultSyncStatus: SyncStatus.pending));
        }
      }
      for (final dynamic item in (decoded['team_members'] as List<dynamic>? ?? const <dynamic>[])) {
        if (item is Map<String, dynamic>) {
          _teamMembers.add(TeamMember.fromJson(item));
        }
      }
      for (final dynamic item in (decoded['movements'] as List<dynamic>? ?? const <dynamic>[])) {
        if (item is Map<String, dynamic>) {
          _movements.add(StockMovement.fromJson(item, defaultSyncStatus: SyncStatus.pending));
        }
      }
      for (final dynamic item in (decoded['device_sessions'] as List<dynamic>? ?? const <dynamic>[])) {
        if (item is Map<String, dynamic>) {
          _deviceSessions.add(DeviceSessionRecord.fromJson(item));
        }
      }
      for (final dynamic item in (decoded['app_open_logs'] as List<dynamic>? ?? const <dynamic>[])) {
        if (item is Map<String, dynamic>) {
          _appOpenLogs.add(AppOpenLog.fromJson(item));
        }
      }
    } catch (_) {}
  }

  @override
  Future<void> persistToDisk(String shopId) async {
    if (shopId.isEmpty) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<String, dynamic> payload = <String, dynamic>{
        'products': _products.map((Product p) => p.toJson()).toList(),
        'sales': _sales.map((Sale s) => s.toJson()).toList(),
        'suppliers': _suppliers.map((Supplier s) => s.toJson()).toList(),
        'purchase_orders':
            _purchaseOrders.map((PurchaseOrder po) => po.toJson()).toList(),
        'team_members': _teamMembers.map((TeamMember m) => m.toJson()).toList(),
        'movements': _movements.map((StockMovement m) => m.toJson()).toList(),
        'device_sessions':
            _deviceSessions.map((DeviceSessionRecord d) => d.toJson()).toList(),
        'app_open_logs':
            _appOpenLogs.map((AppOpenLog l) => l.toJson()).toList(),
      };
      await prefs.setString(_diskKey(shopId), jsonEncode(payload));
    } catch (_) {}
  }

  @override
  Future<void> clearDiskForShop(String shopId) async {
    if (shopId.isEmpty) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_diskKey(shopId));
    } catch (_) {}
  }
}
