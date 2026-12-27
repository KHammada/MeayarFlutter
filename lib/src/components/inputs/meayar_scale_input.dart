import 'package:material_ui/material_ui.dart';
import '../../core/localization/meayar_localizations.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/utils/form_field_sync.dart';
import '../../core/utils/meayar_numbering.dart';
import '../../core/widgets/meayar_focus_ring.dart';
import 'meayar_form_field_wrapper.dart';

/// "Rate from 1 to [max]" as numbered buttons that wrap onto more lines on
/// narrow screens. Use it where [max] is too large for stars.
class MeayarScaleInput extends StatelessWidget {
  const MeayarScaleInput({
    super.key,
    required this.value,
    required this.onChanged,
    this.max = 10,
    this.label,
    this.isMandatory = false,
    this.helperText,
    this.errorMessage,
    this.enabled = true,
    this.numberingSystem = MeayarNumberingSystem.latin,
    this.validator,
    this.onSaved,
  }) : assert(max > 0);

  /// The chosen number, or null before a choice.
  final int? value;
  final ValueChanged<int>? onChanged;
  final int max;
  final String? label;
  final bool isMandatory;
  final String? helperText;
  final String? errorMessage;
  final bool enabled;
  final MeayarNumberingSystem numberingSystem;
  final FormFieldValidator<int>? validator;
  final FormFieldSetter<int>? onSaved;

  @override
  Widget build(BuildContext context) {
    return FormField<int>(
      initialValue: value,
      enabled: enabled,
      validator: validator == null ? null : (_) => validator!(value),
      onSaved: onSaved == null ? null : (_) => onSaved!(value),
      builder: _buildField,
    );
  }

  Widget _buildField(FormFieldState<int> field) {
    final context = field.context;
    final localizations = MeayarLocalizations.of(context);
    final error = errorMessage?.isNotEmpty == true ? errorMessage : field.errorText;

    return MeayarFormFieldWrapper(
      label: label,
      isMandatory: isMandatory,
      helperText: helperText,
      errorMessage: error,
      enabled: enabled,
      labelledByChild: true,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: label == null || !isMandatory ? label : '$label (${localizations.requiredLabel})',
        child: Wrap(
          spacing: 8.0,
          runSpacing: 8.0,
          children: [
            for (var number = 1; number <= max; number++)
              _button(context, field, number, hasError: error != null),
          ],
        ),
      ),
    );
  }

  Widget _button(BuildContext context, FormFieldState<int> field, int number, {required bool hasError}) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final selected = number == value;
    final interactive = enabled && onChanged != null;

    final Color background, foreground, border;
    if (!enabled) {
      background = selected ? colors.backgroundMuted : colors.backgroundDisabled;
      foreground = selected ? colors.textSecondary : colors.textDisabled;
      border = selected ? colors.borderStrong : colors.borderSubtle;
    } else {
      background = selected ? colors.backgroundBrand : colors.backgroundSubtle;
      foreground = selected ? colors.textInverse : colors.textPrimary;
      border = hasError
          ? colors.borderError
          : selected
              ? colors.backgroundBrand
              : colors.borderDefault;
    }
    final shape = RoundedRectangleBorder(
      borderRadius: meayar.shapes.small,
      side: BorderSide(color: border),
    );

    return Semantics(
      container: true,
      button: true,
      enabled: interactive,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: MeayarLocalizations.of(context).countOf(number, max),
      child: MeayarFocusRing(
        borderRadius: meayar.shapes.small,
        child: Material(
          color: background,
          shape: shape,
          child: InkWell(
            onTap: interactive
                ? () {
                    onChanged!(number);
                    didChangeNextFrame(field, number);
                  }
                : null,
            customBorder: shape,
            // Grows with the text scale; never below the 48px touch target.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48.0, minHeight: 48.0),
              child: Center(
                widthFactor: 1.0,
                heightFactor: 1.0,
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: ExcludeSemantics(
                    child: Text(
                      numberingSystem.format('$number'),
                      style: meayar.typography.textSmMedium.copyWith(color: foreground),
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
