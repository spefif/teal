import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/team_models.dart';
import 'package:stocklite/state/stock_store.dart';
import 'package:stocklite/theme/app_colors.dart';
import 'package:stocklite/widgets/shared_widgets.dart';

/// Screen 15 — Invite Team Member (generates real Supabase invite code).
class InviteMemberScreen extends StatefulWidget {
  final StockStore store;
  const InviteMemberScreen({super.key, required this.store});

  @override
  State<InviteMemberScreen> createState() => _InviteMemberScreenState();
}

class _InviteMemberScreenState extends State<InviteMemberScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  UserRole _role = UserRole.attendant;
  bool _canViewCost = false;
  bool _canRestock = false;
  bool _canViewReports = false;
  String? _generatedCode;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _sendInvite() {
    final String name = _nameController.text.trim();
    final String email = _emailController.text.trim();
    if (name.isEmpty) {
      showAppSnack(context, 'Enter member full name.', isError: true);
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      showAppSnack(context, 'Enter the staff member email address.', isError: true);
      return;
    }
    final MemberPermissions perms = _role == UserRole.admin
        ? MemberPermissions.forRole(UserRole.admin)
        : MemberPermissions(
            canViewCost: _canViewCost,
            canRestock: _canRestock,
            canViewReports: _canViewReports,
          );
    final String code = widget.store.inviteMember(
      fullName: name,
      email: email,
      contact: _phoneController.text,
      role: _role,
      permissions: perms,
    );
    setState(() => _generatedCode = code);
    showAppSnack(context, 'Invite code generated: $code');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Invite Member'),
            Text(
              'Add Attendant or Admin',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
            children: [
              const FieldLabel('Full Name'),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration:
                    const InputDecoration(hintText: 'Staff full name'),
              ),
              const SizedBox(height: 14),
              const FieldLabel('Email Address (Used for Sign-In)'),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(hintText: 'staff@gmail.com'),
              ),
              const SizedBox(height: 14),
              const FieldLabel('Phone Number (Optional)'),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(hintText: 'Phone number'),
              ),
              const SizedBox(height: 16),
              const FieldLabel('Assign Role'),
              Row(
                children: [
                  Expanded(
                    child: _roleChip(
                      'Attendant • Limited',
                      UserRole.attendant,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _roleChip(
                      'Admin • Full ops',
                      UserRole.admin,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('DEFAULT PERMISSIONS', style: AppText.microLabel()),
                    const SizedBox(height: 10),
                    _permRow('Record Sale', true, null),
                    _permRow(
                      'View Cost & Profit',
                      _role == UserRole.admin || _canViewCost,
                      _role == UserRole.admin
                          ? null
                          : (bool v) => setState(() => _canViewCost = v),
                    ),
                    _permRow(
                      'File New Stock',
                      _role == UserRole.admin || _canRestock,
                      _role == UserRole.admin
                          ? null
                          : (bool v) => setState(() => _canRestock = v),
                    ),
                    _permRow(
                      'View Reports',
                      _role == UserRole.admin || _canViewReports,
                      _role == UserRole.admin
                          ? null
                          : (bool v) => setState(() => _canViewReports = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _sendInvite,
                child: const Text('Generate Invite Code'),
              ),
              if (_generatedCode != null) ...[
                const SizedBox(height: 14),
                SectionCard(
                  color: AppColors.plum,
                  borderColor: AppColors.plumElevated,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Invite Code: $_generatedCode',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.milk,
                            letterSpacing: 0.6,
                            fontFeatures: AppText.tabular,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: _generatedCode!),
                          );
                          showAppSnack(context, 'Copied $_generatedCode');
                        },
                        child: const Text(
                          'Copy',
                          style: TextStyle(
                            color: AppColors.warmGold,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _roleChip(String label, UserRole role) {
    final bool active = _role == role;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.md),
      onTap: () => setState(() => _role = role),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppColors.plumSoft : AppColors.milkPure,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: active ? AppColors.plum : AppColors.borderStrong,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? AppColors.plum : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _permRow(String label, bool val, ValueChanged<bool>? onChanged) {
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
