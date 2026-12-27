import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meayar_flutter/meayar.dart';

/// Arabic component strings without pulling in flutter_localizations.
class _Arabic extends LocalizationsDelegate<MeayarLocalizations> {
  const _Arabic();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MeayarLocalizations> load(Locale locale) => SynchronousFuture(MeayarLocalizations.arabic);

  @override
  bool shouldReload(_Arabic old) => false;
}

Future<void> pump(
  WidgetTester tester,
  Widget child, {
  double width = 402,
  double textScale = 1,
  VisualDensity density = VisualDensity.standard,
}) {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(MaterialApp(
    localizationsDelegates: const [_Arabic()],
    theme: MeayarTheme.createThemeData(brightness: Brightness.light).copyWith(visualDensity: density),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: MediaQueryData(size: Size(width, 900), textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Align(alignment: Alignment.topRight, child: child),
          ),
        ),
      ),
    ),
  ));
}

String fieldText(WidgetTester tester) => tester.widget<EditableText>(find.byType(EditableText)).controller.text;

Future<void> type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText), text);
  await tester.pump();
}

Future<void> blur(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
}

void main() {
  group('MeayarNumberField', () {
    late List<num?> reported;
    setUp(() => reported = []);

    Widget field({num? value, num? min = 0, num? max = 10, num step = 0.5}) =>
        MeayarNumberField(label: 'الدرجة', value: value, min: min, max: max, step: step, onChanged: reported.add);

    testWidgets('accepts 7.5 and clamps to max as it is typed', (tester) async {
      await pump(tester, field());
      await type(tester, '7.5');
      expect(fieldText(tester), '7.5');
      expect(reported.last, 7.5);
      await type(tester, '12');
      expect(fieldText(tester), '10');
      expect(reported.last, 10);
    });

    testWidgets('accepts Arabic-Indic and Persian digits and the Arabic decimal mark', (tester) async {
      await pump(tester, field());
      await type(tester, '٧٫٥');
      expect(fieldText(tester), '7.5');
      expect(reported.last, 7.5);
      await type(tester, '۹,۵');
      expect(fieldText(tester), '9.5');
      expect(reported.last, 9.5);
    });

    testWidgets('below min and off step are corrected on leaving the field', (tester) async {
      await pump(tester, field(min: 5));
      await type(tester, '1');
      expect(fieldText(tester), '1', reason: 'still typing, maybe towards 10');
      expect(reported.last, 5);
      await blur(tester);
      expect(fieldText(tester), '5');

      await type(tester, '7.3');
      expect(reported.last, 7.5);
      await blur(tester);
      expect(fieldText(tester), '7.5');

      await type(tester, '');
      expect(reported.last, isNull);
    });

    testWidgets('a whole number field refuses a decimal point and drops grouping', (tester) async {
      await pump(tester, field(max: null, step: 1));
      await type(tester, '1,500');
      expect(fieldText(tester), '1500');
      await type(tester, '7.5');
      expect(fieldText(tester), '1500');
      await type(tester, '٧٫٥');
      expect(fieldText(tester), '1500');
      await type(tester, 'abc');
      expect(fieldText(tester), '1500');
      expect(reported, [1500]);
    });

    testWidgets('buttons and arrow keys step by half and stop at the bounds', (tester) async {
      await pump(tester, field(value: 9.5));
      await tester.tap(find.bySemanticsLabel('زيادة'));
      await tester.pump();
      expect(fieldText(tester), '10');
      await tester.tap(find.bySemanticsLabel('زيادة'));
      await tester.pump();
      expect(reported, [10]);

      await tester.tap(find.byType(EditableText));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(fieldText(tester), '9');
      expect(reported.last, 9);
    });

    testWidgets('a value from the app is shown unchanged and not reported back', (tester) async {
      await pump(tester, field(value: 15));
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await blur(tester);
      expect(fieldText(tester), '15');
      await pump(tester, field(value: 2.5));
      expect(fieldText(tester), '2.5');
      expect(reported, isEmpty);
    });

    testWidgets('validator and onSaved get the number, and reset restores it', (tester) async {
      final form = GlobalKey<FormState>();
      num? saved;
      await pump(
        tester,
        Form(
          key: form,
          child: MeayarNumberField(
            value: 3,
            max: 10,
            validator: (v) => v == null ? 'مطلوبة' : null,
            onSaved: (v) => saved = v,
          ),
        ),
      );
      await type(tester, '');
      expect(form.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('مطلوبة'), findsOneWidget);
      await type(tester, '٨');
      expect(form.currentState!.validate(), isTrue);
      form.currentState!.save();
      expect(saved, 8);
      form.currentState!.reset();
      await tester.pump();
      expect(fieldText(tester), '3');
      form.currentState!.save();
      expect(saved, 3);
    });
  });

  group('MeayarTextField', () {
    testWidgets('maxLength stops typing and counts what was typed', (tester) async {
      await pump(tester, const MeayarTextField(label: 'السبب', maxLength: 5, helperText: 'باختصار'));
      expect(find.text('0/5'), findsOneWidget);
      await type(tester, 'محمد علي');
      expect(fieldText(tester), 'محمد ');
      expect(find.text('5/5'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('5 من 5')), findsOneWidget);
      expect(find.text('باختصار'), findsOneWidget);
    });

    testWidgets('clear button empties the field and reports it', (tester) async {
      final changes = <String>[];
      await pump(tester, MeayarTextField(showClearButton: true, onChanged: changes.add));
      expect(find.bySemanticsLabel('مسح'), findsNothing);
      await type(tester, 'حلب');
      await tester.tap(find.bySemanticsLabel('مسح'));
      await tester.pump();
      expect(fieldText(tester), '');
      expect(changes, ['حلب', '']);
      expect(find.bySemanticsLabel('مسح'), findsNothing);
    });

    testWidgets('clear button follows an app controller and hides when disabled', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pump(tester, MeayarTextField(controller: controller, showClearButton: true));
      controller.text = 'دمشق';
      await tester.pump();
      expect(find.bySemanticsLabel('مسح'), findsOneWidget);
      await pump(tester, MeayarTextField(controller: controller, showClearButton: true, enabled: false));
      expect(find.bySemanticsLabel('مسح'), findsNothing);
    });

    testWidgets('text survives removing the app controller', (tester) async {
      final controller = TextEditingController(text: 'حمص');
      addTearDown(controller.dispose);
      await pump(tester, MeayarTextField(controller: controller));
      await pump(tester, const MeayarTextField());
      expect(fieldText(tester), 'حمص');
    });

    testWidgets('unit is shown while empty, left of the amount, and read with the label', (tester) async {
      for (final ltr in [false, true]) {
        await pump(tester, MeayarTextField(label: 'المبلغ', suffixText: 'ل.س', forceLtrContent: ltr));
        await type(tester, '1500');
        expect(
          tester.getCenter(find.text('ل.س')).dx,
          lessThan(tester.getCenter(find.byType(EditableText)).dx - 100),
          reason: 'forceLtrContent: $ltr',
        );
        expect(find.bySemanticsLabel(RegExp('المبلغ ل.س')), findsOneWidget);
      }
    });

    testWidgets('passes autofocus, autofill hints and input formatters on', (tester) async {
      await pump(
        tester,
        MeayarTextField(
          autofocus: true,
          autofillHints: const [AutofillHints.password],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
      );
      await tester.pump();
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.focusNode.hasFocus, isTrue);
      expect(editable.autofillHints, ['password']);
      await type(tester, 'a1b2');
      expect(fieldText(tester), '12');
    });

    testWidgets('compact density lowers the box and keeps the 48px touch slot', (tester) async {
      Future<(double, double)> heights(VisualDensity density) async {
        await pump(tester, const MeayarTextField(), density: density);
        await tester.pumpAndSettle();
        return (
          tester.getSize(find.byType(AnimatedContainer)).height,
          tester.getSize(find.byType(MeayarTextField)).height,
        );
      }

      expect(await heights(VisualDensity.standard), (46.0, 48.0));
      expect(await heights(VisualDensity.compact), (38.0, 48.0));
    });
  });

  group('MeayarScaleInput', () {
    testWidgets('ten buttons wrap inside 402px at 2x text and report the choice', (tester) async {
      int? chosen;
      await pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => MeayarScaleInput(
            label: 'التقييم',
            value: chosen,
            onChanged: (v) => setState(() => chosen = v),
          ),
        ),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      final rows = <double>{};
      for (var n = 1; n <= 10; n++) {
        final rect = tester.getRect(find.bySemanticsLabel('$n من 10'));
        expect(rect.left, greaterThanOrEqualTo(16), reason: '$n');
        expect(rect.right, lessThanOrEqualTo(386), reason: '$n');
        expect(rect.width, greaterThanOrEqualTo(48), reason: '$n');
        expect(rect.height, greaterThanOrEqualTo(48), reason: '$n');
        rows.add(rect.top);
      }
      expect(rows.length, greaterThan(1));
      expect(
        tester.getCenter(find.text('1')).dx,
        greaterThan(tester.getCenter(find.text('2')).dx),
        reason: 'counts from the right',
      );

      await tester.tap(find.text('10'));
      await tester.pump();
      expect(chosen, 10);
      expect(
        tester.getSemantics(find.bySemanticsLabel('10 من 10')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );
    });

    testWidgets('is chosen from the keyboard and validated in a form', (tester) async {
      final form = GlobalKey<FormState>();
      int? chosen;
      await pump(
        tester,
        Form(
          key: form,
          child: StatefulBuilder(
            builder: (context, setState) => MeayarScaleInput(
              max: 5,
              value: chosen,
              onChanged: (v) => setState(() => chosen = v),
              validator: (v) => v == null ? 'اختر تقييمًا' : null,
            ),
          ),
        ),
      );
      expect(form.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('اختر تقييمًا'), findsOneWidget);
      for (final key in [LogicalKeyboardKey.tab, LogicalKeyboardKey.tab, LogicalKeyboardKey.enter]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }
      expect(chosen, 2);
      expect(form.currentState!.validate(), isTrue);
    });

    testWidgets('disabled ignores taps', (tester) async {
      final chosen = <int>[];
      await pump(tester, MeayarScaleInput(value: 3, enabled: false, onChanged: chosen.add));
      await tester.tap(find.text('4'));
      expect(chosen, isEmpty);
    });
  });

  testWidgets('segmented item colour fills only that item while selected', (tester) async {
    const danger = Color(0xFFB00020);
    Color fill(String title) =>
        tester.widget<Material>(find.ancestor(of: find.text(title), matching: find.byType(Material)).first).color!;

    Widget control(int selected) => MeayarSegmentedButton(
          selectedIndex: selected,
          onItemSelected: (_) {},
          items: const [
            MeayarButtonGroupItem(title: 'حاضر'),
            MeayarButtonGroupItem(title: 'غائب', selectedColor: danger),
          ],
        );

    await pump(tester, control(1));
    expect(fill('غائب'), danger);
    await pump(tester, control(0));
    await tester.pumpAndSettle();
    expect(fill('غائب'), Colors.transparent);
    expect(fill('حاضر'), MeayarColors.light.backgroundBrand);
  });

  testWidgets('a 10 star rating fits a 402px phone', (tester) async {
    await pump(tester, MeayarRating(rating: 7, maxRating: 10, onRatingChanged: (_) {}), textScale: 2);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(MeayarRating)).width, 280);
  });
}
