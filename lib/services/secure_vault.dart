import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/team_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Custom encrypted Supabase auth session storage using flutter_secure_storage
/// (Android RSA OAEP + AES-GCM, iOS Keychain, Windows DPAPI, WebCrypto AES-GCM).
class SecureSupabaseLocalStorage extends LocalStorage {
  final FlutterSecureStorage _storage;

  const SecureSupabaseLocalStorage([
    this._storage = const FlutterSecureStorage(),
  ]);

  static const String _sessionKey = 'teal_supabase_auth_session_v1';

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async {
    try {
      return await _storage.containsKey(key: _sessionKey);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> accessToken() async {
    try {
      return await _storage.read(key: _sessionKey);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> persistSession(String persistSessionString) async {
    try {
      await _storage.write(key: _sessionKey, value: persistSessionString);
    } catch (_) {}
  }

  @override
  Future<void> removePersistedSession() async {
    try {
      await _storage.delete(key: _sessionKey);
    } catch (_) {}
  }
}

/// Encrypted device-bound verified user profile stored after direct login.
/// Allows returning launches on the SAME device to verify locally in <30ms
/// without waiting on Supabase network round-trips.
class CachedVerifiedSession {
  final String deviceId;
  final String authUserId;
  final String email;
  final String shopId;
  final String shopName;
  final CurrencyOption currency;
  final TeamMember member;
  final DateTime verifiedAt;

  const CachedVerifiedSession({
    required this.deviceId,
    required this.authUserId,
    required this.email,
    required this.shopId,
    required this.shopName,
    required this.currency,
    required this.member,
    required this.verifiedAt,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'device_id': deviceId,
        'auth_user_id': authUserId,
        'email': email,
        'shop_id': shopId,
        'shop_name': shopName,
        'currency_code': currency.code,
        'member': member.toJson(),
        'verified_at': verifiedAt.toUtc().toIso8601String(),
      };

  factory CachedVerifiedSession.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> memberMap =
        (j['member'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    return CachedVerifiedSession(
      deviceId: (j['device_id'] ?? '').toString(),
      authUserId: (j['auth_user_id'] ?? '').toString(),
      email: (j['email'] ?? '').toString(),
      shopId: (j['shop_id'] ?? '').toString(),
      shopName: (j['shop_name'] ?? '').toString(),
      currency: CurrencyOption.fromCode(j['currency_code']?.toString()),
      member: TeamMember.fromJson(memberMap),
      verifiedAt: DateTime.tryParse((j['verified_at'] ?? '').toString())
              ?.toLocal() ??
          DateTime.now(),
    );
  }
}

/// Hardware-encrypted vault managing:
/// 1. Stable per-device UUID (`device_id`)
/// 2. Encrypted returning-user verified session (instant local login)
/// 3. Optional encrypted Supabase URL / Publishable Key configured in-app
class DeviceSessionVault {
  final FlutterSecureStorage _storage;

  const DeviceSessionVault([this._storage = const FlutterSecureStorage()]);

  static const String _deviceIdKey = 'teal_device_uid_v1';
  static const String _verifiedSessionKey = 'teal_verified_session_v1';
  static const String _sbUrlKey = 'teal_supabase_url_v1';
  static const String _sbKeyKey = 'teal_supabase_key_v1';

  Future<String> getOrCreateDeviceId() async {
    try {
      final String? existing = await _storage.read(key: _deviceIdKey);
      if (existing != null && existing.trim().isNotEmpty) {
        return existing.trim();
      }
      final String fresh = generateClientId('dev');
      await _storage.write(key: _deviceIdKey, value: fresh);
      return fresh;
    } catch (_) {
      return generateClientId('dev');
    }
  }

  Future<void> saveVerifiedSession(CachedVerifiedSession session) async {
    try {
      await _storage.write(
        key: _verifiedSessionKey,
        value: jsonEncode(session.toJson()),
      );
    } catch (_) {}
  }

  Future<CachedVerifiedSession?> readVerifiedSession() async {
    try {
      final String? raw = await _storage.read(key: _verifiedSessionKey);
      if (raw == null || raw.isEmpty) return null;
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final CachedVerifiedSession parsed =
          CachedVerifiedSession.fromJson(decoded);
      if (parsed.shopId.isEmpty || parsed.member.id.isEmpty) return null;
      return parsed;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearVerifiedSession() async {
    try {
      await _storage.delete(key: _verifiedSessionKey);
    } catch (_) {}
  }

  Future<void> saveSupabaseCredentials({
    required String url,
    required String publishableKey,
  }) async {
    try {
      await _storage.write(key: _sbUrlKey, value: url.trim());
      await _storage.write(key: _sbKeyKey, value: publishableKey.trim());
    } catch (_) {}
  }

  Future<({String url, String publishableKey})?>
      readSupabaseCredentials() async {
    try {
      final String? u = await _storage.read(key: _sbUrlKey);
      final String? k = await _storage.read(key: _sbKeyKey);
      if (u != null && u.isNotEmpty && k != null && k.isNotEmpty) {
        return (url: u, publishableKey: k);
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
