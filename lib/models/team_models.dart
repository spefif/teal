import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/models/sale_models.dart';

enum UserRole {
  owner('OWNER'),
  admin('ADMIN'),
  attendant('ATTENDANT');

  final String label;
  const UserRole(this.label);

  static UserRole fromString(String? s) {
    final String upper = (s ?? '').toUpperCase();
    for (final UserRole r in UserRole.values) {
      if (r.label == upper) return r;
    }
    return UserRole.attendant;
  }
}

class MemberPermissions {
  final bool canViewCost;
  final bool canRestock;
  final bool canViewReports;
  final bool canVoidSales;
  final bool canManagePos;
  final bool canViewAllSales;

  const MemberPermissions({
    this.canViewCost = false,
    this.canRestock = false,
    this.canViewReports = false,
    this.canVoidSales = false,
    this.canManagePos = false,
    this.canViewAllSales = false,
  });

  factory MemberPermissions.forRole(UserRole role) {
    switch (role) {
      case UserRole.owner:
      case UserRole.admin:
        return const MemberPermissions(
          canViewCost: true,
          canRestock: true,
          canViewReports: true,
          canVoidSales: true,
          canManagePos: true,
          canViewAllSales: true,
        );
      case UserRole.attendant:
        return const MemberPermissions();
    }
  }

  MemberPermissions copyWith({
    bool? canViewCost,
    bool? canRestock,
    bool? canViewReports,
    bool? canVoidSales,
    bool? canManagePos,
    bool? canViewAllSales,
  }) {
    return MemberPermissions(
      canViewCost: canViewCost ?? this.canViewCost,
      canRestock: canRestock ?? this.canRestock,
      canViewReports: canViewReports ?? this.canViewReports,
      canVoidSales: canVoidSales ?? this.canVoidSales,
      canManagePos: canManagePos ?? this.canManagePos,
      canViewAllSales: canViewAllSales ?? this.canViewAllSales,
    );
  }
}

class TeamMember {
  final String id;
  final String? authUserId;
  final String fullName;
  final String email;
  final String contact;
  final UserRole role;
  final MemberPermissions permissions;
  final bool isActive;
  final String? pendingInviteCode;
  final SyncStatus syncStatus;

  const TeamMember({
    required this.id,
    this.authUserId,
    required this.fullName,
    this.email = '',
    this.contact = '',
    required this.role,
    required this.permissions,
    this.isActive = true,
    this.pendingInviteCode,
    this.syncStatus = SyncStatus.synced,
  });

  String get initials => initialsFromName(fullName);
  String get firstName => fullName.trim().split(RegExp(r'\s+')).first;

  String get accessSummary {
    if (role == UserRole.owner) {
      return 'Full access • Shop, team, devices, costs & reports';
    }
    if (role == UserRole.admin) {
      return 'Admin • Inventory, POs, sales & costs';
    }
    final List<String> extras = [];
    if (permissions.canViewCost) extras.add('costs');
    if (permissions.canRestock) extras.add('restock');
    if (permissions.canViewReports) extras.add('reports');
    if (permissions.canVoidSales) extras.add('void');
    if (extras.isEmpty) {
      return 'Cashier • Cost & profit hidden by Owner';
    }
    return 'Cashier + ${extras.join(", ")} enabled';
  }

  TeamMember copyWith({
    String? authUserId,
    String? fullName,
    String? email,
    String? contact,
    UserRole? role,
    MemberPermissions? permissions,
    bool? isActive,
    String? pendingInviteCode,
    SyncStatus? syncStatus,
  }) {
    return TeamMember(
      id: id,
      authUserId: authUserId ?? this.authUserId,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      contact: contact ?? this.contact,
      role: role ?? this.role,
      permissions: permissions ?? this.permissions,
      isActive: isActive ?? this.isActive,
      pendingInviteCode: pendingInviteCode ?? this.pendingInviteCode,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'auth_user_id': authUserId,
        'full_name': fullName,
        'email': email,
        'contact': contact,
        'role': role.label,
        'can_view_cost': permissions.canViewCost,
        'can_restock': permissions.canRestock,
        'can_view_reports': permissions.canViewReports,
        'can_void_sales': permissions.canVoidSales,
        'can_manage_pos': permissions.canManagePos,
        'can_view_all_sales': permissions.canViewAllSales,
        'is_active': isActive,
        'invite_code': pendingInviteCode,
        'sync_status': syncStatus.label,
      };

  Map<String, dynamic> toSupabaseRow(String shopId) => <String, dynamic>{
        'id': id,
        'shop_id': shopId,
        if (authUserId != null && authUserId!.isNotEmpty)
          'auth_user_id': authUserId,
        'full_name': fullName,
        'email': email.toLowerCase(),
        'contact': contact,
        'invite_code': pendingInviteCode,
        'role': role.label,
        'can_view_cost': permissions.canViewCost,
        'can_restock': permissions.canRestock,
        'can_view_reports': permissions.canViewReports,
        'can_void_sales': permissions.canVoidSales,
        'can_manage_pos': permissions.canManagePos,
        'can_view_all_sales': permissions.canViewAllSales,
        'is_active': isActive,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  factory TeamMember.fromJson(
    Map<String, dynamic> j, {
    SyncStatus defaultSyncStatus = SyncStatus.synced,
  }) {
    final UserRole role = UserRole.fromString(j['role']?.toString());
    return TeamMember(
      id: (j['id'] ?? '').toString(),
      authUserId: j['auth_user_id']?.toString(),
      fullName: (j['full_name'] ?? '').toString(),
      email: (j['email'] ?? '').toString(),
      contact: (j['contact'] ?? '').toString(),
      role: role,
      permissions: MemberPermissions(
        canViewCost: j['can_view_cost'] == true,
        canRestock: j['can_restock'] == true,
        canViewReports: j['can_view_reports'] == true,
        canVoidSales: j['can_void_sales'] == true,
        canManagePos: j['can_manage_pos'] == true,
        canViewAllSales: j['can_view_all_sales'] == true,
      ),
      isActive: j['is_active'] != false,
      pendingInviteCode: j['invite_code']?.toString(),
      syncStatus: j['sync_status'] != null
          ? SyncStatus.fromString(j['sync_status'].toString())
          : defaultSyncStatus,
    );
  }
}
