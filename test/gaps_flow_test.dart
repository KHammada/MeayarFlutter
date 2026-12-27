import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meayar_flutter/meayar.dart';

Widget _app(Widget child, {TextDirection direction = TextDirection.rtl}) => MaterialApp(
      theme: MeayarTheme.createThemeData(meayarData: MeayarThemeData.light),
      home: Scaffold(
        body: Directionality(
          textDirection: direction,
          child: Center(child: SizedBox(width: 402, child: child)),
        ),
      ),
    );

const _long = 'بانتظار موافقة مدير مكتب التدريب والتأهيل المركزي على الخطة المعدّلة';

class _Tabs extends StatefulWidget {
  const _Tabs(this.labels);

  final List<String> labels;

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  int selected = 0;

  @override
  Widget build(BuildContext context) => MeayarTabs(
        tabs: widget.labels,
        selectedIndex: selected,
        onTabSelected: (index) => setState(() => selected = index),
      );
}

SemanticsData _data(WidgetTester tester, String text) =>
    tester.getSemantics(find.text(text)).getSemanticsData();

void main() {
  for (final axis in Axis.values) {
    testWidgets('long Arabic step titles fit 402 (${axis.name})', (tester) async {
      await tester.pumpWidget(_app(MeayarStepper(
        axis: axis,
        currentStepIndex: 1,
        steps: List.generate(4, (i) => MeayarStep(title: '$_long $i', subtitle: _long)),
      )));
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 4; i++) {
        final rect = tester.getRect(find.text('$_long $i'));
        expect(rect.left, greaterThanOrEqualTo(199.0));
        expect(rect.right, lessThanOrEqualTo(601.0));
      }
      // Vertical titles wrap in full; horizontal ones stop at two lines.
      final title = tester.renderObject<RenderParagraph>(find.text('$_long 3'));
      expect(title.didExceedMaxLines, axis == Axis.horizontal);
    });

    testWidgets('step states are drawn and announced (${axis.name})', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(MeayarStepper(
        axis: axis,
        currentStepIndex: 3,
        steps: const [
          MeayarStep(title: 'أ'),
          MeayarStep(title: 'ب', state: MeayarStepState.skipped),
          MeayarStep(title: 'ج', state: MeayarStepState.rejected),
          MeayarStep(title: 'د', state: MeayarStepState.pending),
        ],
      )));
      expect(_data(tester, 'أ').value, 'Completed');
      expect(_data(tester, 'ب').value, 'Skipped');
      expect(_data(tester, 'ج').value, 'Rejected');
      expect(_data(tester, 'د').value, '');
      expect(find.byIcon(MeayarIcons.check), findsOneWidget);
      expect(find.byIcon(MeayarIcons.remove), findsOneWidget);
      expect(find.byIcon(MeayarIcons.close), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(tester.widget<Text>(find.text('ج')).style!.color, const Color(0xFFCC2A1E));
      handle.dispose();
    });
  }

  testWidgets('timeline reads who did what, when and why; the name is a link', (tester) async {
    final handle = tester.ensureSemantics();
    var opened = 0;
    await tester.pumpWidget(_app(MeayarTimeline(entries: [
      MeayarTimelineEntry(
        actor: 'سارة الأحمد',
        onActorTap: () => opened++,
        action: 'رفضت الكتاب',
        time: '10:30',
        note: _long,
      ),
      const MeayarTimelineEntry(actor: 'علي حسن', action: 'رفع الكتاب', time: '09:00'),
      const MeayarTimelineEntry(action: 'أُرشف الكتاب'),
    ])));
    expect(tester.takeException(), isNull);
    expect(_data(tester, 'سارة الأحمد').flagsCollection.isLink, isTrue);
    expect(_data(tester, 'رفضت الكتاب').flagsCollection.isLink, isFalse);
    expect(find.text('10:30'), findsOneWidget);
    expect(find.text(_long), findsOneWidget);
    expect(_data(tester, 'علي حسن رفع الكتاب').label, 'علي حسن رفع الكتاب\n09:00');
    expect(find.text('أُرشف الكتاب'), findsOneWidget);
    await tester.tap(find.text('سارة الأحمد'));
    expect(opened, 1);
    // The target is 48 high around the 20px line, without pushing the time away.
    final name = tester.getRect(find.text('سارة الأحمد'));
    await tester.tapAt(name.topCenter - const Offset(0, 13));
    await tester.tapAt(name.bottomCenter + const Offset(0, 13));
    expect(opened, 3);
    expect(tester.getRect(find.text('10:30')).top - name.bottom, lessThan(4.0));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(opened, 4);
    handle.dispose();
  });

  testWidgets('a name link with nothing under it keeps its 48px target', (tester) async {
    var opened = 0;
    await tester.pumpWidget(_app(MeayarTimeline(entries: [
      MeayarTimelineEntry(actor: 'سارة الأحمد', onActorTap: () => opened++, action: 'وافقت'),
    ])));
    final name = tester.getRect(find.text('سارة الأحمد'));
    await tester.tapAt(name.topCenter - const Offset(0, 13));
    await tester.tapAt(name.bottomCenter + const Offset(0, 13));
    expect(opened, 2);
  });

  testWidgets('tabs expose the tab role, selection and position', (tester) async {
    final handle = tester.ensureSemantics();
    for (final variant in MeayarTabStyle.values) {
      await tester.pumpWidget(_app(MeayarTabs.items(
        variant: variant,
        selectedIndex: 0,
        onTabSelected: (_) {},
        items: const [
          MeayarTab('بانتظاري', count: 3, icon: MeayarIcons.clock),
          MeayarTab('طلباتي', count: 0),
        ],
      )));
      await tester.pumpAndSettle();
      final first = _data(tester, 'بانتظاري');
      final second = _data(tester, 'طلباتي');
      expect(first.role, SemanticsRole.tab, reason: variant.name);
      expect(first.flagsCollection.isSelected.toBoolOrNull(), isTrue, reason: variant.name);
      expect(second.flagsCollection.isSelected.toBoolOrNull(), isFalse, reason: variant.name);
      expect(first.flagsCollection.isButton, isFalse, reason: variant.name);
      expect(first.hasAction(SemanticsAction.tap), isTrue, reason: variant.name);
      expect(first.label, 'بانتظاري\n3\nTab 1 of 2', reason: variant.name);
      expect(second.label, 'طلباتي\n0\nTab 2 of 2', reason: variant.name);
    }
    handle.dispose();
  });

  testWidgets('tab counts follow the numbering system', (tester) async {
    await tester.pumpWidget(_app(MeayarTabs.items(
      items: const [MeayarTab('الوارد', count: 12)],
      selectedIndex: 0,
      onTabSelected: (_) {},
      numberingSystem: MeayarNumberingSystem.arabicIndic,
    )));
    expect(find.text('١٢'), findsOneWidget);
  });

  testWidgets('tabs with counts that do not fit scroll instead of overflowing', (tester) async {
    await tester.pumpWidget(_app(MeayarTabs.items(
      items: List.generate(5, (i) => MeayarTab('المقابلات', count: 1200 + i, icon: MeayarIcons.clock)),
      selectedIndex: 0,
      onTabSelected: (_) {},
    )));
    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  for (final direction in TextDirection.values) {
    testWidgets('arrow keys move and select, mirrored (${direction.name})', (tester) async {
      // Enough tabs to scroll.
      final labels = List.generate(8, (i) => 'المقابلات$i');
      await tester.pumpWidget(_app(_Tabs(labels), direction: direction));
      final state = tester.state<_TabsState>(find.byType(_Tabs));
      final forward = direction == TextDirection.rtl
          ? LogicalKeyboardKey.arrowLeft
          : LogicalKeyboardKey.arrowRight;
      final back = direction == TextDirection.rtl
          ? LogicalKeyboardKey.arrowRight
          : LogicalKeyboardKey.arrowLeft;

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      // Alt+arrow is left to the platform.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(forward);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pumpAndSettle();
      expect(state.selected, 0);
      await tester.sendKeyEvent(forward);
      await tester.pumpAndSettle();
      expect(state.selected, 1);

      // Back past the first tab to the last, then on through the whole row:
      // each selected tab is scrolled into view.
      for (final (key, expected) in [
        (back, 0),
        (back, 7),
        (back, 6),
        (forward, 7),
        (forward, 0),
        for (var i = 1; i < 8; i++) (forward, i),
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(state.selected, expected);
        final rect = tester.getRect(find.text(labels[expected]));
        expect(rect.left, greaterThanOrEqualTo(199.0), reason: '$expected');
        expect(rect.right, lessThanOrEqualTo(601.0), reason: '$expected');
      }
    });
  }
}
