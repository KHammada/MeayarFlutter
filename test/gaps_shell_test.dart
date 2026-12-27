import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meayar_flutter/meayar.dart';

Widget _app(Widget home, {TextDirection direction = TextDirection.rtl}) => MaterialApp(
      theme: MeayarTheme.createThemeData(),
      builder: (context, child) => Directionality(textDirection: direction, child: child!),
      home: home,
    );

Future<void> _open(WidgetTester tester, Widget Function(BuildContext) open,
    {TextDirection direction = TextDirection.rtl}) async {
  await tester.pumpWidget(_app(
    Scaffold(body: Builder(builder: open)),
    direction: direction,
  ));
  await tester.tap(find.text('افتح'));
  await tester.pumpAndSettle();
}

void main() {
  group('MeayarDialog confirmLoading', () {
    testWidgets('confirm fires once and the dialog stays until the app closes it', (tester) async {
      var confirms = 0;
      var cancels = 0;
      var loading = false;
      late StateSetter setLoading;

      await _open(
        tester,
        (context) => TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => StatefulBuilder(
              builder: (_, setState) {
                setLoading = setState;
                return MeayarDialog(
                  title: 'رفض الكتاب',
                  confirmText: 'ارفض الكتاب',
                  cancelText: 'إلغاء',
                  confirmLoading: loading,
                  content: const TextField(),
                  onCancel: () => cancels++,
                  onConfirm: () {
                    confirms++;
                    setState(() => loading = true);
                  },
                );
              },
            ),
          ),
          child: const Text('افتح'),
        ),
      );
      await tester.enterText(find.byType(TextField), 'ناقص المرفق');

      await tester.tap(find.text('ارفض الكتاب'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(find.byType(CircularProgressIndicator));
      await tester.tap(find.text('إلغاء'));
      await tester.tapAt(const Offset(5, 5)); // Barrier.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.binding.handlePopRoute(); // System back.
      await tester.pump(const Duration(seconds: 1));
      expect(confirms, 1);
      expect(cancels, 0);
      expect(find.text('رفض الكتاب'), findsOneWidget);
      // What the user wrote survives the state change.
      expect(find.text('ناقص المرفق'), findsOneWidget);

      // The server refused: the dialog is dismissible again.
      setLoading(() => loading = false);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('رفض الكتاب'), findsNothing);
    });
  });

  testWidgets('a loading button hugs its spinner unless fullWidth', (tester) async {
    Future<double> width({required bool fullWidth}) async {
      await tester.pumpWidget(_app(Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            child: OverflowBar(children: [
              MeayarButton(text: 'حفظ', loading: true, fullWidth: fullWidth, onPressed: () {}),
            ]),
          ),
        ),
      )));
      return tester.getSize(find.byType(Material).last).width;
    }

    expect(await width(fullWidth: false), 52); // 20 spinner + 2 * 16 padding.
    expect(await width(fullWidth: true), 300);
  });

  testWidgets('the action row does not move when the dialog starts saving', (tester) async {
    Future<(Rect, Rect)> buttons({required bool loading}) async {
      await tester.pumpWidget(_app(Scaffold(
        body: MeayarDialog(
          title: 'رفض الكتاب',
          confirmText: 'ارفض الكتاب',
          cancelText: 'إلغاء',
          confirmLoading: loading,
          onConfirm: () {},
        ),
      )));
      return (
        tester.getRect(find.widgetWithText(MeayarButton, 'إلغاء')),
        tester.getRect(find.widgetWithText(MeayarButton, 'ارفض الكتاب').first),
      );
    }

    final idle = await buttons(loading: false);
    expect(await buttons(loading: true), idle);
    expect(tester.getRect(find.byType(CircularProgressIndicator)).center, idle.$2.center);
  });

  group('MeayarSidebar', () {
    final items = [
      for (var i = 1; i <= 30; i++)
        MeayarDrawerItemData(id: '$i', title: 'قسم $i', icon: MeayarIcons.building),
    ];

    testWidgets('items scroll when taller than the screen; header and footer stay', (tester) async {
      tester.view.physicalSize = const Size(1200, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      String? selected;

      await tester.pumpWidget(_app(Scaffold(
        body: Row(children: [
          MeayarSidebar(
            title: 'الاتحاد',
            items: items.sublist(0, 3),
            sections: [MeayarSidebarSection(title: 'أعمال المكتب', items: items.sublist(3))],
            footer: const Text('تسجيل الخروج'),
            onItemSelected: (item) => selected = item.id,
          ),
          const Expanded(child: SizedBox()),
        ]),
      )));

      // In RTL the first child of the row is on the right.
      expect(tester.getTopRight(find.byType(MeayarSidebar)).dx, 1200);
      expect(find.text('قسم 30'), findsNothing);
      await tester.scrollUntilVisible(find.text('قسم 30'), 300);
      await tester.tap(find.text('قسم 30'));
      expect(selected, '30');
      expect(find.text('الاتحاد').hitTestable(), findsOneWidget);
      expect(find.text('تسجيل الخروج').hitTestable(), findsOneWidget);
    });

    testWidgets('shows only the texts the app gives it', (tester) async {
      await tester.pumpWidget(_app(Scaffold(
        body: MeayarSidebar(
          items: const [
            MeayarDrawerItemData(
                id: 'b', title: 'الكتب', icon: MeayarIcons.building, badge: '99+', isSelected: true),
          ],
          onItemSelected: (_) {},
        ),
      )));

      expect(tester.widgetList<Text>(find.byType(Text)).map((t) => t.data), ['الكتب', '99+']);
      expect(tester.widget<Text>(find.text('99+')).textDirection, TextDirection.ltr);
      expect(
        tester.getSemantics(find.text('الكتب')),
        matchesSemantics(
          label: 'الكتب\n\u202A99+\u202C',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
    });
  });

  testWidgets('MeayarActionBar puts primary at the end and clears the bottom inset', (tester) async {
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.reset);
    var approved = 0;

    await tester.pumpWidget(_app(Scaffold(
      bottomNavigationBar: MeayarActionBar(
        primary: MeayarButton(text: 'وافق', onPressed: () => approved++),
        secondary: MeayarButton(
            text: 'ارفض', variant: MeayarButtonVariant.outlined, onPressed: () {}),
      ),
    )));

    final primary = tester.getRect(find.widgetWithText(MeayarButton, 'وافق'));
    final secondary = tester.getRect(find.widgetWithText(MeayarButton, 'ارفض'));
    expect(primary.center.dx, lessThan(secondary.center.dx));
    expect(primary.width, secondary.width);
    expect(primary.bottom, lessThanOrEqualTo(700 - 34));
    await tester.tap(find.text('وافق'));
    expect(approved, 1);
  });

  group('showMeayarSidePanel', () {
    Widget opener(BuildContext context, {MeayarSidePanelSide side = MeayarSidePanelSide.end}) =>
        Column(children: [
          TextButton(
            onPressed: () => showMeayarSidePanel<void>(
              context,
              Column(children: [
                TextButton(autofocus: true, onPressed: () {}, child: const Text('أول')),
                TextButton(onPressed: () {}, child: const Text('ثان')),
              ]),
              side: side,
            ),
            child: const Text('افتح'),
          ),
          TextButton(onPressed: () {}, child: const Text('خلف اللوحة')),
        ]);

    bool focused(WidgetTester tester, String label) =>
        Focus.of(tester.element(find.text(label))).hasPrimaryFocus;

    testWidgets('keeps focus inside and closes on Escape', (tester) async {
      await _open(tester, opener);
      expect(focused(tester, 'أول'), isTrue);
      for (final label in ['ثان', 'أول', 'ثان']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(focused(tester, label), isTrue, reason: label);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('أول'), findsNothing);
    });

    testWidgets('opens on the edge the side and direction name', (tester) async {
      for (final (direction, side, onLeft) in [
        (TextDirection.rtl, MeayarSidePanelSide.end, true),
        (TextDirection.rtl, MeayarSidePanelSide.start, false),
        (TextDirection.ltr, MeayarSidePanelSide.end, false),
        (TextDirection.ltr, MeayarSidePanelSide.start, true),
      ]) {
        await _open(tester, (context) => opener(context, side: side), direction: direction);
        final center = tester.getCenter(find.text('أول')).dx;
        expect(center < 400, onLeft, reason: '$direction $side');
        // A tap beside the panel closes it.
        await tester.tapAt(Offset(onLeft ? 795 : 5, 300));
        await tester.pumpAndSettle();
        expect(find.text('أول'), findsNothing);
      }
    });
  });
}
