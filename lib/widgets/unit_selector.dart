import 'package:material_ui/material_ui.dart';
import 'package:stocklite/models/inventory_models.dart';
import 'package:stocklite/theme/app_colors.dart';

/// Quick-tap measurement unit chips (paint, congo, kg, metre, etc.) + custom input.
class UnitSelector extends StatelessWidget {
  final String selectedUnit;
  final TextEditingController customController;
  final ValueChanged<String> onSelected;
  final bool compact;

  const UnitSelector({
    super.key,
    required this.selectedUnit,
    required this.customController,
    required this.onSelected,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final List<String> units = compact
        ? ['paint', 'congo', 'kg', 'bag', 'metre', 'piece']
        : presetMeasurementUnits;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 7,
          children: units.map((String unit) {
            final bool selected =
                selectedUnit.toLowerCase() == unit.toLowerCase();
            return InkWell(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              onTap: () {
                customController.text = unit;
                onSelected(unit);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                decoration: BoxDecoration(
                  color: selected ? AppColors.plum : AppColors.milkPure,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(
                    color: selected ? AppColors.plum : AppColors.borderStrong,
                  ),
                ),
                child: Text(
                  unit,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppColors.milk : AppColors.plumDeep,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (!compact) ...[
          const SizedBox(height: 10),
          TextField(
            controller: customController,
            decoration: const InputDecoration(
              hintText: 'Or type any custom unit (e.g., tin, yard, crate, tray)',
            ),
            onChanged: (String v) {
              if (v.trim().isNotEmpty) {
                onSelected(v.trim());
              }
            },
          ),
        ],
      ],
    );
  }
}
