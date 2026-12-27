import 'package:material_ui/material_ui.dart';
import '../../core/icons/meayar_icons.dart';
import '../../core/localization/meayar_localizations.dart';
import '../../core/utils/meayar_numbering.dart';
import 'meayar_picker_support.dart';

/// MEAYAR time field: the time is typed on a 24-hour clock.
///
/// Accepts `14:30`, `14.30`, `1430`, `930` and a bare hour, in Latin,
/// Arabic-Indic or Persian digits, and shows it as `HH:mm`. It is a [FormField]
/// of [TimeOfDay]: inside a [Form], [validator] and [onSaved] receive the time,
/// and a wrong entry fails validation without reaching [onChanged].
class MeayarTimePicker extends StatelessWidget {
  const MeayarTimePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.isMandatory = false,
    this.placeholder,
    this.helperText,
    this.errorMessage,
    this.isError = false,
    this.enabled = true,
    this.numberingSystem = MeayarNumberingSystem.latin,
    this.validator,
    this.onSaved,
    this.autovalidateMode,
  });

  final TimeOfDay? value;

  /// Called with null when the field is erased or cleared.
  final ValueChanged<TimeOfDay?> onChanged;
  final String? label;
  final bool isMandatory;

  /// Defaults to [MeayarLocalizations.timePickerPlaceholder].
  final String? placeholder;
  final String? helperText;
  final String? errorMessage;
  final bool isError;
  final bool enabled;

  /// Digits of the field text.
  final MeayarNumberingSystem numberingSystem;

  /// Validates the time inside an enclosing [Form]. The returned message is
  /// shown under the field unless [errorMessage] is set.
  final FormFieldValidator<TimeOfDay>? validator;

  /// Receives the time on [FormState.save].
  final FormFieldSetter<TimeOfDay>? onSaved;
  final AutovalidateMode? autovalidateMode;

  String _format(TimeOfDay time) => numberingSystem.format(
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}');

  static TimeOfDay? _parse(String text) {
    final match = RegExp(r'^(\d{1,2})(?:(?:\s*[:.٫]\s*)?(\d{2}))?$')
        .firstMatch(meayarAsciiDigits(text));
    if (match == null) return null;
    final hour = int.parse(match[1]!);
    final minute = int.parse(match[2] ?? '0');
    if (hour > 23 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  @override
  Widget build(BuildContext context) {
    final loc = MeayarLocalizations.of(context);
    final invalid = numberingSystem.format(loc.timePickerInvalidTime);
    return MeayarTypedField<TimeOfDay>(
      value: value,
      format: _format,
      parse: (text) {
        final time = _parse(text);
        return (value: time, error: time == null ? invalid : null);
      },
      onChanged: onChanged,
      onCleared: () => onChanged(null),
      invalidMessage: invalid,
      leading: (_) => const Icon(MeayarIcons.clock),
      validator: validator,
      onSaved: onSaved,
      autovalidateMode: autovalidateMode,
      label: label,
      isMandatory: isMandatory,
      placeholder: placeholder ?? loc.timePickerPlaceholder,
      helperText: helperText,
      errorMessage: errorMessage,
      isError: isError,
      enabled: enabled,
    );
  }
}
