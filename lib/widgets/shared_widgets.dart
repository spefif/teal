import 'package:material_ui/material_ui.dart';
import 'package:stocklite/theme/app_colors.dart';

/// Refined surface card on the Milk (#FFF3E6) canvas with subtle Plum shadow option.
class SectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final double radius;
  final bool elevated;

  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color = AppColors.milkPure,
    this.borderColor = AppColors.border,
    this.radius = AppRadii.md,
    this.elevated = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: elevated
            ? const [
                BoxShadow(
                  color: AppColors.plumShadow,
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: child,
    );
  }
}

/// Compact pill badge used sparingly for sync status, stock alerts & roles.
class StatusPill extends StatelessWidget {
  final String label;
  final Color background;
  final Color textColor;
  final Color? borderColor;
  final bool showDot;

  const StatusPill({
    super.key,
    required this.label,
    required this.background,
    required this.textColor,
    this.borderColor,
    this.showDot = false,
  });

  factory StatusPill.online() => const StatusPill(
        label: 'Online • Synced',
        background: AppColors.successSoft,
        textColor: AppColors.success,
        borderColor: AppColors.successBorder,
        showDot: true,
      );

  factory StatusPill.offline(int pending) => StatusPill(
        label: pending > 0 ? 'Offline • $pending queued' : 'Offline',
        background: AppColors.warningSoft,
        textColor: AppColors.warning,
        borderColor: AppColors.warningBorder,
        showDot: true,
      );

  factory StatusPill.pending() => const StatusPill(
        label: 'PENDING',
        background: AppColors.warningSoft,
        textColor: AppColors.warning,
        borderColor: AppColors.warningBorder,
      );

  factory StatusPill.synced() => const StatusPill(
        label: 'SYNCED',
        background: AppColors.successSoft,
        textColor: AppColors.success,
        borderColor: AppColors.successBorder,
      );

  factory StatusPill.lowStock() => const StatusPill(
        label: 'LOW STOCK',
        background: AppColors.dangerSoft,
        textColor: AppColors.danger,
        borderColor: AppColors.dangerBorder,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: textColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: 9.8,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.35,
            ),
          ),
        ],
      ),
    );
  }
}

/// Editorial letter-initial monogram badge replacing cartoon icons & avatars.
class InitialBadge extends StatelessWidget {
  final String initials;
  final double size;
  final Color background;
  final Color textColor;
  final Color? borderColor;

  const InitialBadge({
    super.key,
    required this.initials,
    this.size = 42,
    this.background = AppColors.milkWarm,
    this.textColor = AppColors.plum,
    this.borderColor = AppColors.border,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * 0.25),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Text(
        initials,
        style: TextStyle(
          color: textColor,
          fontSize: size * 0.33,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// Sleek animated Plum & Milk toggle switch.
class AppToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  const AppToggle({
    super.key,
    required this.value,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final bool enabled = onChanged != null;
    return GestureDetector(
      onTap: enabled ? () => onChanged!(!value) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        width: 42,
        height: 24,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value
              ? (enabled ? AppColors.plum : AppColors.plumMid)
              : AppColors.milkWarm,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
            color: value ? Colors.transparent : AppColors.borderStrong,
          ),
        ),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: value ? AppColors.milk : AppColors.milkPure,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

class KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String? caption;
  final Color captionColor;
  final Widget? trailing;
  final VoidCallback? onTap;

  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.captionColor = AppColors.success,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Widget card = SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: AppText.microLabel(),
          ),
          const SizedBox(height: 8),
          if (trailing != null)
            trailing!
          else
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.money(18),
            ),
          if (caption != null) ...[
            const SizedBox(height: 4),
            Text(
              caption!,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: captionColor,
              ),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.md),
      onTap: onTap,
      child: card,
    );
  }
}

class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        text.toUpperCase(),
        style: AppText.microLabel(),
      ),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      color: AppColors.milkPure,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: AppColors.milkWarm,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 24, color: AppColors.plum),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: AppColors.plum,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: 196,
              child: ElevatedButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class FilterChipPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  final bool isDanger;

  const FilterChipPill({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    Color bg = AppColors.milkPure;
    Color fg = AppColors.plumDeep;
    Color bd = AppColors.borderStrong;
    if (isDanger) {
      bg = active ? AppColors.danger : AppColors.dangerSoft;
      fg = active ? AppColors.milkPure : AppColors.danger;
      bd = active ? AppColors.danger : AppColors.dangerBorder;
    } else if (active) {
      bg = AppColors.plum;
      fg = AppColors.milk;
      bd = AppColors.plum;
    }
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.pill),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(color: bd),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      ),
    );
  }
}

void showAppSnack(BuildContext context, String message, {bool isError = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.danger : AppColors.plum,
        duration: const Duration(seconds: 2),
      ),
    );
}
