// Failures found by reviewing the merged branch.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meayar_flutter/meayar_flutter.dart';

Future<void> pump(WidgetTester tester, Widget Function(StateSetter) build, {MeayarThemeData? data}) =>
    tester.pumpWidget(MaterialApp(
      theme: MeayarTheme.createThemeData(meayarData: data),
      home: Scaffold(body: StatefulBuilder(builder: (context, setState) => build(setState))),
    ));

MeayarTable<int> table(List<int> items, VoidCallback? onEndReached) => MeayarTable<int>(
      columns: [MeayarColumn<int>(title: 'n', cellBuilder: (n) => Text('row $n'))],
      items: items,
      onEndReached: onEndReached,
    );

void main() {
  testWidgets('a paged table keeps its own scroll while onEndReached is null', (tester) async {
    final items = List.generate(40, (i) => i);
    var loading = false;
    late StateSetter update;
    await pump(tester, (setState) {
      update = setState;
      return SizedBox(height: 300, child: table(items, loading ? null : () {}));
    });
    update(() => loading = true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.text('row 1'), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.text('row 39'), findsOneWidget);
  });

  testWidgets('onEndReached keeps firing while loaded pages do not fill the table', (tester) async {
    var items = [0];
    var calls = 0;
    await pump(tester, (setState) => SizedBox(
          height: 600,
          child: table(items, () {
            calls++;
            if (calls < 3) setState(() => items = [...items, calls]);
          }),
        ));
    await tester.pumpAndSettle();
    expect(calls, 3);
  });

  testWidgets('a number field takes a late value inside a Form and reset returns to it', (tester) async {
    final form = GlobalKey<FormState>();
    num? value;
    late StateSetter update;
    await pump(tester, (setState) {
      update = setState;
      return Form(key: form, child: MeayarNumberField(value: value, onChanged: (v) => setState(() => value = v)));
    });
    update(() => value = 8);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('8'), findsOneWidget);
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(value, 8);
    expect(find.text('8'), findsOneWidget);
  });

  testWidgets('stepping from between two steps lands on the nearest one that way', (tester) async {
    num? value = 7.3;
    await pump(tester, (setState) => MeayarNumberField(
          value: value,
          step: 0.5,
          autofocus: true,
          onChanged: (v) => setState(() => value = v),
        ));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    expect(value, 7.5);
  });

  testWidgets('a required scale drops its error on the tap that answers it', (tester) async {
    int? picked;
    await pump(tester, (setState) => Form(
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: MeayarScaleInput(
            value: picked,
            max: 5,
            onChanged: (v) => setState(() => picked = v),
            validator: (v) => v == null ? 'required' : null,
          ),
        ));
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    expect(picked, 3);
    expect(find.text('required'), findsNothing);
  });

  testWidgets('a disabled required upload does not block the form', (tester) async {
    final form = GlobalKey<FormState>();
    await pump(tester, (_) => Form(
          key: form,
          child: MeayarFileUpload(
            enabled: false,
            files: const [],
            onSelectFiles: () {},
            validator: (files) => files!.isEmpty ? 'attach' : null,
          ),
        ));
    expect(form.currentState!.validate(), isTrue);
  });

  testWidgets('Tab still enters a tree whose last row scrolled away', (tester) async {
    await pump(tester, (_) => Column(children: [
          TextButton(autofocus: true, onPressed: () {}, child: const Text('before')),
          SizedBox(
            height: 200,
            child: MeayarTree<int>(
              roots: List.generate(60, (i) => i),
              childrenOf: (_) => const [],
              builder: (context, n) => Text('node $n'),
            ),
          ),
          TextButton(onPressed: () {}, child: const Text('after')),
        ]));
    await tester.pumpAndSettle();
    bool focused(String label) {
      final context = FocusManager.instance.primaryFocus!.context!;
      return find.descendant(of: find.byElementPredicate((e) => e == context), matching: find.text(label))
          .evaluate()
          .isNotEmpty;
    }

    await tester.drag(find.text('node 1'), const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focused('node 0'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focused('after'), isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(focused('node 0'), isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(focused('before'), isTrue);
  });

  testWidgets('a lighter custom brand toast uses a readable action instead of gold', (tester) async {
    Future<Color?> actionColor(MeayarColors colors) async {
      await pump(
        tester,
        (_) => const MeayarSnackbarWidget(message: 'm', actionLabel: 'a', style: MeayarSnackbarStyle.brand),
        data: MeayarThemeData(colors: colors),
      );
      await tester.pumpAndSettle();
      return tester.widget<Text>(find.text('a')).style!.color;
    }

    expect(await actionColor(MeayarColors.light), const Color(0xFFC6B893));
    expect(await actionColor(MeayarColors.dark.withBrand(const Color(0xFF3B877B))), const Color(0xFFFFFFFF));
  });
}
