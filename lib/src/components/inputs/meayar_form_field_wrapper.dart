import 'package:material_ui/material_ui.dart';
import '../../core/theme/meayar_theme.dart';

/// Shared layout wrapper for form input fields with label, mandatory indicator, and helper/error texts.
class MeayarFormFieldWrapper extends StatelessWidget {
  const MeayarFormFieldWrapper({
    super.key,
    required this.child,
    this.label,
    this.isMandatory = false,
    this.helperText,
    this.errorMessage,
    this.isError = false,
    this.enabled = true,
    this.labelledByChild = false,
    this.counter,
  });

  final Widget child;
  final String? label;
  final bool isMandatory;
  final String? helperText;
  final String? errorMessage;
  final bool isError;
  final bool enabled;

  /// Set when [child] announces [label] itself, so it is not read twice.
  final bool labelledByChild;

  /// Shown under [child] at the end, beside the helper or error text.
  final Widget? counter;

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;
    final hasError = isError || (errorMessage != null && errorMessage!.isNotEmpty);
    final message = hasError || (helperText != null && helperText!.isNotEmpty)
        ? Semantics(liveRegion: hasError, child: Text(
            hasError ? (errorMessage ?? '') : helperText!,
            style: typography.textXs.copyWith(
              color: hasError ? colors.textError : colors.textSecondary,
            ),
          ))
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          ExcludeSemantics(
            excluding: labelledByChild,
            child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Text(
                  label!,
                  style: typography.textSmMedium.copyWith(
                    color: enabled ? colors.textPrimary : colors.textDisabled,
                  ),
                ),
              ),
              if (isMandatory) ...[
                const SizedBox(width: 4.0),
                Text('*', style: typography.textSmBold.copyWith(color: colors.textError)),
              ],
            ],
          )),
          const SizedBox(height: 6.0),
        ],
        child,
        if (message != null || counter != null) ...[
          const SizedBox(height: 4.0),
          if (counter == null)
            message!
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: message ?? const SizedBox.shrink()),
                const SizedBox(width: 8.0),
                counter!,
              ],
            ),
        ],
      ],
    );
  }
}
