import 'package:material_ui/material_ui.dart';
import '../../core/icons/meayar_icons.dart';
import '../../core/localization/meayar_localizations.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/utils/form_field_sync.dart';
import '../../core/widgets/meayar_tap_target.dart';
import '../../core/utils/hijri_date.dart';
import '../../core/utils/meayar_numbering.dart';
import '../feedback/meayar_dialog.dart';
import '../inputs/meayar_form_field_wrapper.dart';
import 'meayar_calendar.dart';
import 'meayar_picker_support.dart';
import '../../core/widgets/meayar_focus_ring.dart';

/// Official MEAYAR Date Picker input component.
/// Displays an interactive input box that opens a modal calendar on tap.
/// Full support for Gregorian & Islamic Hijri calendars.
/// Follows the app's ambient locale for calendar formatting with support for explicit custom [Locale].
/// UI labels and action buttons left null come from [MeayarLocalizations].
///
/// It is a [FormField] of [DateTime]: inside a [Form], [validator] and
/// [onSaved] receive [selectedDate]. With [allowTyping] the date can also be
/// typed, and a wrong or out-of-range entry fails validation.
class MeayarDatePicker extends StatelessWidget {
  const MeayarDatePicker({
    super.key,
    required this.selectedDate,
    required this.onDateSelected,
    this.label,
    this.isMandatory = false,
    this.placeholder,
    this.dialogTitle,
    @Deprecated('Use confirmText instead.')
    this.confirmButtonText,
    @Deprecated('Use cancelText instead.')
    this.cancelButtonText,
    this.confirmText,
    this.cancelText,
    this.helperText,
    this.errorMessage,
    this.isError = false,
    this.enabled = true,
    this.calendarType = MeayarCalendarType.gregorian,
    this.locale,
    this.firstDayOfWeek,
    this.customMonthNames,
    this.customWeekdayLabels,
    this.numberingSystem = MeayarNumberingSystem.latin,
    this.hijriConverter,
    this.dateFormatter,
    this.firstDate,
    this.lastDate,
    this.onCleared,
    this.allowTyping = false,
    this.validator,
    this.onSaved,
    this.autovalidateMode,
  });

  /// Earliest day that can be chosen or typed (the time of day is ignored).
  final DateTime? firstDate;

  /// Latest day that can be chosen or typed (the time of day is ignored).
  final DateTime? lastDate;

  /// Shows a clear button while a date is selected; set [selectedDate] to null
  /// when it is called.
  final VoidCallback? onCleared;

  /// Lets the date be typed as year/month/day or day/month/year, in Latin,
  /// Arabic-Indic or Persian digits, in [calendarType]. A button in the field
  /// opens the calendar.
  final bool allowTyping;

  /// Validates the date inside an enclosing [Form]. The returned message is
  /// shown under the field unless [errorMessage] is set.
  final FormFieldValidator<DateTime>? validator;

  /// Receives the date on [FormState.save].
  final FormFieldSetter<DateTime>? onSaved;
  final AutovalidateMode? autovalidateMode;

  final DateTime? selectedDate;
  final ValueChanged<DateTime> onDateSelected;
  final String? label;
  final bool isMandatory;

  /// Defaults to [MeayarLocalizations.datePickerPlaceholder], or
  /// [MeayarLocalizations.datePickerTypingPlaceholder] with [allowTyping].
  final String? placeholder;
  final String? dialogTitle;
  @Deprecated('Use confirmText instead.')
  final String? confirmButtonText;
  @Deprecated('Use cancelText instead.')
  final String? cancelButtonText;
  final String? confirmText;
  final String? cancelText;
  final String? helperText;
  final String? errorMessage;
  final bool isError;
  final bool enabled;
  final MeayarCalendarType calendarType;
  final Locale? locale;
  final int? firstDayOfWeek;
  final List<String>? customMonthNames;

  /// Seven labels ordered Sunday to Saturday; [firstDayOfWeek] rotates them.
  final List<String>? customWeekdayLabels;

  /// Digits of the field text and the calendar.
  final MeayarNumberingSystem numberingSystem;

  /// Hijri conversion; defaults to [UmmAlQuraHijriConverter].
  final HijriConverter? hijriConverter;

  /// Replaces the whole field text. By default `yyyy/MM/dd`, with a هـ / AH
  /// marker for Hijri dates.
  final String Function(DateTime date)? dateFormatter;

  Locale _getEffectiveLocale(BuildContext context) {
    if (locale != null) {
      return locale!;
    }
    return Localizations.maybeLocaleOf(context) ??
        View.maybeOf(context)?.platformDispatcher.locale ??
        WidgetsBinding.instance.platformDispatcher.locale;
  }

  String _formatDate(DateTime date, Locale locale) {
    if (dateFormatter != null) return dateFormatter!(date);
    String ymd(int y, int m, int d) => numberingSystem.format(
        '$y/${m.toString().padLeft(2, '0')}/${d.toString().padLeft(2, '0')}');
    if (calendarType == MeayarCalendarType.hijri) {
      final h = (hijriConverter ?? const UmmAlQuraHijriConverter())
          .fromGregorian(date);
      final marker = locale.languageCode == 'ar' ? 'هـ' : 'AH';
      return '${ymd(h.hYear, h.hMonth, h.hDay)} $marker';
    }
    return ymd(date.year, date.month, date.day);
  }

  /// Reads a typed date; the four-digit group is the year.
  MeayarEntry<DateTime> _parse(
      String text, Locale locale, MeayarLocalizations loc) {
    final MeayarEntry<DateTime> invalid =
        (value: null, error: numberingSystem.format(loc.datePickerInvalidDate));
    final match = RegExp(r'^(\d{1,4})\s*[/\-. ]\s*(\d{1,2})\s*[/\-. ]\s*(\d{1,4})$')
        .firstMatch(meayarAsciiDigits(text).replaceFirst(RegExp(r'\s*(هـ|ه|AH|ah)$'), ''));
    if (match == null) return invalid;
    final a = match[1]!;
    final c = match[3]!;
    final yearFirst = a.length == 4 && c.length <= 2;
    if (!yearFirst && !(c.length == 4 && a.length <= 2)) return invalid;
    final year = int.parse(yearFirst ? a : c);
    final month = int.parse(match[2]!);
    final day = int.parse(yearFirst ? c : a);
    if (year < 1 || month < 1 || month > 12 || day < 1) return invalid;

    final DateTime date;
    if (calendarType == MeayarCalendarType.hijri) {
      final hijri = hijriConverter ?? const UmmAlQuraHijriConverter();
      if (day > hijri.daysInMonth(year, month)) return invalid;
      date = hijri.toGregorian(HijriDate(hYear: year, hMonth: month, hDay: day));
    } else {
      if (day > DateUtils.getDaysInMonth(year, month)) return invalid;
      date = DateTime(year, month, day);
    }

    final allowed = meayarClampDate(date, firstDate, lastDate);
    if (allowed != date) {
      final template = allowed.isAfter(date)
          ? loc.datePickerMinDateTemplate
          : loc.datePickerMaxDateTemplate;
      return (
        value: null,
        error: template.replaceAll('{date}', _formatDate(allowed, locale)),
      );
    }
    return (value: date, error: null);
  }

  void _showCalendarDialog(BuildContext context, Locale effectiveLocale,
      ValueChanged<DateTime> onPicked) {
    FocusScope.of(context).unfocus();
    DateTime tempDate =
        meayarClampDate(selectedDate ?? DateTime.now(), firstDate, lastDate);
    final isHijri = calendarType == MeayarCalendarType.hijri;

    final loc = MeayarLocalizations.of(context);
    final effectiveDialogTitle = dialogTitle ??
        (isHijri ? loc.datePickerSelectDateHijri : loc.datePickerSelectDateGregorian);
    final effectiveConfirm = confirmText ?? confirmButtonText;
    final effectiveCancel = cancelText ?? cancelButtonText;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return MeayarDialog(
              title: effectiveDialogTitle,
              confirmText: effectiveConfirm,
              cancelText: effectiveCancel,
              pinActions: true,
              onConfirm: () {
                Navigator.of(dialogContext).pop();
                onPicked(tempDate);
              },
              onCancel: () {
                Navigator.of(dialogContext).pop();
              },
              content: MeayarCalendar(
                selectedDate: tempDate,
                calendarType: calendarType,
                locale: effectiveLocale,
                firstDayOfWeek: firstDayOfWeek,
                customMonthNames: customMonthNames,
                customWeekdayLabels: customWeekdayLabels,
                numberingSystem: numberingSystem,
                hijriConverter: hijriConverter,
                firstDate: firstDate,
                lastDate: lastDate,
                showBorder: false,
                onDateSelected: (newDate) {
                  setDialogState(() {
                    tempDate = newDate;
                  });
                },
              ),
            );
          },
        );
      },
    ).then((_) {
      FocusManager.instance.primaryFocus?.unfocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    assert(firstDate == null || lastDate == null || !lastDate!.isBefore(firstDate!),
        'lastDate must not be before firstDate');
    final effectiveLocale = _getEffectiveLocale(context);
    if (allowTyping) return _buildTyped(context, effectiveLocale);

    return FormField<DateTime>(
      initialValue: selectedDate,
      enabled: enabled,
      autovalidateMode: autovalidateMode,
      validator: validator == null ? null : (_) => validator!(selectedDate),
      onSaved: onSaved == null ? null : (_) => onSaved!(selectedDate),
      builder: (field) => _buildButtonField(field, effectiveLocale),
    );
  }

  Widget _buildTyped(BuildContext context, Locale effectiveLocale) {
    final loc = MeayarLocalizations.of(context);
    return MeayarTypedField<DateTime>(
      value: selectedDate,
      format: (date) => _formatDate(date, effectiveLocale),
      parse: (text) => _parse(text, effectiveLocale, loc),
      onChanged: onDateSelected,
      onCleared: onCleared,
      invalidMessage: numberingSystem.format(loc.datePickerInvalidDate),
      leading: (pick) => Builder(
        builder: (context) => MeayarFieldIconButton(
          icon: MeayarIcons.calendar,
          tooltip: loc.datePickerOpenCalendarLabel,
          onPressed: enabled
              ? () => _showCalendarDialog(context, effectiveLocale, pick)
              : null,
        ),
      ),
      validator: validator,
      onSaved: onSaved,
      autovalidateMode: autovalidateMode,
      label: label,
      isMandatory: isMandatory,
      placeholder: placeholder ?? loc.datePickerTypingPlaceholder,
      helperText: helperText,
      errorMessage: errorMessage,
      isError: isError,
      enabled: enabled,
    );
  }

  Widget _buildButtonField(
      FormFieldState<DateTime> field, Locale effectiveLocale) {
    final context = field.context;
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;
    final loc = MeayarLocalizations.of(context);

    final effectivePlaceholder = placeholder ?? loc.datePickerPlaceholder;
    final effectiveError =
        errorMessage?.isNotEmpty == true ? errorMessage : field.errorText;
    final hasError = isError || (effectiveError != null && effectiveError.isNotEmpty);
    final clearable = enabled && onCleared != null && selectedDate != null;
    final borderColor = !enabled
        ? colors.borderSubtle
        : hasError
            ? colors.borderError
            : colors.borderDefault;

    Widget box = MeayarTapTarget(child: MergeSemantics(child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: MeayarFocusRing(borderRadius: meayar.shapes.small, child: InkWell(
        onTap: enabled
            ? () => _showCalendarDialog(context, effectiveLocale, (date) {
                  onDateSelected(date);
                  didChangeNextFrame(field, date);
                })
            : null,
        borderRadius: meayar.shapes.small,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44.0),
          // Room for the clear button laid over the end.
          padding: EdgeInsetsDirectional.only(start: 12.0, end: clearable ? 44.0 : 12.0),
          decoration: BoxDecoration(
            color: enabled ? colors.backgroundSubtle : colors.backgroundDisabled,
            borderRadius: meayar.shapes.small,
            border: Border.all(color: borderColor, width: hasError ? 1.5 : 1.0),
          ),
          child: Row(
            children: [
              Icon(
                MeayarIcons.calendar,
                color: enabled ? colors.iconSecondary : colors.iconDisabled,
                size: 20.0,
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: Text(
                  selectedDate != null ? _formatDate(selectedDate!, effectiveLocale) : effectivePlaceholder,
                  style: typography.textSm.copyWith(
                    color: !enabled
                        ? colors.textDisabled
                        : selectedDate != null
                            ? colors.textPrimary
                            : colors.textTertiary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      )))));

    if (clearable) {
      box = Stack(
        alignment: AlignmentDirectional.centerEnd,
        children: [
          box,
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6.0),
            child: MeayarFieldIconButton(
              icon: MeayarIcons.close,
              tooltip: loc.clearFieldLabel,
              onPressed: () {
                onCleared!();
                didChangeNextFrame(field, null);
              },
            ),
          ),
        ],
      );
    }

    return MeayarFormFieldWrapper(
      label: label,
      isMandatory: isMandatory,
      helperText: helperText,
      errorMessage: effectiveError,
      isError: isError || field.hasError,
      enabled: enabled,
      labelledByChild: true,
      child: box,
    );
  }
}
