import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meayar_flutter/meayar.dart';

final _form = GlobalKey<FormState>();

Widget _app(Widget child) => MeayarTheme(
      data: MeayarThemeData.light,
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: SingleChildScrollView(child: Form(key: _form, child: child)),
        ),
      ),
    );

/// A date picker whose parent keeps the value, as an app would.
Widget _datePicker(
  List<DateTime?> log, {
  DateTime? initial,
  DateTime? first,
  DateTime? last,
  bool typing = true,
  bool clearable = false,
  MeayarCalendarType type = MeayarCalendarType.gregorian,
}) {
  var value = initial;
  return StatefulBuilder(
    builder: (context, setState) => MeayarDatePicker(
      selectedDate: value,
      firstDate: first,
      lastDate: last,
      allowTyping: typing,
      calendarType: type,
      onDateSelected: (d) => setState(() => log.add(value = d)),
      onCleared: clearable ? () => setState(() => log.add(value = null)) : null,
      validator: (d) => d == null ? 'التاريخ مطلوب' : null,
    ),
  );
}

Widget _timePicker(List<TimeOfDay?> log, {TimeOfDay? initial}) {
  var value = initial;
  return StatefulBuilder(
    builder: (context, setState) => MeayarTimePicker(
      value: value,
      onChanged: (t) => setState(() => log.add(value = t)),
      validator: (t) => t == null ? 'الوقت مطلوب' : null,
    ),
  );
}

String _text(WidgetTester t) =>
    t.widget<EditableText>(find.byType(EditableText)).controller.text;

Future<bool> _validate(WidgetTester t) async {
  final ok = _form.currentState!.validate();
  await t.pumpAndSettle();
  return ok;
}

Future<void> _type(WidgetTester t, String text) async {
  await t.enterText(find.byType(EditableText), text);
  await t.pumpAndSettle();
}

Future<void> _press(WidgetTester t, LogicalKeyboardKey key) async {
  await t.sendKeyEvent(key);
  await t.pumpAndSettle();
}

/// An inline calendar around May 2026, allowing 4 to 20 May.
Widget _calendar(List<DateTime> log, {DateTime? first, DateTime? last}) {
  var value = DateTime(2026, 5, 13); // a Wednesday
  return StatefulBuilder(
    builder: (context, setState) => MeayarCalendar(
      selectedDate: value,
      firstDate: first,
      lastDate: last,
      onDateSelected: (d) => setState(() => log.add(value = d)),
    ),
  );
}

/// Focuses the day grid's tab stop the way a keyboard user would.
Future<void> _tabTo(WidgetTester t, String day) async {
  for (var i = 0; i < 20; i++) {
    await _press(t, LogicalKeyboardKey.tab);
    if (_focusedDay(t) == day) return;
  }
  fail('Tab never reached day $day');
}

String? _focusedDay(WidgetTester t) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  final texts = find.descendant(
      of: find.byElementPredicate((e) => e == context), matching: find.byType(Text));
  return texts.evaluate().length == 1
      ? (texts.evaluate().single.widget as Text).data
      : null;
}

void main() {
  testWidgets('Form.validate shows an error on an empty date and time', (t) async {
    await t.pumpWidget(_app(Column(children: [
      _datePicker([], typing: false),
      _timePicker([]),
    ])));
    expect(await _validate(t), isFalse);
    expect(find.text('التاريخ مطلوب'), findsOneWidget);
    expect(find.text('الوقت مطلوب'), findsOneWidget);
  });

  testWidgets('a picked date passes validation and is saved', (t) async {
    DateTime? saved;
    var value = DateTime(2026, 5, 13);
    await t.pumpWidget(_app(MeayarDatePicker(
      selectedDate: value,
      onDateSelected: (d) => value = d,
      validator: (d) => d == null ? 'مطلوب' : null,
      onSaved: (d) => saved = d,
    )));
    expect(await _validate(t), isTrue);
    _form.currentState!.save();
    expect(saved, DateTime(2026, 5, 13));
  });

  testWidgets('a date is typed in any digits, year or day first', (t) async {
    final log = <DateTime?>[];
    await t.pumpWidget(_app(_datePicker(log)));
    for (final (text, date) in [
      ('٢٠٢٦/٠٣/٠٥', DateTime(2026, 3, 5)),
      ('۲۰۲۶-۰۴-۰۶', DateTime(2026, 4, 6)),
      ('7/8/2026', DateTime(2026, 8, 7)),
    ]) {
      await _type(t, text);
      expect(log.last, date, reason: text);
    }
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(_text(t), '2026/08/07');
    expect(await _validate(t), isTrue);
  });

  testWidgets('wrong and out-of-range typing never selects', (t) async {
    final log = <DateTime?>[];
    await t.pumpWidget(_app(_datePicker(log,
        initial: DateTime(2026, 5, 13),
        first: DateTime(2026, 5, 4, 18),
        last: DateTime(2026, 5, 20))));
    for (final (text, message) in [
      ('2026/05/03', 'لا يُقبل تاريخ قبل 2026/05/04'),
      ('2026/05/21', 'لا يُقبل تاريخ بعد 2026/05/20'),
      ('2026/02/30', 'تاريخ غير صالح. اكتبه هكذا: 2026/03/25'),
      ('05/06/07', 'تاريخ غير صالح. اكتبه هكذا: 2026/03/25'),
    ]) {
      await _type(t, text);
      expect(await _validate(t), isFalse, reason: text);
      expect(find.text(message), findsOneWidget, reason: text);
    }
    expect(log, isEmpty);
    // The bounds themselves are allowed, whatever their time of day.
    await _type(t, '2026/05/04');
    expect(log, [DateTime(2026, 5, 4)]);
    expect(await _validate(t), isTrue);
  });

  testWidgets('the typing error shows on leaving the field, not while typing',
      (t) async {
    await t.pumpWidget(_app(_datePicker([])));
    await _type(t, '2026/0');
    expect(find.textContaining('تاريخ غير صالح'), findsNothing);
    FocusManager.instance.primaryFocus!.unfocus();
    await t.pumpAndSettle();
    expect(find.textContaining('تاريخ غير صالح'), findsOneWidget);
    expect(_text(t), '2026/0');
  });

  testWidgets('erasing clears only when onCleared is given', (t) async {
    final log = <DateTime?>[];
    await t.pumpWidget(_app(_datePicker(log, initial: DateTime(2026, 5, 13))));
    await _type(t, '');
    expect(await _validate(t), isFalse);
    FocusManager.instance.primaryFocus!.unfocus();
    await t.pumpAndSettle();
    expect(_text(t), '2026/05/13');
    expect(log, isEmpty);

    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
        _app(_datePicker(log, initial: DateTime(2026, 5, 13), clearable: true)));
    await _type(t, '');
    expect(log, [null]);
  });

  testWidgets('the clear button empties both kinds of date field', (t) async {
    for (final typing in [false, true]) {
      final log = <DateTime?>[];
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(_app(_datePicker(log,
          initial: DateTime(2026, 5, 13), typing: typing, clearable: true)));
      await t.tap(find.byTooltip('مسح'));
      await t.pumpAndSettle();
      expect(log, [null]);
      expect(find.text('2026/05/13'), findsNothing);
      expect(find.byTooltip('مسح'), findsNothing);
      expect(await _validate(t), isFalse);
      expect(find.text('التاريخ مطلوب'), findsOneWidget);
    }
  });

  testWidgets('a Hijri field reads Hijri dates and its range', (t) async {
    final log = <DateTime?>[];
    await t.pumpWidget(_app(_datePicker(log,
        type: MeayarCalendarType.hijri, last: DateTime(2026, 6, 20))));
    await _type(t, '١٤٤٨/١/١');
    expect(log, [DateTime(2026, 6, 16)]); // Umm al-Qura 1 Muharram 1448
    await _type(t, '1448/02/01 هـ');
    expect(await _validate(t), isFalse);
    expect(find.text('لا يُقبل تاريخ بعد 1448/01/05 هـ'), findsOneWidget);
    expect(log, hasLength(1));
  });

  testWidgets('the calendar button picks within the range', (t) async {
    final log = <DateTime?>[];
    await t.pumpWidget(_app(_datePicker(log,
        first: DateTime(2000, 1, 1), last: DateTime(2000, 1, 20))));
    await _type(t, 'x');
    await t.tap(find.byTooltip('فتح التقويم'));
    await t.pumpAndSettle();
    await t.tap(find.text('تأكيد'));
    await t.pumpAndSettle();
    // Today is past the range, so the calendar opens on its last day.
    expect(log, [DateTime(2000, 1, 20)]);
    expect(_text(t), '2000/01/20');
    expect(await _validate(t), isTrue);
  });

  testWidgets('a value set by the parent replaces the text', (t) async {
    Widget picker(DateTime date) =>
        _app(MeayarDatePicker(selectedDate: date, allowTyping: true, onDateSelected: (_) {}));
    await t.pumpWidget(picker(DateTime(2026, 5, 13)));
    await _type(t, 'x');
    await t.pumpWidget(picker(DateTime(2026, 7, 1)));
    await t.pumpAndSettle();
    expect(_text(t), '2026/07/01');
  });

  testWidgets('Form.reset drops a wrong entry', (t) async {
    await t.pumpWidget(_app(_datePicker([], initial: DateTime(2026, 5, 13))));
    await _type(t, '99');
    expect(await _validate(t), isFalse);
    _form.currentState!.reset();
    await t.pumpAndSettle();
    expect(_text(t), '2026/05/13');
    expect(find.textContaining('تاريخ غير صالح'), findsNothing);
  });

  testWidgets('a time is typed in several shapes and digits', (t) async {
    final log = <TimeOfDay?>[];
    await t.pumpWidget(_app(_timePicker(log)));
    for (final (text, time) in [
      ('٩:٣٠', const TimeOfDay(hour: 9, minute: 30)),
      ('1430', const TimeOfDay(hour: 14, minute: 30)),
      ('945', const TimeOfDay(hour: 9, minute: 45)),
      ('21.05', const TimeOfDay(hour: 21, minute: 5)),
      ('8', const TimeOfDay(hour: 8, minute: 0)),
    ]) {
      await _type(t, text);
      expect(log.last, time, reason: text);
    }
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(_text(t), '08:00');
  });

  testWidgets('a wrong time fails and erasing gives null', (t) async {
    final log = <TimeOfDay?>[];
    await t.pumpWidget(
        _app(_timePicker(log, initial: const TimeOfDay(hour: 10, minute: 0))));
    for (final text in ['24:00', '10:60', '10:5', 'ظهرا']) {
      await _type(t, text);
      expect(await _validate(t), isFalse, reason: text);
      expect(find.text('وقت غير صالح. اكتبه هكذا: 14:30'), findsOneWidget);
    }
    expect(log, isEmpty);
    await _type(t, '');
    expect(log, [null]);
    expect(await _validate(t), isFalse);
    expect(find.text('الوقت مطلوب'), findsOneWidget);
  });

  testWidgets('days outside the range cannot be tapped', (t) async {
    final log = <DateTime>[];
    await t.pumpWidget(_app(_calendar(log,
        first: DateTime(2026, 5, 4, 12), last: DateTime(2026, 5, 20))));
    await t.tap(find.text('3'));
    await t.tap(find.text('21'));
    await t.pumpAndSettle();
    expect(log, isEmpty);
    await t.tap(find.text('4'));
    await t.tap(find.text('20'));
    expect(log, [DateTime(2026, 5, 4), DateTime(2026, 5, 20)]);
    // Neither neighbouring month has an allowed day.
    for (final tooltip in ['الشهر السابق', 'الشهر التالي']) {
      final button = t.widget<IconButton>(find.ancestor(
          of: find.byTooltip(tooltip), matching: find.byType(IconButton)));
      expect(button.onPressed, isNull, reason: tooltip);
    }
  });

  testWidgets('the day grid is one tab stop with mirrored arrows', (t) async {
    final log = <DateTime>[];
    await t.pumpWidget(_app(_calendar(log)));
    await _tabTo(t, '13');
    // Right to left: the left arrow goes forward.
    await _press(t, LogicalKeyboardKey.arrowLeft);
    expect(_focusedDay(t), '14');
    await _press(t, LogicalKeyboardKey.arrowRight);
    await _press(t, LogicalKeyboardKey.arrowRight);
    expect(_focusedDay(t), '12');
    await _press(t, LogicalKeyboardKey.arrowDown);
    expect(_focusedDay(t), '19');
    await _press(t, LogicalKeyboardKey.arrowUp);
    expect(_focusedDay(t), '12');
    // The week starts on Saturday (9 May) and ends on Friday (15 May).
    await _press(t, LogicalKeyboardKey.home);
    expect(_focusedDay(t), '9');
    await _press(t, LogicalKeyboardKey.end);
    expect(_focusedDay(t), '15');
    await _press(t, LogicalKeyboardKey.enter);
    expect(log, [DateTime(2026, 5, 15)]);
    // Tab leaves the grid instead of going to the next day.
    await _press(t, LogicalKeyboardKey.tab);
    expect(_focusedDay(t), isNot('16'));
  });

  testWidgets('PageUp and PageDown change month and keys stop at the range',
      (t) async {
    final log = <DateTime>[];
    await t.pumpWidget(_app(_calendar(log,
        first: DateTime(2026, 4, 20), last: DateTime(2026, 6, 10))));
    await _tabTo(t, '13');
    await _press(t, LogicalKeyboardKey.pageDown);
    expect(find.text('حزيران'), findsOneWidget);
    expect(_focusedDay(t), '10'); // 13 June is past lastDate
    await _press(t, LogicalKeyboardKey.arrowDown);
    await _press(t, LogicalKeyboardKey.space);
    expect(log, [DateTime(2026, 6, 10)]);
    await _press(t, LogicalKeyboardKey.pageUp);
    await _press(t, LogicalKeyboardKey.pageUp);
    expect(find.text('نيسان'), findsOneWidget);
    expect(_focusedDay(t), '20');
    // Crossing a month boundary with an arrow follows the day.
    await _press(t, LogicalKeyboardKey.pageDown);
    for (var i = 0; i < 3; i++) {
      await _press(t, LogicalKeyboardKey.arrowUp);
    }
    expect(find.text('نيسان'), findsOneWidget);
    expect(_focusedDay(t), '29');
  });

  testWidgets('a bound that moves within its day keeps the shown month', (t) async {
    Widget calendar() => _app(MeayarCalendar(
          selectedDate: DateTime(2026, 5, 13),
          lastDate: DateTime.now().add(const Duration(days: 3650)),
          onDateSelected: (_) {},
        ));
    await t.pumpWidget(calendar());
    await t.tap(find.byTooltip('الشهر التالي'));
    await t.pumpWidget(calendar());
    await t.pumpAndSettle();
    expect(find.text('حزيران'), findsOneWidget);
  });

  testWidgets('a birth year is one jump away and bounded', (t) async {
    final log = <DateTime>[];
    await t.pumpWidget(_app(_calendar(log,
        first: DateTime(1940, 6, 1), last: DateTime(2026, 5, 20))));
    await t.tap(find.text('2026'));
    await t.pumpAndSettle();
    expect(find.text('2027'), findsNothing);
    await t.scrollUntilVisible(find.text('1940'), -250,
        scrollable: find.descendant(
            of: find.byType(GridView), matching: find.byType(Scrollable)));
    expect(find.text('1939'), findsNothing);
    await t.tap(find.text('1940'));
    await t.pumpAndSettle();
    expect(log, [DateTime(1940, 6, 1)]); // 13 May 1940 is before firstDate
    expect(find.text('حزيران'), findsOneWidget);
  });
}
