import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:stocklite/config/supabase_config.dart';
import 'package:stocklite/data/local_db.dart';
import 'package:stocklite/data/sync_queue.dart';
import 'package:stocklite/models/device_models.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/sale_models.dart';
import 'package:stocklite/models/stock_movement.dart';
import 'package:stocklite/models/supplier_models.dart';
import 'package:stocklite/models/team_models.dart';
import 'package:stocklite/services/device_location_service.dart';
import 'package:stocklite/services/secure_vault.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class WeeklySeriesData {
  final List<String> dayLabels;
  final List<double> revenuePoints;
  final List<double> costPoints;
  final double totalRevenue;
  final double totalCost;

  const WeeklySeriesData({
    required this.dayLabels,
    required this.revenuePoints,
    required this.costPoints,
    required this.totalRevenue,
    required this.totalCost,
  });
}

class AuthActionResult {
  final bool succeeded;
  final bool needsWorkspaceSetup;
  final bool awaitingEmailConfirmation;
  final String message;

  const AuthActionResult({
    required this.succeeded,
    this.needsWorkspaceSetup = false,
    this.awaitingEmailConfirmation = false,
    required this.message,
  });
}

/// Central offline-first reactive store (v4.0).
///
/// Performance & security contract:
/// 1. ONLY first-time / new-device login talks directly to Supabase.
/// 2. Returning launches on the same device decrypt `DeviceSessionVault` (<30ms)
///    and open immediately from local storage, refreshing Supabase silently in background.
/// 3. Every daily shop write commits locally first (zero UI lag) and pushes in background.
/// 4. Every login & app open logs hardware device info + GPS coordinates for the Owner.
/// 5. ZERO static, mock, or predefined data anywhere.
class StockStore extends ChangeNotifier {
  final LocalDatabase db;
  final DeviceSessionVault vault;
  final DeviceLocationService deviceLocation;
  late final SupabaseSyncService syncService;

  bool _isInitialized = false;
  bool _supabaseInitialized = false;
  bool _isSignedIn = false;
  bool _isSetupComplete = false;
  bool _fastVerifiedLocally = false;

  String _deviceId = '';
  DeviceMetadata? _deviceMetadata;
  String _shopId = '';
  String _shopName = '';
  String _authUserId = '';
  String _pendingEmail = '';
  String _activeUserId = '';
  CurrencyOption _currency = CurrencyOption.ngn;
  bool _autoSyncOnMobileData = true;

  final List<CartLine> _cart = [];
  PaymentMethod _cartPaymentMethod = PaymentMethod.cash;
  double _cartDiscount = 0;
  String _cartCustomerName = '';

  Timer? _syncDebounce;
  Timer? _periodicSyncTimer;
  StreamSubscription<AuthState>? _authSub;

  StockStore({
    LocalDatabase? database,
    DeviceSessionVault? sessionVault,
    DeviceLocationService? locationService,
  })  : db = database ?? PersistentLocalDatabase(),
        vault = sessionVault ?? const DeviceSessionVault(),
        deviceLocation = locationService ?? DeviceLocationService() {
    syncService = SupabaseSyncService(db: db);
  }

  // ---- Getters (100% live & dynamically computed) ----
  bool get isInitialized => _isInitialized;
  bool get isSupabaseReady => _supabaseInitialized && SupabaseConfig.isConfigured;
  bool get isSignedIn => _isSignedIn;
  bool get isSetupComplete => _isSetupComplete;
  bool get fastVerifiedLocally => _fastVerifiedLocally;

  String get deviceId => _deviceId;
  DeviceMetadata? get deviceMetadata => _deviceMetadata;
  String get shopId => _shopId;
  String get shopName => _shopName;
  String get pendingEmail => _pendingEmail;
  CurrencyOption get currency => _currency;
  bool get autoSyncOnMobileData => _autoSyncOnMobileData;

  bool get isOnline => syncService.isOnline;
  String get connectionLabel => syncService.connectionLabel;
  bool get isSyncing => syncService.isSyncing;
  int get pendingSyncCount => syncService.totalPendingCount;
  int get pendingSalesCount => syncService.pendingSalesCount;
  DateTime? get lastSyncedAt => syncService.lastSyncedAt;
  String? get lastSyncError => syncService.lastError;

  List<Product> get products =>
      db.products.where((Product p) => !p.isArchived).toList();
  List<Product> get lowStockProducts =>
      products.where((Product p) => p.isLowStock).toList();
  List<Sale> get sales => db.sales;
  List<Sale> get activeSales =>
      db.sales.where((Sale s) => !s.isVoided).toList();
  List<Supplier> get suppliers => db.suppliers;
  List<PurchaseOrder> get purchaseOrders => db.purchaseOrders;
  List<TeamMember> get teamMembers => db.teamMembers;
  List<DeviceSessionRecord> get deviceSessions => db.deviceSessions;
  List<DeviceSessionRecord> get activeDeviceSessions => db.deviceSessions
      .where((DeviceSessionRecord d) => d.isActive && !d.isRevoked)
      .toList();
  List<AppOpenLog> get appOpenLogs => db.appOpenLogs;

  List<CartLine> get cartLines => List.unmodifiable(_cart);
  PaymentMethod get cartPaymentMethod => _cartPaymentMethod;
  double get cartDiscount => _cartDiscount;
  String get cartCustomerName => _cartCustomerName;

  TeamMember? get currentUserOrNull {
    for (final TeamMember m in db.teamMembers) {
      if (m.id == _activeUserId) return m;
    }
    return null;
  }

  TeamMember get currentUser {
    final TeamMember? found = currentUserOrNull;
    if (found != null) return found;
    return TeamMember(
      id: _activeUserId,
      fullName: _pendingEmail.isNotEmpty
          ? _pendingEmail.split('@').first
          : 'User',
      email: _pendingEmail,
      role: UserRole.attendant,
      permissions: const MemberPermissions(),
    );
  }

  MemberPermissions get perms => currentUser.permissions;
  bool get isOwner => currentUser.role == UserRole.owner;
  bool get isAdminOrOwner =>
      currentUser.role == UserRole.owner || currentUser.role == UserRole.admin;
  bool get canViewCost => perms.canViewCost;
  bool get canRestock => perms.canRestock;
  bool get canViewReports => perms.canViewReports;
  bool get canVoidSales => perms.canVoidSales;
  bool get canManagePos => perms.canManagePos;
  bool get canViewAllSales => perms.canViewAllSales;

  double get totalStockValue =>
      products.fold(0.0, (double sum, Product p) => sum + p.stockValueAtSell);
  double get totalStockCost =>
      products.fold(0.0, (double sum, Product p) => sum + p.stockValueAtCost);
  double get totalGrossProfit =>
      activeSales.fold(0.0, (double sum, Sale s) => sum + s.totalProfit);
  double get totalRevenue =>
      activeSales.fold(0.0, (double sum, Sale s) => sum + s.totalRevenue);

  double get cartSubtotal =>
      _cart.fold(0.0, (double sum, CartLine l) => sum + l.lineTotal);
  double get cartTotal =>
      (cartSubtotal - _cartDiscount).clamp(0.0, double.infinity);
  double get cartCost =>
      _cart.fold(0.0, (double sum, CartLine l) => sum + l.lineCost);
  double get cartProfit => cartTotal - cartCost;
  double get cartMarginPercent =>
      cartTotal <= 0 ? 0 : (cartProfit / cartTotal) * 100;

  // ---- Startup Bootstrap (Instant Encrypted Local Restore + Background Sync) ----
  Future<void> bootstrap() async {
    if (_isInitialized) return;

    // 1. Hardware-bound persistent device ID
    _deviceId = await vault.getOrCreateDeviceId();

    // 2. Load any in-app saved Supabase server credentials (if not set via --dart-define)
    if (!SupabaseConfig.isConfigured) {
      final ({String url, String publishableKey})? saved =
          await vault.readSupabaseCredentials();
      if (saved != null) {
        SupabaseConfig.runtimeUrl = saved.url;
        SupabaseConfig.runtimePublishableKey = saved.publishableKey;
      }
    }

    // 3. Initialize Supabase with encrypted flutter_secure_storage auth persistence
    await _ensureSupabaseInitialized();

    // 4. Start real OS connectivity monitoring
    await syncService.startConnectivityWatch(
      onStatusChanged: notifyListeners,
      onReconnected: () {
        if (_isSignedIn && _isSetupComplete) {
          _scheduleBackgroundSync(immediate: true);
        }
      },
    );

    // 5. Fast local verification on returning device (<30ms, zero network wait!)
    final CachedVerifiedSession? cached = await vault.readVerifiedSession();
    if (cached != null && cached.deviceId == _deviceId) {
      _shopId = cached.shopId;
      _shopName = cached.shopName;
      _currency = cached.currency;
      _authUserId = cached.authUserId;
      _pendingEmail = cached.email;
      _activeUserId = cached.member.id;
      await db.loadFromDisk(_shopId);
      // Guarantee current member exists in memory even if local cache was freshly cleared
      if (currentUserOrNull == null) {
        db.saveMember(cached.member);
      }
      _isSignedIn = true;
      _isSetupComplete = true;
      _fastVerifiedLocally = true;
      _startPeriodicBackgroundSync();

      // Fire background APP_OPEN GPS tracking + silent Supabase refresh (zero UI block)
      unawaited(_recordAppOpenAndBackgroundSync(eventType: 'APP_OPEN'));
    } else if (_supabaseInitialized) {
      // Check if returning from a Gmail OAuth redirect on Web/Mobile
      final Session? liveSession = Supabase.instance.client.auth.currentSession;
      if (liveSession != null) {
        await _resolveWorkspaceAfterAuth(liveSession.user);
      }
    }

    _isInitialized = true;
    notifyListeners();
  }

  Future<bool> configureSupabaseServer({
    required String url,
    required String publishableKey,
  }) async {
    final String cleanUrl = url.trim();
    final String cleanKey = publishableKey.trim();
    if (!cleanUrl.startsWith('https://') || cleanKey.isEmpty) {
      return false;
    }
    SupabaseConfig.runtimeUrl = cleanUrl;
    SupabaseConfig.runtimePublishableKey = cleanKey;
    await vault.saveSupabaseCredentials(
      url: cleanUrl,
      publishableKey: cleanKey,
    );
    await _ensureSupabaseInitialized();
    notifyListeners();
    return _supabaseInitialized;
  }

  Future<void> _ensureSupabaseInitialized() async {
    if (_supabaseInitialized || !SupabaseConfig.isConfigured) return;
    try {
      await Supabase.initialize(
        url: SupabaseConfig.activeUrl,
        publishableKey: SupabaseConfig.activePublishableKey,
        headers: _deviceId.isNotEmpty
            ? <String, String>{'x-teal-device-id': _deviceId}
            : null,
        authOptions: const FlutterAuthClientOptions(
          localStorage: SecureSupabaseLocalStorage(),
        ),
      );
      _supabaseInitialized = true;
      _authSub?.cancel();
      _authSub = Supabase.instance.client.auth.onAuthStateChange.listen(
        (AuthState data) {
          if (data.event == AuthChangeEvent.signedIn &&
              data.session != null &&
              !_isSignedIn) {
            unawaited(_resolveWorkspaceAfterAuth(data.session!.user));
          }
        },
      );
    } catch (_) {
      // Already initialized or invalid credentials; check if client exists
      try {
        // ignore: unnecessary_statements
        Supabase.instance.client;
        _supabaseInitialized = true;
      } catch (_) {
        _supabaseInitialized = false;
      }
    }
  }

  /// Called when the app returns to foreground so the Owner sees fresh app-open locations.
  void handleAppResumed() {
    if (!_isSignedIn || !_isSetupComplete) return;
    unawaited(_recordAppOpenAndBackgroundSync(eventType: 'APP_OPEN'));
  }

  // ---- Direct Login Flows (ONLY login talks directly to Supabase!) ----
  Future<AuthActionResult> signInWithGmailOAuth() async {
    await _ensureSupabaseInitialized();
    if (!isSupabaseReady) {
      return const AuthActionResult(
        succeeded: false,
        message: 'Connect your Supabase server URL & publishable key first.',
      );
    }
    if (!isOnline) {
      return const AuthActionResult(
        succeeded: false,
        message: 'Internet connection is required for first-time login on a new device.',
      );
    }
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? null : SupabaseConfig.oauthRedirectUrl,
      );
      return const AuthActionResult(
        succeeded: true,
        message: 'Opening Google Sign-In...',
      );
    } catch (e) {
      return AuthActionResult(
        succeeded: false,
        message: 'Google Sign-In failed: $e',
      );
    }
  }

  Future<AuthActionResult> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    await _ensureSupabaseInitialized();
    if (!isSupabaseReady) {
      return const AuthActionResult(
        succeeded: false,
        message: 'Connect your Supabase server URL & publishable key first.',
      );
    }
    if (!isOnline) {
      return const AuthActionResult(
        succeeded: false,
        message: 'Internet connection is required to verify a new device.',
      );
    }
    try {
      final AuthResponse res =
          await Supabase.instance.client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final User? user = res.user;
      if (user == null) {
        return const AuthActionResult(
          succeeded: false,
          message: 'Sign-in did not return an authenticated user.',
        );
      }
      return await _resolveWorkspaceAfterAuth(user);
    } on AuthException catch (e) {
      return AuthActionResult(succeeded: false, message: e.message);
    } catch (e) {
      return AuthActionResult(succeeded: false, message: 'Login error: $e');
    }
  }

  Future<AuthActionResult> signUpWithEmailPassword({
    required String email,
    required String password,
  }) async {
    await _ensureSupabaseInitialized();
    if (!isSupabaseReady) {
      return const AuthActionResult(
        succeeded: false,
        message: 'Connect your Supabase server URL & publishable key first.',
      );
    }
    if (!isOnline) {
      return const AuthActionResult(
        succeeded: false,
        message: 'Internet connection is required to create an account.',
      );
    }
    try {
      final AuthResponse res = await Supabase.instance.client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final User? user = res.user;
      if (user == null) {
        return const AuthActionResult(
          succeeded: false,
          message: 'Could not create account. Please try again.',
        );
      }
      if (res.session == null) {
        return const AuthActionResult(
          succeeded: true,
          awaitingEmailConfirmation: true,
          message: 'Check your email inbox to confirm your account, then sign in.',
        );
      }
      return await _resolveWorkspaceAfterAuth(user);
    } on AuthException catch (e) {
      return AuthActionResult(succeeded: false, message: e.message);
    } catch (e) {
      return AuthActionResult(succeeded: false, message: 'Sign-up error: $e');
    }
  }

  /// Microsoft 365-style post-auth workspace & role resolution directly from Supabase.
  Future<AuthActionResult> _resolveWorkspaceAfterAuth(User authUser) async {
    final SupabaseClient client = Supabase.instance.client;
    final String email = (authUser.email ?? '').trim().toLowerCase();
    _authUserId = authUser.id;
    _pendingEmail = email;

    try {
      // Single SECURITY DEFINER RPC atomically binds pre-invited email -> auth.uid()
      // even though team_members UPDATE is locked to OWNER only.
      final dynamic bound = await client.rpc('bind_my_member');

      if (bound == null || bound is! Map) {
        _isSignedIn = true;
        _isSetupComplete = false;
        _fastVerifiedLocally = false;
        notifyListeners();
        return const AuthActionResult(
          succeeded: true,
          needsWorkspaceSetup: true,
          message: 'Signed in. Create your shop or enter a staff invite code.',
        );
      }

      final Map<String, dynamic> shopRow =
          Map<String, dynamic>.from(bound['shop'] as Map);
      final Map<String, dynamic> mRow =
          Map<String, dynamic>.from(bound['member'] as Map);
      final TeamMember member = TeamMember.fromJson(mRow);
      final String shopId = (shopRow['id'] ?? mRow['shop_id'] ?? '').toString();

      await _activateVerifiedWorkspace(
        shopId: shopId,
        shopName: (shopRow['name'] ?? '').toString(),
        currency: CurrencyOption.fromCode(shopRow['currency_code']?.toString()),
        member: member,
        isFreshLogin: true,
      );

      return AuthActionResult(
        succeeded: true,
        message: 'Welcome back, ${member.firstName} (${member.role.label}).',
      );
    } catch (e) {
      return AuthActionResult(
        succeeded: false,
        message: 'Could not load shop workspace: $e',
      );
    }
  }

  Future<AuthActionResult> joinShopWithInviteCode(String inviteCode) async {
    if (!isSupabaseReady) {
      return const AuthActionResult(
        succeeded: false,
        message: 'Supabase server is not connected.',
      );
    }
    try {
      final dynamic res = await Supabase.instance.client.rpc(
        'claim_invite_code',
        params: <String, dynamic>{'p_invite_code': inviteCode.trim()},
      );
      if (res == null || res is! Map) {
        return const AuthActionResult(
          succeeded: false,
          message: 'Invite code not found or inactive.',
        );
      }
      final Map<String, dynamic> shopMap =
          Map<String, dynamic>.from(res['shop'] as Map);
      final Map<String, dynamic> memMap =
          Map<String, dynamic>.from(res['member'] as Map);
      await _activateVerifiedWorkspace(
        shopId: (shopMap['id'] ?? '').toString(),
        shopName: (shopMap['name'] ?? '').toString(),
        currency: CurrencyOption.fromCode(shopMap['currency_code']?.toString()),
        member: TeamMember.fromJson(memMap),
        isFreshLogin: true,
      );
      return const AuthActionResult(
        succeeded: true,
        message: 'Joined shop workspace.',
      );
    } catch (e) {
      return AuthActionResult(
        succeeded: false,
        message: 'Failed to join with invite code: $e',
      );
    }
  }

  Future<AuthActionResult> createNewShopWorkspace({
    required String shopName,
    required CurrencyOption currency,
    required String ownerName,
  }) async {
    if (!isSupabaseReady) {
      return const AuthActionResult(
        succeeded: false,
        message: 'Supabase server is not connected.',
      );
    }
    final String cleanShop = shopName.trim();
    final String cleanOwner = ownerName.trim();
    if (cleanShop.isEmpty || cleanOwner.isEmpty) {
      return const AuthActionResult(
        succeeded: false,
        message: 'Enter both your name and shop name.',
      );
    }

    try {
      final String newShopId = generateClientId('shop');
      final String newMemberId = generateClientId('usr');
      final dynamic res = await Supabase.instance.client.rpc(
        'create_shop_workspace',
        params: <String, dynamic>{
          'p_shop_id': newShopId,
          'p_shop_name': cleanShop,
          'p_currency_code': currency.code,
          'p_member_id': newMemberId,
          'p_owner_name': cleanOwner,
        },
      );
      final Map<String, dynamic> map = Map<String, dynamic>.from(res as Map);
      final Map<String, dynamic> shopMap =
          Map<String, dynamic>.from(map['shop'] as Map);
      final Map<String, dynamic> memMap =
          Map<String, dynamic>.from(map['member'] as Map);

      await _activateVerifiedWorkspace(
        shopId: (shopMap['id'] ?? newShopId).toString(),
        shopName: (shopMap['name'] ?? cleanShop).toString(),
        currency: CurrencyOption.fromCode(shopMap['currency_code']?.toString()),
        member: TeamMember.fromJson(memMap),
        isFreshLogin: true,
      );
      return const AuthActionResult(
        succeeded: true,
        message: 'Shop workspace created.',
      );
    } catch (e) {
      return AuthActionResult(
        succeeded: false,
        message: 'Could not create shop workspace: $e',
      );
    }
  }

  /// Activates workspace immediately, seals encrypted local vault for fast future logins,
  /// and pushes device + GPS login record & pulls cloud snapshot in background!
  Future<void> _activateVerifiedWorkspace({
    required String shopId,
    required String shopName,
    required CurrencyOption currency,
    required TeamMember member,
    required bool isFreshLogin,
  }) async {
    _shopId = shopId;
    _shopName = shopName;
    _currency = currency;
    _activeUserId = member.id;
    _pendingEmail = member.email;
    _isSignedIn = true;
    _isSetupComplete = true;
    _fastVerifiedLocally = !isFreshLogin;
    _cart.clear();

    await db.loadFromDisk(_shopId);
    db.saveMember(member);
    await db.persistToDisk(_shopId);

    // Seal encrypted device-bound session so next launch on THIS device is instant!
    await vault.saveVerifiedSession(
      CachedVerifiedSession(
        deviceId: _deviceId,
        authUserId: _authUserId,
        email: member.email,
        shopId: _shopId,
        shopName: _shopName,
        currency: _currency,
        member: member,
        verifiedAt: DateTime.now(),
      ),
    );

    _startPeriodicBackgroundSync();
    notifyListeners();

    // Non-blocking background location capture + device registration + cloud sync
    unawaited(
      _recordAppOpenAndBackgroundSync(
        eventType: isFreshLogin ? 'LOGIN' : 'APP_OPEN',
      ),
    );
  }

  /// Captures real hardware info + GPS location asynchronously, writes locally,
  /// and pushes/pulls with Supabase in the background (zero UI freeze!).
  Future<void> _recordAppOpenAndBackgroundSync({
    required String eventType,
  }) async {
    if (!_isSignedIn || !_isSetupComplete || _shopId.isEmpty) return;

    _deviceMetadata ??= await deviceLocation.readDeviceMetadata(_deviceId);
    final DeviceMetadata meta = _deviceMetadata!;
    final LocationSnapshot loc = await deviceLocation.captureCurrentLocation(
      requestPermissionIfNeeded: true,
    );

    final TeamMember user = currentUser;
    final DateTime now = DateTime.now();

    // Preserve original login location if device already has a session row
    DeviceSessionRecord? existing;
    for (final DeviceSessionRecord d in db.deviceSessions) {
      if (d.deviceId == meta.deviceId && d.memberId == user.id) {
        existing = d;
        break;
      }
    }

    final DeviceSessionRecord updatedSession = DeviceSessionRecord(
      id: existing?.id ?? generateClientId('devsess'),
      shopId: _shopId,
      memberId: user.id,
      memberName: user.fullName,
      memberRole: user.role,
      deviceId: meta.deviceId,
      deviceName: meta.deviceName,
      platform: meta.platform,
      osVersion: meta.osVersion,
      loginLat: (eventType == 'LOGIN' || existing?.loginLat == null)
          ? loc.lat
          : existing?.loginLat,
      loginLng: (eventType == 'LOGIN' || existing?.loginLng == null)
          ? loc.lng
          : existing?.loginLng,
      loginLocationLabel:
          (eventType == 'LOGIN' || existing == null)
              ? loc.label
              : existing.loginLocationLabel,
      lastOpenLat: loc.lat ?? existing?.lastOpenLat,
      lastOpenLng: loc.lng ?? existing?.lastOpenLng,
      lastOpenLocationLabel:
          loc.hasCoordinates ? loc.label : (existing?.lastOpenLocationLabel ?? loc.label),
      loggedInAt: (eventType == 'LOGIN' || existing == null)
          ? now
          : existing.loggedInAt,
      lastOpenedAt: now,
      isActive: true,
      isRevoked: false,
      syncStatus: SyncStatus.pending,
    );

    db.saveDeviceSession(updatedSession);
    db.appendAppOpenLog(
      AppOpenLog(
        id: generateClientId('open'),
        shopId: _shopId,
        memberId: user.id,
        memberName: user.fullName,
        memberRole: user.role,
        deviceId: meta.deviceId,
        deviceName: meta.deviceName,
        platform: meta.platform,
        eventType: eventType,
        lat: loc.lat,
        lng: loc.lng,
        accuracyMeters: loc.accuracyMeters,
        locationLabel: loc.label,
        createdAt: now,
        syncStatus: SyncStatus.pending,
      ),
    );

    await db.persistToDisk(_shopId);
    notifyListeners();
    await runBackgroundSync();
  }

  void _startPeriodicBackgroundSync() {
    _periodicSyncTimer?.cancel();
    _periodicSyncTimer = Timer.periodic(
      const Duration(seconds: 45),
      (_) {
        if (_isSignedIn && _isSetupComplete && isOnline) {
          unawaited(runBackgroundSync());
        }
      },
    );
  }

  void _scheduleBackgroundSync({bool immediate = false}) {
    if (!_isSignedIn || !_isSetupComplete || _shopId.isEmpty) return;
    unawaited(db.persistToDisk(_shopId));
    _syncDebounce?.cancel();
    _syncDebounce = Timer(
      immediate ? Duration.zero : const Duration(milliseconds: 900),
      () => unawaited(runBackgroundSync()),
    );
  }

  Future<SyncResult> runBackgroundSync({bool manualTrigger = false}) async {
    if (!_isSignedIn || !_isSetupComplete || _shopId.isEmpty) {
      return const SyncResult(succeeded: false, message: 'Not signed in.');
    }
    final SyncResult res = await syncService.syncWithSupabase(
      shopId: _shopId,
      currentDeviceId: _deviceId,
      currentMemberId: _activeUserId,
      isOwner: isOwner,
      allowMobileData: _autoSyncOnMobileData,
      manualTrigger: manualTrigger,
    );

    // If Owner revoked this device or deactivated this member, clear vault & sign out cleanly!
    if (res.deviceRevoked || res.memberDeactivated) {
      final String oldShopId = _shopId;
      await signOut(markInactiveRemote: false);
      await db.clearDiskForShop(oldShopId);
      return res;
    }

    if (res.updatedShopName != null && res.updatedShopName!.trim().isNotEmpty) {
      _shopName = res.updatedShopName!.trim();
    }
    if (res.updatedCurrencyCode != null &&
        res.updatedCurrencyCode!.trim().isNotEmpty) {
      _currency = CurrencyOption.fromCode(res.updatedCurrencyCode);
    }

    // Refresh encrypted local vault if permissions/role/shop changed on server
    final TeamMember? freshMember = currentUserOrNull;
    if (res.succeeded && freshMember != null) {
      await vault.saveVerifiedSession(
        CachedVerifiedSession(
          deviceId: _deviceId,
          authUserId: _authUserId,
          email: freshMember.email,
          shopId: _shopId,
          shopName: _shopName,
          currency: _currency,
          member: freshMember,
          verifiedAt: DateTime.now(),
        ),
      );
    }

    notifyListeners();
    return res;
  }

  /// Owner remotely revokes any logged-in device (blocks it on server & signs out app).
  void revokeDeviceSession(String sessionId) {
    if (!isOwner) return;
    for (final DeviceSessionRecord d in db.deviceSessions) {
      if (d.id == sessionId) {
        db.saveDeviceSession(
          d.copyWith(
            isActive: false,
            isRevoked: true,
            syncStatus: SyncStatus.pending,
          ),
        );
        notifyListeners();
        _scheduleBackgroundSync(immediate: true);
        return;
      }
    }
  }

  /// Owner restores a previously revoked device right inside the app (no Table Editor needed).
  void restoreDeviceSession(String sessionId) {
    if (!isOwner) return;
    for (final DeviceSessionRecord d in db.deviceSessions) {
      if (d.id == sessionId) {
        db.saveDeviceSession(
          d.copyWith(
            isActive: false,
            isRevoked: false,
            syncStatus: SyncStatus.pending,
          ),
        );
        notifyListeners();
        _scheduleBackgroundSync(immediate: true);
        return;
      }
    }
  }

  /// Owner deactivates or reactivates a staff member.
  /// Deactivating immediately revokes all their devices and blocks all server RLS queries.
  void setMemberActive(String memberId, bool active) {
    if (!isOwner) return;
    for (final TeamMember m in db.teamMembers) {
      if (m.id == memberId && m.role != UserRole.owner) {
        db.saveMember(
          m.copyWith(isActive: active, syncStatus: SyncStatus.synced),
        );
        if (!active) {
          for (final DeviceSessionRecord d in db.deviceSessions.toList()) {
            if (d.memberId == memberId) {
              db.saveDeviceSession(
                d.copyWith(
                  isActive: false,
                  isRevoked: true,
                  syncStatus: SyncStatus.synced,
                ),
              );
            }
          }
        }
        notifyListeners();
        if (isSupabaseReady) {
          unawaited(
            Supabase.instance.client
                .rpc(
                  'set_member_active',
                  params: <String, dynamic>{
                    'p_member_id': memberId,
                    'p_active': active,
                  },
                )
                .then((_) => _scheduleBackgroundSync(immediate: true))
                .catchError((_) {
                  // Fallback: keep member PENDING so background sync retries
                  db.saveMember(
                    m.copyWith(isActive: active, syncStatus: SyncStatus.pending),
                  );
                  notifyListeners();
                }),
          );
        }
        return;
      }
    }
  }

  Future<void> signOut({bool markInactiveRemote = true}) async {
    if (markInactiveRemote && isSupabaseReady && _shopId.isNotEmpty) {
      for (final DeviceSessionRecord d in db.deviceSessions) {
        if (d.deviceId == _deviceId && d.memberId == _activeUserId) {
          try {
            await Supabase.instance.client
                .from('device_sessions')
                .update(<String, dynamic>{'is_active': false})
                .eq('id', d.id);
          } catch (_) {}
          break;
        }
      }
    }

    _periodicSyncTimer?.cancel();
    _syncDebounce?.cancel();
    await vault.clearVerifiedSession();
    if (_supabaseInitialized) {
      try {
        await Supabase.instance.client.auth.signOut();
      } catch (_) {}
    }

    _isSignedIn = false;
    _isSetupComplete = false;
    _fastVerifiedLocally = false;
    _shopId = '';
    _shopName = '';
    _authUserId = '';
    _activeUserId = '';
    _pendingEmail = '';
    _cart.clear();
    db.clearAll();
    notifyListeners();
  }

  // ---- Profile & Settings ----
  void updateShopProfile({String? shopName}) {
    if (shopName == null || shopName.trim().isEmpty) return;
    _shopName = shopName.trim();
    notifyListeners();
    if (isSupabaseReady && _shopId.isNotEmpty) {
      unawaited(
        Supabase.instance.client
            .from('shops')
            .update(<String, dynamic>{'name': _shopName})
            .eq('id', _shopId)
            .catchError((_) {}),
      );
    }
    final TeamMember? u = currentUserOrNull;
    if (u != null) {
      unawaited(
        vault.saveVerifiedSession(
          CachedVerifiedSession(
            deviceId: _deviceId,
            authUserId: _authUserId,
            email: u.email,
            shopId: _shopId,
            shopName: _shopName,
            currency: _currency,
            member: u,
            verifiedAt: DateTime.now(),
          ),
        ),
      );
    }
  }

  void setCurrency(CurrencyOption option) {
    _currency = option;
    notifyListeners();
    if (isSupabaseReady && _shopId.isNotEmpty && isOwner) {
      unawaited(
        Supabase.instance.client
            .from('shops')
            .update(<String, dynamic>{'currency_code': option.code})
            .eq('id', _shopId)
            .catchError((_) {}),
      );
    }
  }

  void setAutoSyncOnMobileData(bool value) {
    _autoSyncOnMobileData = value;
    notifyListeners();
    if (value && isOnline && pendingSyncCount > 0) {
      _scheduleBackgroundSync(immediate: true);
    }
  }

  // ---- Catalog & Queries ----
  Product? findProductById(String id) {
    for (final Product p in db.products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Product? findProductBySkuOrBarcode(String query) {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final Product p in products) {
      if (p.sku.toLowerCase() == q ||
          p.barcode.toLowerCase() == q ||
          p.name.toLowerCase().contains(q)) {
        return p;
      }
    }
    return null;
  }

  List<Sale> salesForCurrentUser() {
    if (canViewAllSales) return sales;
    return sales
        .where((Sale s) => s.recordedById == currentUser.id)
        .toList();
  }

  // ---- Products & Stock (Instant local write + background Supabase push) ----
  void addProduct({
    required String name,
    required String sku,
    required String category,
    required String unitLabel,
    required double costPrice,
    required double sellingPrice,
    required double quantity,
    required double lowStockThreshold,
    String? supplierId,
    String supplierName = '',
  }) {
    final String pid = generateClientId('prod');
    final String cleanName = name.trim();
    final String autoSku =
        '${initialsFromName(cleanName)}-${(db.products.length + 1).toString().padLeft(3, '0')}';
    final String finalSku =
        sku.trim().isEmpty ? autoSku : sku.trim().toUpperCase();

    final Product product = Product(
      id: pid,
      name: cleanName,
      sku: finalSku,
      barcode: finalSku,
      category: category.trim().isEmpty ? 'General' : category.trim(),
      unitLabel: unitLabel.trim().isEmpty ? 'piece' : unitLabel.trim(),
      costPrice: costPrice,
      sellingPrice: sellingPrice,
      quantity: quantity,
      lowStockThreshold: lowStockThreshold,
      supplierId: supplierId,
      supplierName: supplierName.trim(),
      lastRestockedAt: DateTime.now(),
      syncStatus: 'PENDING',
    );
    db.saveProduct(product);
    db.appendMovement(
      StockMovement(
        id: generateClientId('mov'),
        productId: pid,
        actorId: currentUser.id,
        deltaQty: quantity,
        reason: MovementReason.initStock,
        refId: pid,
        syncStatus: SyncStatus.pending,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    _scheduleBackgroundSync();
  }

  void updateProduct(Product updated) {
    db.saveProduct(updated.copyWith(syncStatus: 'PENDING'));
    notifyListeners();
    _scheduleBackgroundSync();
  }

  void restockProduct(String productId, double addQty) {
    final Product? p = findProductById(productId);
    if (p == null || addQty <= 0) return;
    db.saveProduct(
      p.copyWith(
        quantity: p.quantity + addQty,
        lastRestockedAt: DateTime.now(),
      ),
    );
    db.appendMovement(
      StockMovement(
        id: generateClientId('mov'),
        productId: p.id,
        actorId: currentUser.id,
        deltaQty: addQty,
        reason: MovementReason.restockPo,
        syncStatus: SyncStatus.pending,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    _scheduleBackgroundSync();
  }

  void archiveProduct(String productId) {
    final Product? p = findProductById(productId);
    if (p == null) return;
    db.saveProduct(p.copyWith(isArchived: true, syncStatus: 'PENDING'));
    _cart.removeWhere((CartLine line) => line.productId == productId);
    notifyListeners();
    _scheduleBackgroundSync();
  }

  // ---- Multi-Item Record Sale Bill Builder (guards against selling past live stock) ----
  /// Returns true if added/incremented within stock, false if out of stock or capped.
  bool addProductToBill(String productId, {double qty = 1}) {
    final Product? p = findProductById(productId);
    if (p == null || p.quantity <= 0) return false;
    final int idx = _cart.indexWhere((CartLine c) => c.productId == productId);
    if (idx >= 0) {
      final CartLine cur = _cart[idx];
      final double desired = cur.quantity + qty;
      if (desired > p.quantity + 0.0001) {
        _cart[idx] = cur.copyWith(quantity: p.quantity);
        notifyListeners();
        return false;
      }
      _cart[idx] = cur.copyWith(quantity: desired);
    } else {
      final double initialQty = qty > p.quantity ? p.quantity : qty;
      _cart.add(
        CartLine(
          productId: p.id,
          productName: p.name,
          unitLabel: p.unitLabel,
          unitCost: p.costPrice,
          unitPrice: p.sellingPrice,
          availableStock: p.quantity,
          quantity: initialQty,
        ),
      );
    }
    notifyListeners();
    return true;
  }

  /// Returns true if exact quantity applied, false if clamped to available stock.
  bool setBillLineQty(String productId, double qty) {
    final int idx = _cart.indexWhere((CartLine c) => c.productId == productId);
    if (idx < 0) return true;
    if (qty <= 0) {
      _cart.removeAt(idx);
      notifyListeners();
      return true;
    }
    final Product? p = findProductById(productId);
    final double maxStock = p?.quantity ?? _cart[idx].availableStock;
    if (qty > maxStock + 0.0001) {
      _cart[idx] = _cart[idx].copyWith(quantity: maxStock);
      notifyListeners();
      return false;
    }
    _cart[idx] = _cart[idx].copyWith(quantity: qty);
    notifyListeners();
    return true;
  }

  void removeBillLine(String productId) {
    _cart.removeWhere((CartLine c) => c.productId == productId);
    notifyListeners();
  }

  void clearBill() {
    _cart.clear();
    _cartDiscount = 0;
    _cartCustomerName = '';
    _cartPaymentMethod = PaymentMethod.cash;
    notifyListeners();
  }

  void setCartPaymentMethod(PaymentMethod method) {
    _cartPaymentMethod = method;
    notifyListeners();
  }

  void setCartDiscount(double discount) {
    _cartDiscount = discount.clamp(0.0, cartSubtotal);
    notifyListeners();
  }

  void setCartCustomerName(String name) {
    _cartCustomerName = name.trim();
    notifyListeners();
  }

  String _nextDynamicReceiptNo() {
    final int seq = db.sales.length + 1;
    final String tag = _deviceId.length > 4
        ? _deviceId.substring(_deviceId.length - 4).toUpperCase()
        : 'DEV';
    return '#${seq.toString().padLeft(4, '0')}-$tag';
  }

  /// Instant local write + silent background Supabase upload (zero lag!).
  Sale? commitRecordSale() {
    if (_cart.isEmpty) return null;
    final String saleId = generateClientId('sale');
    final String receiptNo = _nextDynamicReceiptNo();
    final DateTime now = DateTime.now();

    final List<SaleItem> lineItems = _cart.map((CartLine line) {
      return SaleItem(
        id: generateClientId('si'),
        saleId: saleId,
        productId: line.productId,
        productName: line.productName,
        unitLabel: line.unitLabel,
        quantitySold: line.quantity,
        unitCost: line.unitCost,
        unitPrice: line.unitPrice,
      );
    }).toList();

    final Sale sale = Sale(
      id: saleId,
      receiptNo: receiptNo,
      recordedById: currentUser.id,
      recordedByName: currentUser.firstName,
      items: lineItems,
      discountAmount: _cartDiscount,
      customerName: _cartCustomerName,
      paymentMethod: _cartPaymentMethod,
      syncStatus: SyncStatus.pending,
      createdAt: now,
    );

    db.saveSale(sale);
    for (final SaleItem item in lineItems) {
      final Product? p = findProductById(item.productId);
      if (p != null) {
        final double nextQty =
            (p.quantity - item.quantitySold).clamp(0.0, 999999.0);
        db.saveProduct(p.copyWith(quantity: nextQty));
      }
      db.appendMovement(
        StockMovement(
          id: generateClientId('mov'),
          productId: item.productId,
          actorId: currentUser.id,
          deltaQty: -item.quantitySold,
          reason: MovementReason.sale,
          refId: saleId,
          syncStatus: SyncStatus.pending,
          createdAt: now,
        ),
      );
    }

    clearBill();
    notifyListeners();
    _scheduleBackgroundSync();
    return sale;
  }

  bool voidSaleAndRestoreStock(String saleId) {
    Sale? target;
    for (final Sale s in db.sales) {
      if (s.id == saleId) {
        target = s;
        break;
      }
    }
    if (target == null || target.isVoided) return false;

    db.saveSale(target.copyWith(isVoided: true, syncStatus: SyncStatus.pending));
    for (final SaleItem item in target.items) {
      final Product? p = findProductById(item.productId);
      if (p != null) {
        db.saveProduct(
          p.copyWith(
            quantity: p.quantity + item.quantitySold,
          ),
        );
      }
      db.appendMovement(
        StockMovement(
          id: generateClientId('mov'),
          productId: item.productId,
          actorId: currentUser.id,
          deltaQty: item.quantitySold,
          reason: MovementReason.voidSale,
          refId: saleId,
          syncStatus: SyncStatus.pending,
          createdAt: DateTime.now(),
        ),
      );
    }
    notifyListeners();
    _scheduleBackgroundSync();
    return true;
  }

  // ---- Suppliers & Purchase Orders ----
  Supplier addSupplier({
    required String name,
    String phone = '',
    String email = '',
    String notes = '',
  }) {
    final Supplier supplier = Supplier(
      id: generateClientId('sup'),
      name: name.trim(),
      contactPhone: phone.trim(),
      email: email.trim(),
      notes: notes.trim(),
      syncStatus: SyncStatus.pending,
    );
    db.saveSupplier(supplier);
    notifyListeners();
    _scheduleBackgroundSync();
    return supplier;
  }

  void createPurchaseOrder({
    required Supplier supplier,
    required Product product,
    required String unitLabel,
    required double qtyOrdered,
    required double unitCost,
    required String etaLabel,
  }) {
    db.savePurchaseOrder(
      PurchaseOrder(
        id: generateClientId('po'),
        supplierId: supplier.id,
        supplierName: supplier.name,
        productId: product.id,
        productName: product.name,
        unitLabel: unitLabel,
        qtyOrdered: qtyOrdered,
        unitCost: unitCost,
        status: PoStatus.pending,
        etaLabel: etaLabel.trim().isEmpty ? 'TBD' : etaLabel.trim(),
        syncStatus: SyncStatus.pending,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    _scheduleBackgroundSync();
  }

  void markPoReceived(String poId) {
    PurchaseOrder? target;
    for (final PurchaseOrder po in db.purchaseOrders) {
      if (po.id == poId) {
        target = po;
        break;
      }
    }
    if (target == null || target.status == PoStatus.received) return;
    db.savePurchaseOrder(
      target.copyWith(status: PoStatus.received, syncStatus: SyncStatus.pending),
    );
    restockProduct(target.productId, target.qtyOrdered);
  }

  // ---- Team, Admin Promotion & Permissions ----
  void updateMemberPermissions(String memberId, MemberPermissions updated) {
    for (final TeamMember m in db.teamMembers) {
      if (m.id == memberId && m.role != UserRole.owner) {
        db.saveMember(
          m.copyWith(permissions: updated, syncStatus: SyncStatus.pending),
        );
        notifyListeners();
        _scheduleBackgroundSync();
        return;
      }
    }
  }

  void promoteToAdmin(String memberId) {
    for (final TeamMember m in db.teamMembers) {
      if (m.id == memberId && m.role == UserRole.attendant) {
        db.saveMember(
          m.copyWith(
            role: UserRole.admin,
            permissions: MemberPermissions.forRole(UserRole.admin),
            syncStatus: SyncStatus.pending,
          ),
        );
        notifyListeners();
        _scheduleBackgroundSync();
        return;
      }
    }
  }

  void demoteToAttendant(String memberId) {
    for (final TeamMember m in db.teamMembers) {
      if (m.id == memberId && m.role == UserRole.admin) {
        db.saveMember(
          m.copyWith(
            role: UserRole.attendant,
            permissions: MemberPermissions.forRole(UserRole.attendant),
            syncStatus: SyncStatus.pending,
          ),
        );
        notifyListeners();
        _scheduleBackgroundSync();
        return;
      }
    }
  }

  String inviteMember({
    required String fullName,
    required String email,
    String contact = '',
    required UserRole role,
    required MemberPermissions permissions,
  }) {
    const String chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final Random rng = Random.secure();
    final String suffix =
        List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
    final String code = 'TEAL-$suffix';
    db.saveMember(
      TeamMember(
        id: generateClientId('usr'),
        fullName: fullName.trim(),
        email: email.trim().toLowerCase(),
        contact: contact.trim(),
        role: role,
        permissions: permissions,
        pendingInviteCode: code,
        syncStatus: SyncStatus.pending,
      ),
    );
    notifyListeners();
    _scheduleBackgroundSync(immediate: true);
    return code;
  }

  // ---- Live 7-Day Weekly Analytics ----
  WeeklySeriesData weeklyAnalytics() {
    const List<String> weekdayShort = [
      'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
    ];
    final DateTime now = DateTime.now();
    final DateTime todayStart = DateTime(now.year, now.month, now.day);
    final List<String> labels = [];
    final List<double> rev = List<double>.filled(7, 0.0);
    final List<double> cost = List<double>.filled(7, 0.0);

    for (int i = 0; i < 7; i++) {
      final DateTime day = todayStart.subtract(Duration(days: 6 - i));
      labels.add(i == 6 ? 'Today' : weekdayShort[day.weekday - 1]);
    }

    for (final Sale s in activeSales) {
      final DateTime sDay =
          DateTime(s.createdAt.year, s.createdAt.month, s.createdAt.day);
      final int diff = todayStart.difference(sDay).inDays;
      if (diff >= 0 && diff < 7) {
        final int idx = 6 - diff;
        rev[idx] += s.totalRevenue;
        cost[idx] += s.totalCogs;
      }
    }

    return WeeklySeriesData(
      dayLabels: labels,
      revenuePoints: rev,
      costPoints: cost,
      totalRevenue: rev.fold(0.0, (double a, double b) => a + b),
      totalCost: cost.fold(0.0, (double a, double b) => a + b),
    );
  }

  Map<PaymentMethod, double> paymentBreakdown({int days = 7}) {
    final DateTime cutoff = DateTime.now().subtract(Duration(days: days));
    final Map<PaymentMethod, double> map = {
      PaymentMethod.transfer: 0,
      PaymentMethod.cash: 0,
      PaymentMethod.posCard: 0,
    };
    for (final Sale s in activeSales) {
      if (s.createdAt.isAfter(cutoff)) {
        map[s.paymentMethod] = (map[s.paymentMethod] ?? 0) + s.totalRevenue;
      }
    }
    return map;
  }

  List<MapEntry<String, double>> topSellingRevenue({int days = 7}) {
    final DateTime cutoff = DateTime.now().subtract(Duration(days: days));
    final Map<String, double> totals = {};
    for (final Sale s in activeSales) {
      if (!s.createdAt.isAfter(cutoff)) continue;
      for (final SaleItem item in s.items) {
        totals[item.productName] =
            (totals[item.productName] ?? 0) + item.lineTotal;
      }
    }
    final List<MapEntry<String, double>> entries = totals.entries.toList();
    entries.sort((MapEntry<String, double> a, MapEntry<String, double> b) =>
        b.value.compareTo(a.value));
    return entries;
  }

  @override
  void dispose() {
    _syncDebounce?.cancel();
    _periodicSyncTimer?.cancel();
    _authSub?.cancel();
    syncService.dispose();
    super.dispose();
  }
}
