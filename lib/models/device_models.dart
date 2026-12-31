import 'package:stocklite/models/sale_models.dart';
import 'package:stocklite/models/team_models.dart';

class DeviceSessionRecord {
  final String id;
  final String shopId;
  final String memberId;
  final String memberName;
  final UserRole memberRole;
  final String deviceId;
  final String deviceName;
  final String platform;
  final String osVersion;
  final double? loginLat;
  final double? loginLng;
  final String loginLocationLabel;
  final double? lastOpenLat;
  final double? lastOpenLng;
  final String lastOpenLocationLabel;
  final DateTime loggedInAt;
  final DateTime lastOpenedAt;
  final bool isActive;
  final bool isRevoked;
  final SyncStatus syncStatus;

  const DeviceSessionRecord({
    required this.id,
    required this.shopId,
    required this.memberId,
    required this.memberName,
    required this.memberRole,
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    this.osVersion = '',
    this.loginLat,
    this.loginLng,
    this.loginLocationLabel = 'Location unavailable',
    this.lastOpenLat,
    this.lastOpenLng,
    this.lastOpenLocationLabel = 'Location unavailable',
    required this.loggedInAt,
    required this.lastOpenedAt,
    this.isActive = true,
    this.isRevoked = false,
    this.syncStatus = SyncStatus.pending,
  });

  String? get lastOpenMapsUrl => (lastOpenLat != null && lastOpenLng != null)
      ? 'https://www.google.com/maps/search/?api=1&query=$lastOpenLat,$lastOpenLng'
      : null;

  String? get loginMapsUrl => (loginLat != null && loginLng != null)
      ? 'https://www.google.com/maps/search/?api=1&query=$loginLat,$loginLng'
      : null;

  DeviceSessionRecord copyWith({
    double? lastOpenLat,
    double? lastOpenLng,
    String? lastOpenLocationLabel,
    DateTime? lastOpenedAt,
    bool? isActive,
    bool? isRevoked,
    SyncStatus? syncStatus,
  }) {
    return DeviceSessionRecord(
      id: id,
      shopId: shopId,
      memberId: memberId,
      memberName: memberName,
      memberRole: memberRole,
      deviceId: deviceId,
      deviceName: deviceName,
      platform: platform,
      osVersion: osVersion,
      loginLat: loginLat,
      loginLng: loginLng,
      loginLocationLabel: loginLocationLabel,
      lastOpenLat: lastOpenLat ?? this.lastOpenLat,
      lastOpenLng: lastOpenLng ?? this.lastOpenLng,
      lastOpenLocationLabel:
          lastOpenLocationLabel ?? this.lastOpenLocationLabel,
      loggedInAt: loggedInAt,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      isActive: isActive ?? this.isActive,
      isRevoked: isRevoked ?? this.isRevoked,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'shop_id': shopId,
        'member_id': memberId,
        'member_name': memberName,
        'member_role': memberRole.label,
        'device_id': deviceId,
        'device_name': deviceName,
        'platform': platform,
        'os_version': osVersion,
        'login_lat': loginLat,
        'login_lng': loginLng,
        'login_location_label': loginLocationLabel,
        'last_open_lat': lastOpenLat,
        'last_open_lng': lastOpenLng,
        'last_open_location_label': lastOpenLocationLabel,
        'logged_in_at': loggedInAt.toUtc().toIso8601String(),
        'last_opened_at': lastOpenedAt.toUtc().toIso8601String(),
        'is_active': isActive,
        'is_revoked': isRevoked,
        'sync_status': syncStatus.label,
      };

  Map<String, dynamic> toSupabaseRow() {
    final Map<String, dynamic> row = toJson();
    row.remove('sync_status');
    return row;
  }

  factory DeviceSessionRecord.fromJson(
    Map<String, dynamic> j, {
    SyncStatus defaultSyncStatus = SyncStatus.synced,
  }) =>
      DeviceSessionRecord(
        id: (j['id'] ?? '').toString(),
        shopId: (j['shop_id'] ?? '').toString(),
        memberId: (j['member_id'] ?? '').toString(),
        memberName: (j['member_name'] ?? '').toString(),
        memberRole: UserRole.fromString(j['member_role']?.toString()),
        deviceId: (j['device_id'] ?? '').toString(),
        deviceName: (j['device_name'] ?? 'Unknown device').toString(),
        platform: (j['platform'] ?? '').toString(),
        osVersion: (j['os_version'] ?? '').toString(),
        loginLat: _optDouble(j['login_lat']),
        loginLng: _optDouble(j['login_lng']),
        loginLocationLabel:
            (j['login_location_label'] ?? 'Location unavailable').toString(),
        lastOpenLat: _optDouble(j['last_open_lat']),
        lastOpenLng: _optDouble(j['last_open_lng']),
        lastOpenLocationLabel:
            (j['last_open_location_label'] ?? 'Location unavailable')
                .toString(),
        loggedInAt: DateTime.tryParse((j['logged_in_at'] ?? '').toString())
                ?.toLocal() ??
            DateTime.now(),
        lastOpenedAt: DateTime.tryParse((j['last_opened_at'] ?? '').toString())
                ?.toLocal() ??
            DateTime.now(),
        isActive: j['is_active'] != false,
        isRevoked: j['is_revoked'] == true,
        syncStatus: j['sync_status'] != null
            ? SyncStatus.fromString(j['sync_status'].toString())
            : defaultSyncStatus,
      );
}

class AppOpenLog {
  final String id;
  final String shopId;
  final String memberId;
  final String memberName;
  final UserRole memberRole;
  final String deviceId;
  final String deviceName;
  final String platform;
  final String eventType; // 'LOGIN' | 'APP_OPEN'
  final double? lat;
  final double? lng;
  final double? accuracyMeters;
  final String locationLabel;
  final DateTime createdAt;
  final SyncStatus syncStatus;

  const AppOpenLog({
    required this.id,
    required this.shopId,
    required this.memberId,
    required this.memberName,
    required this.memberRole,
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    required this.eventType,
    this.lat,
    this.lng,
    this.accuracyMeters,
    required this.locationLabel,
    required this.createdAt,
    this.syncStatus = SyncStatus.pending,
  });

  String? get mapsUrl => (lat != null && lng != null)
      ? 'https://www.google.com/maps/search/?api=1&query=$lat,$lng'
      : null;

  AppOpenLog copyWith({SyncStatus? syncStatus}) => AppOpenLog(
        id: id,
        shopId: shopId,
        memberId: memberId,
        memberName: memberName,
        memberRole: memberRole,
        deviceId: deviceId,
        deviceName: deviceName,
        platform: platform,
        eventType: eventType,
        lat: lat,
        lng: lng,
        accuracyMeters: accuracyMeters,
        locationLabel: locationLabel,
        createdAt: createdAt,
        syncStatus: syncStatus ?? this.syncStatus,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'shop_id': shopId,
        'member_id': memberId,
        'member_name': memberName,
        'member_role': memberRole.label,
        'device_id': deviceId,
        'device_name': deviceName,
        'platform': platform,
        'event_type': eventType,
        'lat': lat,
        'lng': lng,
        'accuracy_meters': accuracyMeters,
        'location_label': locationLabel,
        'created_at': createdAt.toUtc().toIso8601String(),
        'sync_status': syncStatus.label,
      };

  Map<String, dynamic> toSupabaseRow() {
    final Map<String, dynamic> row = toJson();
    row.remove('sync_status');
    return row;
  }

  factory AppOpenLog.fromJson(
    Map<String, dynamic> j, {
    SyncStatus defaultSyncStatus = SyncStatus.synced,
  }) =>
      AppOpenLog(
        id: (j['id'] ?? '').toString(),
        shopId: (j['shop_id'] ?? '').toString(),
        memberId: (j['member_id'] ?? '').toString(),
        memberName: (j['member_name'] ?? '').toString(),
        memberRole: UserRole.fromString(j['member_role']?.toString()),
        deviceId: (j['device_id'] ?? '').toString(),
        deviceName: (j['device_name'] ?? 'Unknown device').toString(),
        platform: (j['platform'] ?? '').toString(),
        eventType: (j['event_type'] ?? 'APP_OPEN').toString(),
        lat: _optDouble(j['lat']),
        lng: _optDouble(j['lng']),
        accuracyMeters: _optDouble(j['accuracy_meters']),
        locationLabel:
            (j['location_label'] ?? 'Location unavailable').toString(),
        createdAt: DateTime.tryParse((j['created_at'] ?? '').toString())
                ?.toLocal() ??
            DateTime.now(),
        syncStatus: j['sync_status'] != null
            ? SyncStatus.fromString(j['sync_status'].toString())
            : defaultSyncStatus,
      );
}

double? _optDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}
