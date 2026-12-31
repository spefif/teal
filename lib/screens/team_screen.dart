import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/team_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Screen 07 — Team, Permissions & Quick Access to Devices/Locations.
class TeamScreen extends StatelessWidget {
  final StockStore store;
  final VoidCallback onOpenInvite;
  final VoidCallback onOpenDevices;

  const TeamScreen({
    super.key,
    required this.store,
    required this.onOpenInvite,
    required this.onOpenDevices,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (BuildContext context, _) {
        final bool canEdit = store.isOwner;
        return Scaffold(
          appBar: AppBar(
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Team & Roles'),
                Text(
                  'Owner manages access & devices',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            actions: [
              if (canEdit)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(82, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: onOpenInvite,
                    child:
                        const Text('+ Invite', style: TextStyle(fontSize: 12)),
                  ),
                ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    onTap: onOpenDevices,
                    child: SectionCard(
                      color: AppColors.plum,
                      borderColor: AppColors.plumElevated,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            color: AppColors.warmGold,
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Logged-In Devices & Locations',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.milk,
                                  ),
                                ),
                                Text(
                                  '${store.activeDeviceSessions.length} active device(s) • View where attendants logged in & opened Teal',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.milkMutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: AppColors.warmGold,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ...store.teamMembers.map((TeamMember m) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _memberCard(context, m, canEdit),
                    );
                  }),
                  const SizedBox(height: 6),
                  const Text(
                    'Permission changes sync silently to Supabase in the background',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _memberCard(BuildContext context, TeamMember m, bool canEdit) {
    final Color badgeBg = m.role == UserRole.owner
        ? AppColors.plum
        : (m.role == UserRole.admin ? AppColors.plumMid : AppColors.milkWarm);
    final Color badgeFg =
        m.role == UserRole.attendant ? AppColors.plumMid : AppColors.milk;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialBadge(
                initials: m.initials,
                size: 38,
                background: m.role == UserRole.owner
                    ? AppColors.plum
                    : AppColors.milkWarm,
                textColor:
                    m.role == UserRole.owner ? AppColors.milk : AppColors.plum,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.id == store.currentUser.id
                          ? '${m.fullName} (You)'
                          : m.fullName,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.plum,
                      ),
                    ),
                    Text(
                      m.pendingInviteCode != null &&
                              (m.authUserId == null || m.authUserId!.isEmpty)
                          ? '${m.email} • Code ${m.pendingInviteCode}'
                          : m.email,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: m.isActive ? m.role.label : 'DEACTIVATED',
                background: m.isActive ? badgeBg : AppColors.dangerSoft,
                textColor: m.isActive ? badgeFg : AppColors.danger,
                borderColor: !m.isActive
                    ? AppColors.dangerBorder
                    : (m.role == UserRole.attendant
                        ? AppColors.borderStrong
                        : null),
              ),
            ],
          ),
          if (m.role == UserRole.attendant) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(),
            ),
            _toggleRow(
              'View Cost & Profit',
              m.permissions.canViewCost,
              canEdit
                  ? (bool v) => store.updateMemberPermissions(
                        m.id,
                        m.permissions.copyWith(canViewCost: v),
                      )
                  : null,
            ),
            _toggleRow(
              'File New Stock',
              m.permissions.canRestock,
              canEdit
                  ? (bool v) => store.updateMemberPermissions(
                        m.id,
                        m.permissions.copyWith(canRestock: v),
                      )
                  : null,
            ),
            _toggleRow(
              'View Reports',
              m.permissions.canViewReports,
              canEdit
                  ? (bool v) => store.updateMemberPermissions(
                        m.id,
                        m.permissions.copyWith(canViewReports: v),
                      )
                  : null,
            ),
            _toggleRow(
              'Void Sales',
              m.permissions.canVoidSales,
              canEdit
                  ? (bool v) => store.updateMemberPermissions(
                        m.id,
                        m.permissions.copyWith(canVoidSales: v),
                      )
                  : null,
            ),
            if (canEdit) ...[
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (m.isActive)
                    TextButton(
                      onPressed: () {
                        store.promoteToAdmin(m.id);
                        showAppSnack(
                          context,
                          '${m.fullName} promoted to Admin.',
                        );
                      },
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: const Text(
                        'Promote to Admin',
                        style: TextStyle(
                          color: AppColors.plum,
                          fontWeight: FontWeight.w800,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                  TextButton(
                    onPressed: () {
                      final bool next = !m.isActive;
                      store.setMemberActive(m.id, next);
                      showAppSnack(
                        context,
                        next
                            ? 'Reactivated ${m.fullName}.'
                            : 'Deactivated ${m.fullName} & revoked all devices.',
                      );
                    },
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    child: Text(
                      m.isActive ? 'Deactivate Member' : 'Reactivate Member',
                      style: TextStyle(
                        color:
                            m.isActive ? AppColors.danger : AppColors.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ] else if (m.role == UserRole.admin && canEdit) ...[
            const Padding(
              padding: EdgeInsets.only(top: 10, bottom: 4),
              child: Divider(),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (m.isActive)
                  TextButton(
                    onPressed: () {
                      store.demoteToAttendant(m.id);
                      showAppSnack(
                        context,
                        '${m.fullName} moved back to Attendant.',
                      );
                    },
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    child: const Text(
                      'Demote to Attendant',
                      style: TextStyle(
                        color: AppColors.plumMid,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  )
                else
                  const SizedBox.shrink(),
                TextButton(
                  onPressed: () {
                    final bool next = !m.isActive;
                    store.setMemberActive(m.id, next);
                    showAppSnack(
                      context,
                      next
                          ? 'Reactivated ${m.fullName}.'
                          : 'Deactivated ${m.fullName} & revoked all devices.',
                    );
                  },
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: Text(
                    m.isActive ? 'Deactivate Member' : 'Reactivate Member',
                    style: TextStyle(
                      color: m.isActive ? AppColors.danger : AppColors.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _toggleRow(String label, bool val, ValueChanged<bool>? onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: AppColors.plumDeep),
          ),
          AppToggle(value: val, onChanged: onChanged),
        ],
      ),
    );
  }
}
