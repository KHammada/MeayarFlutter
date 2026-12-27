import 'dart:ui' show SemanticsRole;
import 'package:flutter/rendering.dart' show RenderParagraph, SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meayar_flutter/meayar.dart';

Widget app(Widget child, {VisualDensity density = VisualDensity.standard, double? width}) {
  return MeayarTheme(
    data: MeayarThemeData.light,
    child: MaterialApp(
      theme: ThemeData(visualDensity: density),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: width == null ? child : SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  );
}

final name = MeayarColumn<String>(title: 'الاسم', cellBuilder: Text.new);

List<String> rows(int n) => [for (var i = 0; i < n; i++) 'صف $i'];

Iterable<SemanticsNode> nodes(SemanticsNode node) sync* {
  yield node;
  final children = <SemanticsNode>[];
  node.visitChildren((child) {
    children.add(child);
    return true;
  });
  for (final child in children) {
    yield* nodes(child);
  }
}

Future<void> tab(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tap, Enter and Space activate the focused row', (tester) async {
    final opened = <String>[];
    await tester.pumpWidget(app(MeayarTable<String>(columns: [name], items: rows(3), onRowTap: opened.add)));

    await tester.tap(find.text('صف 2'));
    await tab(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tab(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();

    expect(opened, ['صف 2', 'صف 0', 'صف 1']);
  });

  testWidgets('keyboard reaches rows that were not built yet in a lazy table', (tester) async {
    final opened = <String>[];
    await tester.pumpWidget(app(MeayarTable<String>(
      columns: [name], items: rows(100), maxHeight: 200, onRowTap: opened.add)));
    for (var i = 0; i < 31; i++) {
      await tab(tester);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(opened, ['صف 30']);
  });

  testWidgets('a button inside a tappable row does not open the row', (tester) async {
    final events = <String>[];
    await tester.pumpWidget(app(MeayarTable<String>(
      items: const ['أ'],
      onRowTap: (_) => events.add('row'),
      columns: [
        MeayarColumn(
          title: 'إجراء',
          cellBuilder: (_) => TextButton(onPressed: () => events.add('button'), child: const Text('أنجزت')),
        ),
      ],
    )));
    await tester.tap(find.text('أنجزت'));
    expect(events, ['button']);
  });

  testWidgets('tappable rows are 48 high, 40 when compact', (tester) async {
    for (final (density, height) in [(VisualDensity.standard, 48.0), (VisualDensity.compact, 40.0)]) {
      await tester.pumpWidget(app(
        MeayarTable<String>(columns: [name], items: const ['أ'], onRowTap: (_) {}),
        density: density,
      ));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(InkWell)).height, height);
    }
  });

  testWidgets('density follows the theme and the density parameter wins', (tester) async {
    Future<double> rowStep(VisualDensity theme, VisualDensity? own) async {
      await tester.pumpWidget(app(
        MeayarTable<String>(columns: [name], items: rows(2), density: own),
        density: theme,
      ));
      await tester.pumpAndSettle();
      return tester.getTopLeft(find.text('صف 1')).dy - tester.getTopLeft(find.text('صف 0')).dy;
    }

    final standard = await rowStep(VisualDensity.standard, null);
    expect(standard - await rowStep(VisualDensity.compact, null), 8);
    expect(standard - await rowStep(VisualDensity.standard, VisualDensity.compact), 8);
  });

  testWidgets('a table has table, row and cell roles with cells under their column title', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app(MeayarTable<String>(
      columns: [name, MeayarColumn(title: 'المبلغ', numeric: true, cellBuilder: (_) => const Text('500'), total: const Text('1000'))],
      items: const ['أحمد', 'سعاد'],
      onRowTap: (_) {},
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final table = nodes(tester.getSemantics(find.byType(Scaffold))).singleWhere((n) => n.role == SemanticsRole.table);
    final cells = <List<String>>[];
    for (final row in nodes(table).where((n) => n.role == SemanticsRole.row)) {
      cells.add([
        for (final n in nodes(row))
          if (n.role == SemanticsRole.cell || n.role == SemanticsRole.columnHeader) n.label,
      ]);
    }
    expect(cells, [
      ['الاسم', 'المبلغ'],
      ['الاسم\nأحمد', 'المبلغ\n500'],
      ['الاسم\nسعاد', 'المبلغ\n500'],
      // The name column has no total.
      ['', 'المبلغ\n1000'],
    ]);
    semantics.dispose();
  });

  testWidgets('a lazy table has table, row and cell roles, also after scrolling', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app(MeayarTable<String>(
      columns: [MeayarColumn(title: 'الاسم', cellBuilder: Text.new, total: const Text('30'))],
      items: rows(30),
      maxHeight: 200,
      onRowTap: (_) {},
      footer: const Text('تحميل المزيد'),
    )));
    await tester.pumpAndSettle();

    /// Cell labels per row, for each table.
    List<List<List<String>>> tables() => [
          for (final table
              in nodes(tester.getSemantics(find.byType(Scaffold))).where((n) => n.role == SemanticsRole.table))
            [
              for (final row in nodes(table).where((n) => n.role == SemanticsRole.row))
                [
                  for (final n in nodes(row))
                    if (n.role == SemanticsRole.cell || n.role == SemanticsRole.columnHeader) n.label,
                ],
            ],
        ];

    expect(tester.takeException(), isNull);
    var found = tables();
    expect(found, hasLength(2));
    expect(found[0].take(3), [
      ['الاسم'],
      ['الاسم\nصف 0'],
      ['الاسم\nصف 1'],
    ]);
    expect(found[1], [
      ['الاسم\n30'],
    ]);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    found = tables();
    expect(found[0].first, ['الاسم']);
    expect(found[0].last, ['الاسم\nصف 29']);
    final headerNode = nodes(tester.getSemantics(find.byType(Scaffold)))
        .singleWhere((n) => n.role == SemanticsRole.columnHeader);
    expect(headerNode.flagsCollection.isHidden, isFalse);
    semantics.dispose();
  });

  testWidgets('under the sticky header, focus stays visible and the header stays pressable', (tester) async {
    final opened = <String>[];
    var sorts = 0;
    await tester.pumpWidget(app(MeayarTable<String>(
      columns: [MeayarColumn(title: 'الاسم', sortable: true, cellBuilder: Text.new)],
      items: rows(100),
      maxHeight: 240,
      onRowTap: opened.add,
      onSort: (_, _) => sorts++,
    )));
    for (var i = 0; i < 21; i++) {
      await tab(tester);
    }
    for (var i = 0; i < 8; i++) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tab(tester);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(opened, ['صف 11']);
    final headerBottom = tester.getBottomLeft(find.text('الاسم')).dy;
    expect(tester.getTopLeft(find.text('صف 11')).dy, greaterThan(headerBottom));

    await tester.tap(find.text('الاسم'));
    expect(sorts, 1);
    expect(opened, ['صف 11']);
  });

  testWidgets('onEndReached fires once per item count while scrolling near the end', (tester) async {
    var calls = 0;
    var items = rows(30);
    late StateSetter update;
    await tester.pumpWidget(app(StatefulBuilder(builder: (context, setState) {
      update = setState;
      return MeayarTable<String>(columns: [name], items: items, maxHeight: 300, onEndReached: () => calls++);
    })));
    await tester.pumpAndSettle();
    expect(calls, 0);

    Future<void> drag(double dy) async {
      await tester.drag(find.byType(CustomScrollView), Offset(0, dy));
      await tester.pumpAndSettle();
    }

    await drag(-5000);
    expect(calls, 1);
    // A failed load leaves the count unchanged: no retry storm.
    await drag(300);
    await drag(-5000);
    update(() {});
    await tester.pumpAndSettle();
    expect(calls, 1);

    update(() => items = rows(60));
    await tester.pumpAndSettle();
    expect(calls, 1);
    await drag(-5000);
    expect(calls, 2);

    // A refresh goes back to the first page, which must load more again.
    update(() => items = rows(30));
    await tester.pumpAndSettle();
    await drag(300);
    await drag(-5000);
    expect(calls, 3);
  });

  testWidgets('onEndReached keeps loading until the rows fill the table', (tester) async {
    var items = rows(2);
    final loads = <int>[];
    await tester.pumpWidget(app(StatefulBuilder(builder: (context, setState) {
      return MeayarTable<String>(
        columns: [name],
        items: items,
        maxHeight: 600,
        onEndReached: () {
          loads.add(items.length);
          if (items.length < 30) setState(() => items = rows(items.length + 7));
        },
      );
    })));
    await tester.pumpAndSettle();
    // 44 px rows under a 40 px header: the box fills after 23 rows.
    expect(loads, [2, 9, 16]);
  });

  testWidgets('footer and totals stay visible under the scrolling rows', (tester) async {
    var more = 0;
    await tester.pumpWidget(app(SizedBox(
      height: 320,
      child: MeayarTable<String>(
        columns: [MeayarColumn(title: 'الاسم', cellBuilder: Text.new, total: const Text('المجموع'))],
        items: rows(50),
        isLazy: true,
        footer: TextButton(onPressed: () => more++, child: const Text('تحميل المزيد')),
      ),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final header = tester.getTopLeft(find.text('الاسم'));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('الاسم')), header);
    expect(tester.getBottomLeft(find.text('المجموع')).dy, lessThan(320));
    await tester.tap(find.text('تحميل المزيد'));
    expect(more, 1);
    expect(tester.getBottomLeft(find.byType(TextButton)).dy, lessThanOrEqualTo(320));
  });

  testWidgets('an empty table still shows its footer', (tester) async {
    await tester.pumpWidget(app(MeayarTable<String>(columns: [name], items: const [], footer: const Text('جارٍ البحث'))));
    expect(find.text('لا توجد بيانات متاحة'), findsOneWidget);
    expect(find.text('جارٍ البحث'), findsOneWidget);
  });

  testWidgets('flex shares the free width and minWidth is kept', (tester) async {
    Future<List<double>> widths(double table) async {
      await tester.pumpWidget(app(
        MeayarTable<String>(
          items: const ['x'],
          columns: [
            MeayarColumn(title: 'a', flex: 3, cellBuilder: (_) => const SizedBox(width: double.infinity, height: 10, key: Key('a'))),
            MeayarColumn(title: 'b', minWidth: 120, cellBuilder: (_) => const SizedBox(width: double.infinity, height: 10, key: Key('b'))),
          ],
        ),
        width: table,
      ));
      return [for (final k in ['a', 'b']) tester.getSize(find.ancestor(of: find.byKey(Key(k)), matching: find.byType(Align)).first).width];
    }

    // 2 px border and 32 px padding off the table width.
    expect(await widths(634), [450, 150]);
    expect(await widths(394), [240, 120]);
    // Too narrow: both at their minimum, scrolling.
    expect(await widths(150), [80, 120]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('numeric columns align to the end, left in RTL', (tester) async {
    await tester.pumpWidget(app(MeayarTable<String>(
      items: const ['500'],
      columns: [MeayarColumn(title: 'المبلغ المصروف', numeric: true, width: 200, cellBuilder: Text.new)],
    ), width: 234));
    expect(tester.getTopLeft(find.text('500')).dx, tester.getTopLeft(find.text('المبلغ المصروف')).dx);
    final table = tester.getRect(find.byType(MeayarTable<String>));
    expect(tester.getTopLeft(find.text('500')).dx, table.left + 17);
  });

  testWidgets('rowStyle, cellStyle and headerStyle reach the text', (tester) async {
    await tester.pumpWidget(app(MeayarTable<String>(
      columns: [name],
      items: const ['ملغى', 'قائم'],
      headerStyle: const TextStyle(fontSize: 14),
      cellStyle: const TextStyle(fontSize: 15),
      rowStyle: (item) => item == 'ملغى' ? const TextStyle(decoration: TextDecoration.lineThrough) : null,
    )));
    TextStyle style(String text) => tester
        .renderObject<RenderParagraph>(find.descendant(of: find.text(text), matching: find.byType(RichText)))
        .text
        .style!;
    expect(style('الاسم').fontSize, 14);
    expect(style('ملغى').fontSize, 15);
    expect(style('ملغى').decoration, TextDecoration.lineThrough);
    expect(style('قائم').decoration, isNot(TextDecoration.lineThrough));
  });

  testWidgets('a sortable header sorts ascending first, then flips; others are inert', (tester) async {
    final semantics = tester.ensureSemantics();
    final calls = <(int, bool)>[];
    int? column;
    var ascending = true;
    await tester.pumpWidget(app(StatefulBuilder(builder: (context, setState) {
      return MeayarTable<String>(
        columns: [
          MeayarColumn(title: 'إجراء', cellBuilder: Text.new),
          MeayarColumn(title: 'التاريخ', sortable: true, cellBuilder: Text.new),
        ],
        items: const ['أ'],
        sortColumn: column,
        sortAscending: ascending,
        onSort: (i, up) {
          calls.add((i, up));
          setState(() {
            column = i;
            ascending = up;
          });
        },
      );
    })));

    await tester.tap(find.text('إجراء'));
    await tester.tap(find.text('التاريخ'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
    expect(tester.getSemantics(find.text('التاريخ')).value, 'مرتّب تصاعديًّا');

    await tab(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls, [(1, true), (1, false)]);
    expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
    expect(tester.getSize(find.byType(InkWell)).height, 48);
    semantics.dispose();
  });

  testWidgets('a phone-width table with every option does not overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(SizedBox(
      height: 400,
      child: MeayarTable<String>(
        columns: [
          for (var i = 0; i < 5; i++)
            MeayarColumn(title: 'عنوان العمود الطويل', sortable: true, cellBuilder: Text.new, total: const Text('1,500,000')),
        ],
        items: rows(20),
        onSort: (_, _) {},
        sortColumn: 0,
        onRowTap: (_) {},
        onEndReached: () {},
        footer: const Center(child: Text('تحميل المزيد')),
      ),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final footer = tester.getRect(find.text('تحميل المزيد'));
    expect(footer.left, greaterThanOrEqualTo(0));
    expect(footer.right, lessThanOrEqualTo(320));
  });
}
