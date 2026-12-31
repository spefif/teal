import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:geolocator/geolocator.dart';

class DeviceMetadata {
  final String deviceId;
  final String deviceName;
  final String platform;
  final String osVersion;

  const DeviceMetadata({
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    required this.osVersion,
  });
}

class LocationSnapshot {
  final double? lat;
  final double? lng;
  final double? accuracyMeters;
  final String label;

  const LocationSnapshot({
    this.lat,
    this.lng,
    this.accuracyMeters,
    required this.label,
  });

  bool get hasCoordinates => lat != null && lng != null;
}

/// Collects real hardware info (`device_info_plus`) and GPS coordinates (`geolocator`)
/// completely asynchronously so opening the app or logging in is never blocked.
class DeviceLocationService {
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  Future<DeviceMetadata> readDeviceMetadata(String stableDeviceId) async {
    try {
      if (kIsWeb) {
        final WebBrowserInfo info = await _deviceInfo.webBrowserInfo;
        final String browser = info.browserName.name.toUpperCase();
        final String hostPlatform = (info.platform ?? 'Web').trim();
        return DeviceMetadata(
          deviceId: stableDeviceId,
          deviceName: '$browser on $hostPlatform',
          platform: 'Web',
          osVersion: info.userAgent?.split(' ').take(3).join(' ') ?? 'Browser',
        );
      }

      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final AndroidDeviceInfo info = await _deviceInfo.androidInfo;
          final String brand = info.manufacturer.trim();
          final String model = info.model.trim();
          final String label = model.toLowerCase().startsWith(brand.toLowerCase())
              ? model
              : '$brand $model'.trim();
          return DeviceMetadata(
            deviceId: stableDeviceId,
            deviceName: label.isEmpty ? 'Android Device' : label,
            platform: 'Android',
            osVersion: 'Android ${info.version.release}',
          );
        case TargetPlatform.iOS:
          final IosDeviceInfo info = await _deviceInfo.iosInfo;
          return DeviceMetadata(
            deviceId: stableDeviceId,
            deviceName: info.name.isNotEmpty ? info.name : info.utsname.machine,
            platform: 'iOS',
            osVersion: '${info.systemName} ${info.systemVersion}',
          );
        case TargetPlatform.windows:
          final WindowsDeviceInfo info = await _deviceInfo.windowsInfo;
          return DeviceMetadata(
            deviceId: stableDeviceId,
            deviceName: info.computerName.isNotEmpty
                ? info.computerName
                : 'Windows PC',
            platform: 'Windows',
            osVersion: info.productName,
          );
        case TargetPlatform.macOS:
          final MacOsDeviceInfo info = await _deviceInfo.macOsInfo;
          return DeviceMetadata(
            deviceId: stableDeviceId,
            deviceName: info.computerName.isNotEmpty
                ? info.computerName
                : info.model,
            platform: 'macOS',
            osVersion: info.osRelease,
          );
        case TargetPlatform.linux:
          final LinuxDeviceInfo info = await _deviceInfo.linuxInfo;
          return DeviceMetadata(
            deviceId: stableDeviceId,
            deviceName: info.prettyName,
            platform: 'Linux',
            osVersion: info.version ?? '',
          );
        case TargetPlatform.fuchsia:
          return DeviceMetadata(
            deviceId: stableDeviceId,
            deviceName: 'Fuchsia Device',
            platform: 'Fuchsia',
            osVersion: '',
          );
      }
    } catch (_) {
      return DeviceMetadata(
        deviceId: stableDeviceId,
        deviceName: kIsWeb ? 'Web Browser' : defaultTargetPlatform.name,
        platform: kIsWeb ? 'Web' : defaultTargetPlatform.name,
        osVersion: '',
      );
    }
  }

  /// Captures real GPS coordinates with graceful permission handling and short timeout.
  Future<LocationSnapshot> captureCurrentLocation({
    bool requestPermissionIfNeeded = true,
  }) async {
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationSnapshot(label: 'Location services off');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied &&
          requestPermissionIfNeeded) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const LocationSnapshot(label: 'Location permission denied');
      }

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 7),
          ),
        );
      } catch (_) {
        if (!kIsWeb) {
          pos = await Geolocator.getLastKnownPosition();
        }
      }

      if (pos == null) {
        return const LocationSnapshot(label: 'GPS fix timed out');
      }

      return LocationSnapshot(
        lat: pos.latitude,
        lng: pos.longitude,
        accuracyMeters: pos.accuracy,
        label: _formatCoordinates(pos.latitude, pos.longitude, pos.accuracy),
      );
    } catch (_) {
      return const LocationSnapshot(label: 'Location unavailable');
    }
  }

  String _formatCoordinates(double lat, double lng, double accuracy) {
    final String ns = lat >= 0 ? 'N' : 'S';
    final String ew = lng >= 0 ? 'E' : 'W';
    final String latStr = lat.abs().toStringAsFixed(4);
    final String lngStr = lng.abs().toStringAsFixed(4);
    final String accStr =
        accuracy > 0 ? ' (±${accuracy.round()}m)' : '';
    return '$latStr° $ns, $lngStr° $ew$accStr';
  }
}
