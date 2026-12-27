import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../core/icons/meayar_icons.dart';
import '../../core/localization/meayar_localizations.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/widgets/meayar_tap_target.dart';
import '../../core/utils/hijri_date.dart';
import '../../core/utils/meayar_numbering.dart';
import '../../core/widgets/meayar_focus_ring.dart';
import 'meayar_picker_support.dart';

enum MeayarCalendarType {
  gregorian,
  hijri,
}

enum _CalendarViewMode {
  days,
  months,
  years,
}

/// Official MEAYAR Inline Calendar component.
/// Fully supports both Gregorian and Islamic Hijri calendars.
/// Follows the app's ambient locale with support for explicit custom [Locale].
/// Uses native Row/Column layout without internal Scrollables to prevent gesture arena conflicts.
///
/// The day grid is a single Tab stop. Arrow keys move by day and week (mirrored
/// right to left), Home and End go to the start and end of the week, PageUp and
/// PageDown change the month, and Enter or Space selects.
class MeayarCalendar extends StatefulWidget {
  const MeayarCalendar({
    super.key,
    required this.selectedDate,
    required this.onDateSelected,
    this.calendarType = MeayarCalendarType.gregorian,
    this.locale,
    this.firstDayOfWeek,
    this.showBorder = true,
    this.customMonthNames,
    this.customWeekdayLabels,
    this.numberingSystem = MeayarNumberingSystem.latin,
    this.hijriConverter,
    this.firstDate,
    this.lastDate,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateSelected;
  final MeayarCalendarType calendarType;
  final Locale? locale;
  final int? firstDayOfWeek;
  final bool showBorder;
  final List<String>? customMonthNames;

  /// Seven labels ordered Sunday to Saturday; [firstDayOfWeek] rotates them.
  final List<String>? customWeekdayLabels;

  /// Digits of the day and year numbers.
  final MeayarNumberingSystem numberingSystem;

  /// Hijri conversion; defaults to [UmmAlQuraHijriConverter].
  final HijriConverter? hijriConverter;

  /// Earliest day that can be chosen (the time of day is ignored).
  final DateTime? firstDate;

  /// Latest day that can be chosen (the time of day is ignored).
  final DateTime? lastDate;

  /// Official Syrian / Levantine Gregorian month names (الشهور المشرقية السورية).
  ///
  /// NOTE: This fallback list is used because Dart's `package:intl` and Flutter's
  /// CLDR dataset do not currently support `ar_SY` or Levantine month names.
  /// `intl` only includes `ar`, `ar_EG`, and `ar_DZ`, aliasing `ar_SY` to `ar`
  /// (which produces Egyptian/Gulf names like 'يناير' and 'فبراير' instead of
  /// 'كانون الثاني' and 'شباط'). All other locales are resolved dynamically.
  static const List<String> syrianGregorianMonths = [
    'كانون الثاني',
    'شباط',
    'آذار',
    'نيسان',
    'أيار',
    'حزيران',
    'تموز',
    'آب',
    'أيلول',
    'تشرين الأول',
    'تشرين الثاني',
    'كانون الأول',
  ];

  @override
  State<MeayarCalendar> createState() => _MeayarCalendarState();
}

class _MeayarCalendarState extends State<MeayarCalendar> {
  late int _displayYear;
  late int _displayMonth; // 1-12
  /// The one day of the grid that Tab reaches.
  late int _cursorDay;
  final _dayNodes = List.generate(31, (_) => FocusNode());
  _CalendarViewMode _viewMode = _CalendarViewMode.days;
  ScrollController? _yearScrollController;

  HijriConverter get _hijri =>
      widget.hijriConverter ?? const UmmAlQuraHijriConverter();

  void _ensureLocaleInitialized(String localeName) {
    try {
      initializeDateFormatting(localeName, null);
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _initDisplayDates();
  }

  @override
  void didUpdateWidget(covariant MeayarCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedDate != oldWidget.selectedDate ||
        widget.calendarType != oldWidget.calendarType ||
        widget.hijriConverter != oldWidget.hijriConverter ||
        // By day: a bound like DateTime.now() differs on every rebuild.
        !DateUtils.isSameDay(widget.firstDate, oldWidget.firstDate) ||
        !DateUtils.isSameDay(widget.lastDate, oldWidget.lastDate)) {
      _initDisplayDates();
    }
  }

  @override
  void dispose() {
    _yearScrollController?.dispose();
    for (final node in _dayNodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// The years of the year grid, in the calendar's own era.
  List<int> _years() {
    final first = widget.firstDate == null
        ? _displayYear - 50
        : _parts(widget.firstDate!).year;
    final last = widget.lastDate == null
        ? _displayYear + 50
        : _parts(widget.lastDate!).year;
    return List.generate(last - first + 1, (i) => first + i);
  }

  void _openYearPicker() {
    final years = _years();
    // Rows are 52px apart and the grid is 250px high.
    final maxOffset = math.max(0.0, (years.length / 3).ceil() * 52.0 - 4.0 - 250.0);
    final scrollOffset = (years.indexOf(_displayYear) ~/ 3) * 52.0;

    _yearScrollController?.dispose();
    _yearScrollController = ScrollController(
      initialScrollOffset: math.min(scrollOffset, maxOffset),
    );
    setState(() {
      _viewMode = _CalendarViewMode.years;
    });
  }

  ({int year, int month, int day}) _parts(DateTime date) {
    if (widget.calendarType == MeayarCalendarType.hijri) {
      final h = _hijri.fromGregorian(date);
      return (year: h.hYear, month: h.hMonth, day: h.hDay);
    }
    return (year: date.year, month: date.month, day: date.day);
  }

  DateTime _toDate(int year, int month, int day) =>
      widget.calendarType == MeayarCalendarType.hijri
          ? _hijri.toGregorian(HijriDate(hYear: year, hMonth: month, hDay: day))
          : DateTime(year, month, day);

  DateTime _clamp(DateTime date) =>
      meayarClampDate(date, widget.firstDate, widget.lastDate);

  bool _isAllowed(DateTime date) => _clamp(date) == date;

  /// Whether any day of the month is within [MeayarCalendar.firstDate] and
  /// [MeayarCalendar.lastDate].
  bool _monthAllowed(int year, int month) {
    final first = widget.firstDate;
    final last = widget.lastDate;
    return (first == null ||
            !_toDate(year, month, _getDaysInMonth(year, month))
                .isBefore(DateUtils.dateOnly(first))) &&
        (last == null || !_toDate(year, month, 1).isAfter(DateUtils.dateOnly(last)));
  }

  void _show(DateTime date) {
    final parts = _parts(date);
    _displayYear = parts.year;
    _displayMonth = parts.month;
    _cursorDay = parts.day;
  }

  void _initDisplayDates() => _show(_clamp(widget.selectedDate));

  /// The cursor's day, [delta] months away (or that month's last day).
  DateTime _monthsAway(int delta) {
    final index = _displayYear * 12 + _displayMonth - 1 + delta;
    final year = index ~/ 12;
    final month = index % 12 + 1;
    return _toDate(year, month, math.min(_cursorDay, _getDaysInMonth(year, month)));
  }

  KeyEventResult _handleDayKey(KeyEvent event, int firstDayOfWeek) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final current = _toDate(_displayYear, _displayMonth, _cursorDay);
    final column = (current.weekday - firstDayOfWeek + 7) % 7;
    final forward = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    DateTime inDays(int days) =>
        DateTime(current.year, current.month, current.day + days);

    final DateTime target;
    if (key == LogicalKeyboardKey.arrowRight) {
      target = inDays(forward);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      target = inDays(-forward);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      target = inDays(-7);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      target = inDays(7);
    } else if (key == LogicalKeyboardKey.home) {
      target = inDays(-column);
    } else if (key == LogicalKeyboardKey.end) {
      target = inDays(6 - column);
    } else if (key == LogicalKeyboardKey.pageUp) {
      target = _monthsAway(-1);
    } else if (key == LogicalKeyboardKey.pageDown) {
      target = _monthsAway(1);
    } else {
      return KeyEventResult.ignored;
    }

    setState(() => _show(_clamp(target)));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dayNodes[_cursorDay - 1].requestFocus();
    });
    return KeyEventResult.handled;
  }

  Locale _getEffectiveLocale(BuildContext context) {
    if (widget.locale != null) {
      return widget.locale!;
    }
    return Localizations.maybeLocaleOf(context) ??
        View.maybeOf(context)?.platformDispatcher.locale ??
        WidgetsBinding.instance.platformDispatcher.locale;
  }

  int _getEffectiveFirstDayOfWeek(BuildContext context, Locale locale) {
    if (widget.firstDayOfWeek != null) {
      return widget.firstDayOfWeek!;
    }
    if (locale.languageCode == 'ar') {
      return DateTime.saturday; // 6 = Saturday in Syrian & Arab calendars
    }
    final matLoc = Localizations.of<MaterialLocalizations>(context, MaterialLocalizations);
    final ambientLocale = Localizations.maybeLocaleOf(context);
    if (matLoc != null && ambientLocale?.languageCode == locale.languageCode) {
      final idx = matLoc.firstDayOfWeekIndex;
      return idx == 0 ? DateTime.sunday : idx;
    }
    return DateTime.sunday; // 7 = Sunday in US / Western conventions
  }

  List<String> _getWeekdayLabels(BuildContext context, Locale locale, int firstDay) {
    if (widget.customWeekdayLabels != null && widget.customWeekdayLabels!.length >= 7) {
      // Index 0 is Sunday; DateTime.sunday is 7.
      return List.generate(
          7, (i) => widget.customWeekdayLabels![(firstDay + i) % 7]);
    }
    final localeName = locale.toString();
    _ensureLocaleInitialized(localeName);
    return List.generate(7, (i) {
      final dayOfWeek = ((firstDay - 1 + i) % 7) + 1;
      final sampleDay = dayOfWeek == DateTime.sunday ? 1 : dayOfWeek + 1;
      final sampleDate = DateTime(2026, 11, sampleDay);
      try {
        return DateFormat.EEEEE(localeName).format(sampleDate);
      } catch (_) {
        try {
          return DateFormat.EEEEE(locale.languageCode).format(sampleDate);
        } catch (_) {
          final isArabic = locale.languageCode == 'ar';
          switch (dayOfWeek) {
            case DateTime.saturday:
              return isArabic ? 'س' : 'S';
            case DateTime.sunday:
              return isArabic ? 'ح' : 'S';
            case DateTime.monday:
              return isArabic ? 'ن' : 'M';
            case DateTime.tuesday:
              return isArabic ? 'ث' : 'T';
            case DateTime.wednesday:
              return isArabic ? 'ر' : 'W';
            case DateTime.thursday:
              return isArabic ? 'خ' : 'T';
            case DateTime.friday:
              return isArabic ? 'ج' : 'F';
            default:
              return '';
          }
        }
      }
    });
  }

  String _getMonthName(int month, Locale locale) {
    final idx = (month - 1).clamp(0, 11);
    if (widget.customMonthNames != null && widget.customMonthNames!.length >= 12) {
      return widget.customMonthNames![idx];
    }
    if (widget.calendarType == MeayarCalendarType.hijri) {
      if (locale.languageCode == 'ar') {
        return HijriDate.arabicMonths[idx];
      }
      return HijriDate.englishMonths[idx];
    }

    // Gregorian calendar
    // 1. Levantine Arabic month names for `ar_SY` and `ar` without a country.
    // Used explicitly because Dart intl CLDR dataset does not support ar_SY and aliases it to ar (يناير / فبراير).
    if (locale.languageCode == 'ar' &&
        const [null, '', 'SY'].contains(locale.countryCode?.toUpperCase())) {
      return MeayarCalendar.syrianGregorianMonths[idx];
    }

    // 2. Dynamic localization from DateFormat for ALL locales (e.g. ar_EG -> نوفمبر, en_EG -> November, fr -> novembre, etc.)
    final date = DateTime(_displayYear, month, 1);
    final localeName = locale.toString();
    _ensureLocaleInitialized(localeName);
    try {
      return DateFormat.MMMM(localeName).format(date);
    } catch (_) {
      try {
        final languageCode = locale.languageCode;
        _ensureLocaleInitialized(languageCode);
        return DateFormat.MMMM(languageCode).format(date);
      } catch (_) {
        try {
          return DateFormat.MMMM('en').format(date);
        } catch (_) {
          return '$month';
        }
      }
    }
  }

  int _getDaysInMonth(int year, int month) {
    if (widget.calendarType == MeayarCalendarType.hijri) {
      return _hijri.daysInMonth(year, month);
    }
    return DateUtils.getDaysInMonth(year, month);
  }

  void _prevMonth() => setState(() => _show(_clamp(_monthsAway(-1))));

  void _nextMonth() => setState(() => _show(_clamp(_monthsAway(1))));

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;

    final effectiveLocale = _getEffectiveLocale(context);
    // An explicit calendar locale wins over the app's translation.
    final loc = widget.locale == null
        ? MeayarLocalizations.of(context)
        : effectiveLocale.languageCode == 'en'
            ? MeayarLocalizations.english
            : MeayarLocalizations.arabic;
    final firstDayOfWeek = _getEffectiveFirstDayOfWeek(context, effectiveLocale);
    final prevIcon = MeayarIcons.chevronLeft;
    final nextIcon = MeayarIcons.chevronRight;
    final inDays = _viewMode == _CalendarViewMode.days;
    final canGoBack = inDays &&
        _monthAllowed(
            _displayMonth == 1 ? _displayYear - 1 : _displayYear,
            _displayMonth == 1 ? 12 : _displayMonth - 1);
    final canGoForward = inDays &&
        _monthAllowed(
            _displayMonth == 12 ? _displayYear + 1 : _displayYear,
            _displayMonth == 12 ? 1 : _displayMonth + 1);

    return MeayarHitHost(child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 10.0),
      decoration: BoxDecoration(
        color: colors.backgroundSurface,
        borderRadius: meayar.shapes.medium,
        border: widget.showBorder
            ? Border.all(color: colors.borderSubtle, width: 1.0)
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header: Month & Year navigation + separate mode toggles
          Row(
            children: [
              // Previous Month button (active only in Days view, fixed 36dp)
              MeayarHitSlop(maxStart: 8.0, maxEnd: 0.0, child: MeayarFocusRing(borderRadius: BorderRadius.circular(24.0), child: IconButton(
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 36.0, minHeight: 36.0),
                iconSize: 20.0,
                icon: Icon(prevIcon),
                onPressed: canGoBack ? _prevMonth : null,
                tooltip: loc.previousMonthTooltip,
                color: inDays ? colors.iconPrimary : Colors.transparent,
                disabledColor: inDays ? colors.iconDisabled : null,
              ))),

              // Month & Year clickable dropdown selectors (takes center space).
              // The year drops to a second line when a long month name needs the room.
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4.0,
                  children: [
                    // Month Picker Pill
                    MeayarHitSlop(child: Semantics(button: true, expanded: _viewMode == _CalendarViewMode.months, child: MeayarFocusRing(borderRadius: BorderRadius.circular(8.0), child: Material(
                      color: _viewMode == _CalendarViewMode.months
                          ? colors.backgroundBrandSubtle
                          : Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _viewMode = _viewMode == _CalendarViewMode.months
                                ? _CalendarViewMode.days
                                : _CalendarViewMode.months;
                          });
                        },
                        borderRadius: BorderRadius.circular(8.0),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 5.0),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  _getMonthName(_displayMonth, effectiveLocale),
                                  style: typography.textSmBold.copyWith(
                                    color: _viewMode == _CalendarViewMode.months
                                        ? colors.textBrand
                                        : colors.textPrimary,
                                  ),
                                  // Never cut: the two Rabi' and Jumada months differ only at the end.
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              const SizedBox(width: 3.0),
                              RotatedBox(
                                quarterTurns: _viewMode == _CalendarViewMode.months ? 2 : 0,
                                child: Icon(
                                  MeayarIcons.chevronDown,
                                  size: 14.0,
                                  color: _viewMode == _CalendarViewMode.months
                                      ? colors.iconBrand
                                      : colors.iconSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )))),

                    // Year Picker Pill
                    MeayarHitSlop(child: Semantics(button: true, expanded: _viewMode == _CalendarViewMode.years, child: MeayarFocusRing(borderRadius: BorderRadius.circular(8.0), child: Material(
                      color: _viewMode == _CalendarViewMode.years
                          ? colors.backgroundBrandSubtle
                          : Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      child: InkWell(
                        onTap: () {
                          if (_viewMode == _CalendarViewMode.years) {
                            setState(() => _viewMode = _CalendarViewMode.days);
                          } else {
                            _openYearPicker();
                          }
                        },
                        borderRadius: BorderRadius.circular(8.0),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 5.0),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    widget.numberingSystem.format('$_displayYear'),
                                    style: typography.textSmBold.copyWith(
                                      color: _viewMode == _CalendarViewMode.years
                                          ? colors.textBrand
                                          : colors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 3.0),
                              RotatedBox(
                                quarterTurns: _viewMode == _CalendarViewMode.years ? 2 : 0,
                                child: Icon(
                                  MeayarIcons.chevronDown,
                                  size: 14.0,
                                  color: _viewMode == _CalendarViewMode.years
                                      ? colors.iconBrand
                                      : colors.iconSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )))),
                  ],
                ),
              ),

              // Next Month button (active only in Days view, fixed 36dp)
              MeayarHitSlop(maxStart: 0.0, maxEnd: 8.0, child: MeayarFocusRing(borderRadius: BorderRadius.circular(24.0), child: IconButton(
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 36.0, minHeight: 36.0),
                iconSize: 20.0,
                icon: Icon(nextIcon),
                onPressed: canGoForward ? _nextMonth : null,
                tooltip: loc.nextMonthTooltip,
                color: inDays ? colors.iconPrimary : Colors.transparent,
                disabledColor: inDays ? colors.iconDisabled : null,
              ))),
            ],
          ),
          const SizedBox(height: 12.0),

          // Body View
          if (_viewMode == _CalendarViewMode.days)
            _buildDaysGrid(context, effectiveLocale, firstDayOfWeek)
          else if (_viewMode == _CalendarViewMode.months)
            _buildMonthsGrid(context, effectiveLocale)
          else
            _buildYearsGrid(context),
        ],
      ),
    ));
  }

  Widget _buildDaysGrid(BuildContext context, Locale effectiveLocale, int firstDayOfWeek) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;

    final daysInMonth = _getDaysInMonth(_displayYear, _displayMonth);

    // Compute start day offset
    final firstWeekday =
        _toDate(_displayYear, _displayMonth, 1).weekday; // 1 = Monday ... 7 = Sunday
    final selectedParts = _parts(widget.selectedDate);

    final offset = (firstWeekday - firstDayOfWeek + 7) % 7;
    final totalCells = offset + daysInMonth;
    final numWeeks = (totalCells / 7.0).ceil();
    final weekdayLabels = _getWeekdayLabels(context, effectiveLocale, firstDayOfWeek);
    // Day rows grow with the text; the day number shrinks only if the column is too narrow.
    final dayHeight = math.max(38.0, MediaQuery.textScalerOf(context).scale(14.0) * 20.0 / 14.0 + 4.0);

    // Rows touch each other, so the 48px targets need a 48px pitch.
    const rowHeight = 48.0;

    return Column(
      children: [
        // Day Names Header
        Row(
          children: List.generate(7, (index) {
            return Expanded(
              child: Center(
                child: Text(
                  weekdayLabels[index],
                  style: typography.textXsMedium.copyWith(color: colors.textTertiary),
                ),
              ),
            );
          }),
        ),
        // 11px from the weekday names to the first day circle, as before.
        const SizedBox(height: 11.0 - (rowHeight - 38.0) / 2),

        // Grid of Days as pure Rows (No inner Scrollables!)
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          onKeyEvent: (_, event) => _handleDayKey(event, firstDayOfWeek),
          child: Column(children: List.generate(numWeeks, (weekIndex) {
          return SizedBox(
            height: rowHeight,
            child: Row(
              children: List.generate(7, (dayCol) {
                final cellIndex = weekIndex * 7 + dayCol;
                if (cellIndex < offset || cellIndex >= totalCells) {
                  return Expanded(child: SizedBox(height: dayHeight));
                }

                final day = cellIndex - offset + 1;
                final isSelected = selectedParts == (year: _displayYear, month: _displayMonth, day: day);
                final date = _toDate(_displayYear, _displayMonth, day);
                final allowed = _isAllowed(date);
                final node = _dayNodes[day - 1]..skipTraversal = day != _cursorDay;

                return Expanded(
                  child: MeayarTapTarget(child: SizedBox(
                    height: dayHeight,
                    child: Semantics(button: true, enabled: allowed, selected: isSelected, child: MeayarFocusRing(borderRadius: meayar.shapes.pill, inset: true, child: InkWell(
                      focusNode: node,
                      onTap: allowed
                          ? () {
                              setState(() => _cursorDay = day);
                              widget.onDateSelected(date);
                            }
                          : null,
                      borderRadius: meayar.shapes.pill,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected ? colors.backgroundBrand : Colors.transparent,
                        ),
                        alignment: Alignment.center,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            widget.numberingSystem.format('$day'),
                            style: typography.textSmMedium.copyWith(
                              color: isSelected
                                  ? colors.textInverse
                                  : allowed
                                      ? colors.textPrimary
                                      : colors.textDisabled,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ))),
                  )),
                );
              }),
            ),
          );
        })),
        ),
      ],
    );
  }

  void _selectMonth(int month) {
    DateTime newSelectedDate;
    if (widget.calendarType == MeayarCalendarType.hijri) {
      final h = _hijri.fromGregorian(widget.selectedDate);
      final maxDays = _hijri.daysInMonth(_displayYear, month);
      final day = h.hDay.clamp(1, maxDays);
      newSelectedDate = _hijri.toGregorian(HijriDate(hYear: _displayYear, hMonth: month, hDay: day));
    } else {
      final maxDays = DateUtils.getDaysInMonth(_displayYear, month);
      final day = widget.selectedDate.day.clamp(1, maxDays);
      newSelectedDate = DateTime(_displayYear, month, day);
    }

    newSelectedDate = _clamp(newSelectedDate);
    setState(() {
      _show(newSelectedDate);
      _viewMode = _CalendarViewMode.days;
    });

    widget.onDateSelected(newSelectedDate);
  }

  void _selectYear(int year) {
    DateTime newSelectedDate;
    if (widget.calendarType == MeayarCalendarType.hijri) {
      final h = _hijri.fromGregorian(widget.selectedDate);
      final maxDays = _hijri.daysInMonth(year, h.hMonth);
      final day = h.hDay.clamp(1, maxDays);
      newSelectedDate = _hijri.toGregorian(HijriDate(hYear: year, hMonth: h.hMonth, hDay: day));
    } else {
      final maxDays = DateUtils.getDaysInMonth(year, _displayMonth);
      final day = widget.selectedDate.day.clamp(1, maxDays);
      newSelectedDate = DateTime(year, _displayMonth, day);
    }

    newSelectedDate = _clamp(newSelectedDate);
    setState(() {
      _show(newSelectedDate);
      _viewMode = _CalendarViewMode.days;
    });

    widget.onDateSelected(newSelectedDate);
  }

  Widget _buildMonthsGrid(BuildContext context, Locale effectiveLocale) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;

    // The longest single word of any month name decides 3, 2 or 1 columns.
    var longestWord = 0.0;
    for (var month = 1; month <= 12; month++) {
      final painter = TextPainter(
        // What Text() inherits (letter spacing) counts towards the width.
        text: TextSpan(
          text: _getMonthName(month, effectiveLocale),
          style: DefaultTextStyle.of(context).style.merge(typography.textSmBold),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      longestWord = math.max(longestWord, painter.minIntrinsicWidth);
      painter.dispose();
    }

    return LayoutBuilder(builder: (context, constraints) {
      // 14 = cell margin, padding and border.
      final columns = constraints.maxWidth / 3 - 14.0 >= longestWord
          ? 3
          : constraints.maxWidth / 2 - 14.0 >= longestWord
              ? 2
              : 1;

      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 250.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(12 ~/ columns, (rowIndex) {
            return Row(
              children: List.generate(columns, (colIndex) {
                final month = rowIndex * columns + colIndex + 1;
                final isSelected = _displayMonth == month;
                final allowed = _monthAllowed(_displayYear, month);

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
                    child: Semantics(button: true, enabled: allowed, selected: isSelected, child: MeayarFocusRing(borderRadius: BorderRadius.circular(8.0), child: InkWell(
                      onTap: allowed ? () => _selectMonth(month) : null,
                      borderRadius: BorderRadius.circular(8.0),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48.0),
                        padding: const EdgeInsets.symmetric(horizontal: 2.0, vertical: 2.0),
                        decoration: BoxDecoration(
                          color: isSelected ? colors.backgroundBrand : colors.backgroundSubtle,
                          borderRadius: BorderRadius.circular(8.0),
                          border: Border.all(
                            color: isSelected ? colors.borderBrand : colors.borderSubtle,
                            width: 1.0,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _getMonthName(month, effectiveLocale),
                          style: (isSelected ? typography.textSmBold : typography.textSm).copyWith(
                            color: isSelected
                                ? colors.textInverse
                                : allowed
                                    ? colors.textPrimary
                                    : colors.textDisabled,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ))),
                  ),
                );
              }),
            );
          }),
        ),
      );
    });
  }

  Widget _buildYearsGrid(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;

    final years = _years();

    return SizedBox(
      height: 250.0,
      child: GridView.builder(
        controller: _yearScrollController,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 8.0,
          mainAxisSpacing: 4.0,
          mainAxisExtent: 48.0,
        ),
        itemCount: years.length,
        itemBuilder: (context, index) {
          final year = years[index];
          final isSelected = _displayYear == year;

          return MeayarTapTarget(child: Center(heightFactor: 1.0, child: SizedBox(height: 44.0, child: Semantics(button: true, selected: isSelected, child: MeayarFocusRing(borderRadius: BorderRadius.circular(8.0), inset: true, child: InkWell(
            onTap: () => _selectYear(year),
            borderRadius: BorderRadius.circular(8.0),
            child: Container(
              decoration: BoxDecoration(
                color: isSelected ? colors.backgroundBrand : colors.backgroundSubtle,
                borderRadius: BorderRadius.circular(8.0),
                border: Border.all(
                  color: isSelected ? colors.borderBrand : colors.borderSubtle,
                  width: 1.0,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                widget.numberingSystem.format('$year'),
                style: (isSelected ? typography.textSmBold : typography.textSm).copyWith(
                  color: isSelected ? colors.textInverse : colors.textPrimary,
                ),
              ),
            ),
          ))))));
        },
      ),
    );
  }
}
