import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/device_models.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/team_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Owner Security Dashboard — displays every logged-in device across the shop
/// plus the exact GPS locations where staff (especially Attendants) logged in
/// and opened the app.
class DeviceActivityScreen extends StatefulWidget {
  final StockStore store;
  const DeviceActivityScreen({super.key, required this.store});

  @override
  State<DeviceActivityScreen> createState() => _DeviceActivityScreenState();
}

class _DeviceActivityScreenState extends State<DeviceActivityScreen> {
  int _tab = 0; // 0 = Logged-In Devices, 1 = Open & Login Locations
  bool _attendantsOnly = false;

  IconData _platformIcon(String platform) {
    switch (platform.toLowerCase()) {
      case 'android':
        return Icons.phone_android_rounded;
      case 'ios':
        return Icons.phone_iphone_rounded;
      case 'windows':
      case 'macos':
      case 'linux':
        return Icons.laptop_rounded;
      default:
        return Icons.public_rounded;
    }
  }

  void _copyMapsLink(BuildContext context, String url) {
    Clipboard.setData(ClipboardData(text: url));
    showAppSnack(context, 'Google Maps link copied to clipboard.');
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, _) {
        final List<DeviceSessionRecord> devices = widget.store.deviceSessions
            .where((DeviceSessionRecord d) =>
                !_attendantsOnly || d.memberRole == UserRole.attendant)
            .toList();
        final List<AppOpenLog> logs = widget.store.appOpenLogs
            .where((AppOpenLog l) =>
                !_attendantsOnly || l.memberRole == UserRole.attendant)
            .toList();
        final int activeCount = widget.store.activeDeviceSessions.length;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Devices & Locations'),
                Text(
                  '$activeCount active device(s) logged in',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh from Supabase',
                onPressed: () async {
                  final res =
                      await widget.store.runBackgroundSync(manualTrigger: true);
                  if (context.mounted) {
                    showAppSnack(context, res.message, isError: !res.succeeded);
                  }
                },
                icon: const Icon(Icons.refresh_rounded, color: AppColors.plum),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.milkWarm,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        _tabButton('Devices (${devices.length})', 0),
                        _tabButton('Location Log (${logs.length})', 1),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      FilterChipPill(
                        label: 'All Staff',
                        active: !_attendantsOnly,
                        onTap: () => setState(() => _attendantsOnly = false),
                      ),
                      const SizedBox(width: 8),
                      FilterChipPill(
                        label: 'Attendants Only',
                        active: _attendantsOnly,
                        onTap: () => setState(() => _attendantsOnly = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_tab == 0) ...[
                    if (devices.isEmpty)
                      const EmptyStateCard(
                        icon: Icons.devices_other_outlined,
                        title: 'No devices logged in yet',
                        subtitle:
                            'Every phone or PC that signs into your shop appears here with its login & app-open location.',
                      )
                    else
                      ...devices.map((DeviceSessionRecord d) =>
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _deviceCard(context, d),
                          )),
                  ] else ...[
                    if (logs.isEmpty)
                      const EmptyStateCard(
                        icon: Icons.location_on_outlined,
                        title: 'No location check-ins yet',
                        subtitle:
                            'Each time a team member logs in or opens Teal, their GPS location is logged automatically.',
                      )
                    else
                      ...logs.map((AppOpenLog l) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _logCard(context, l),
                          )),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tabButton(String label, int index) {
    final bool active = _tab == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.sm),
        onTap: () => setState(() => _tab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppColors.plum : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadii.sm),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? AppColors.milk : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _deviceCard(BuildContext context, DeviceSessionRecord d) {
    final bool isCurrent = d.deviceId == widget.store.deviceId &&
        d.memberId == widget.store.currentUser.id;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: d.isRevoked
                      ? AppColors.dangerSoft
                      : AppColors.milkWarm,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Icon(
                  _platformIcon(d.platform),
                  size: 20,
                  color: d.isRevoked ? AppColors.danger : AppColors.plum,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            d.deviceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.plum,
                            ),
                          ),
                        ),
                        if (isCurrent) ...[
                          const SizedBox(width: 6),
                          const StatusPill(
                            label: 'THIS DEVICE',
                            background: AppColors.plumSoft,
                            textColor: AppColors.plum,
                            borderColor: AppColors.plumBorder,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${d.memberName} (${d.memberRole.label}) • ${d.platform}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: d.isRevoked
                    ? 'REVOKED'
                    : (d.isActive ? 'ACTIVE' : 'SIGNED OUT'),
                background: d.isRevoked
                    ? AppColors.dangerSoft
                    : (d.isActive
                        ? AppColors.successSoft
                        : AppColors.milkWarm),
                textColor: d.isRevoked
                    ? AppColors.danger
                    : (d.isActive ? AppColors.success : AppColors.textMuted),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(),
          ),
          _locRow(
            context,
            title: 'Last Opened',
            time: formatDateTimeShort(d.lastOpenedAt),
            location: d.lastOpenLocationLabel,
            mapsUrl: d.lastOpenMapsUrl,
          ),
          const SizedBox(height: 8),
          _locRow(
            context,
            title: 'Logged In At',
            time: formatDateTimeShort(d.loggedInAt),
            location: d.loginLocationLabel,
            mapsUrl: d.loginMapsUrl,
          ),
          if (widget.store.isOwner && !isCurrent && !d.isRevoked) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(36),
                  foregroundColor: AppColors.danger,
                  backgroundColor: AppColors.dangerSoft,
                  side: const BorderSide(color: AppColors.dangerBorder),
                ),
                onPressed: () {
                  widget.store.revokeDeviceSession(d.id);
                  showAppSnack(
                    context,
                    'Revoked ${d.deviceName}. Server access is blocked immediately.',
                  );
                },
                child: const Text(
                  'Revoke Device Access',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          ] else if (widget.store.isOwner && !isCurrent && d.isRevoked) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(36),
                  foregroundColor: AppColors.success,
                  backgroundColor: AppColors.successSoft,
                  side: const BorderSide(color: AppColors.successBorder),
                ),
                onPressed: () {
                  widget.store.restoreDeviceSession(d.id);
                  showAppSnack(
                    context,
                    'Restored ${d.deviceName}. The user can sign back in on this device.',
                  );
                },
                child: const Text(
                  'Restore Device Access',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _logCard(BuildContext context, AppOpenLog l) {
    final bool isLogin = l.eventType == 'LOGIN';
    return SectionCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusPill(
                label: isLogin ? 'LOGIN' : 'APP OPEN',
                background:
                    isLogin ? AppColors.plum : AppColors.milkWarm,
                textColor: isLogin ? AppColors.milk : AppColors.plum,
                borderColor: isLogin ? null : AppColors.borderStrong,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${l.memberName} (${l.memberRole.label})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.plum,
                  ),
                ),
              ),
              Text(
                formatTimeShort(l.createdAt),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                  fontFeatures: AppText.tabular,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${l.deviceName} • ${formatDateShort(l.createdAt)}',
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 15,
                color: AppColors.terracotta,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  l.locationLabel,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.plumDeep,
                    fontFeatures: AppText.tabular,
                  ),
                ),
              ),
              if (l.mapsUrl != null)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: Size.zero,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  ),
                  onPressed: () => _copyMapsLink(context, l.mapsUrl!),
                  child: const Text(
                    'Copy Map',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.plum,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _locRow(
    BuildContext context, {
    required String title,
    required String time,
    required String location,
    String? mapsUrl,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.location_on_outlined,
          size: 15,
          color: AppColors.terracotta,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$title • $time',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                location,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.plumDeep,
                  fontFeatures: AppText.tabular,
                ),
              ),
            ],
          ),
        ),
        if (mapsUrl != null)
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            ),
            onPressed: () => _copyMapsLink(context, mapsUrl),
            child: const Text(
              'Map Link',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.plum,
              ),
            ),
          ),
      ],
    );
  }
}
