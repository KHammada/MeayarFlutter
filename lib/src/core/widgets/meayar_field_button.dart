import 'package:material_ui/material_ui.dart';
import '../theme/meayar_theme.dart';
import 'meayar_focus_ring.dart';
import 'meayar_tap_target.dart';

/// Icon button drawn inside a text field box (clear, step up, step down). The
/// field gives it no side padding, and it never unfocuses the field on tap.
class MeayarFieldButton extends StatelessWidget {
  const MeayarFieldButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;

  /// Screen reader name.
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextFieldTapRegion(
      child: MeayarHitSlop(
        maxStart: 0,
        maxEnd: 0,
        child: Semantics(
          container: true,
          button: true,
          enabled: onPressed != null,
          label: label,
          child: MeayarFocusRing(
            inset: true,
            // The field's own fill would hide ink painted below it.
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onPressed,
                // 36 high so it also fits a compact density field.
                child: SizedBox(
                  width: 48,
                  height: 36,
                  child: Icon(
                    icon,
                    color: onPressed == null ? context.meayar.colors.iconDisabled : null,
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
