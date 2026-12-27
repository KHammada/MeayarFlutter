import 'package:material_ui/material_ui.dart';
import '../../core/icons/meayar_icons.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/widgets/meayar_focus_ring.dart';
import '../../core/widgets/meayar_tap_target.dart';

/// A chip that turns one list filter on or off. A selected chip shows a check
/// mark and is announced as selected.
class MeayarFilterChip extends StatelessWidget {
  const MeayarFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onChanged,
  });

  final String label;
  final bool selected;

  /// Called with the new value. Null disables the chip.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final radius = meayar.shapes.pill;
    final enabled = onChanged != null;

    final foreground = !enabled
        ? colors.textDisabled
        : selected
            ? colors.textBrand
            : colors.textPrimary;
    final background = !selected
        ? colors.backgroundSurface
        : enabled
            ? colors.backgroundBrandSubtle
            : colors.backgroundDisabled;

    return MeayarHitSlop(
      child: MeayarTapTarget(
        child: MergeSemantics(
          child: Semantics(
            button: true,
            enabled: enabled,
            selected: selected,
            child: MeayarFocusRing(
              borderRadius: radius,
              child: Material(
                color: background,
                shape: RoundedRectangleBorder(
                  borderRadius: radius,
                  side: BorderSide(color: selected && enabled ? colors.borderBrand : colors.borderDefault),
                ),
                child: InkWell(
                  onTap: enabled ? () => onChanged!(!selected) : null,
                  borderRadius: radius,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 32.0),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 4.0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6.0,
                        children: [
                          if (selected) Icon(MeayarIcons.check, size: 16.0, color: foreground),
                          Flexible(
                            child: Text(
                              label,
                              style: meayar.typography.textSmMedium.copyWith(color: foreground),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
