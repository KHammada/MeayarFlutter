import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meayar_flutter/meayar.dart';

Widget _app(Widget child, {TextDirection direction = TextDirection.rtl}) => MaterialApp(
      theme: MeayarTheme.createThemeData(meayarData: MeayarThemeData.light),
      home: Directionality(textDirection: direction, child: Scaffold(body: child)),
    );

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

const _file = MeayarFileItem(id: '1', name: 'تقرير.pdf', sizeString: '2 MB');

void main() {
  group('file upload', () {
    testWidgets('disabled ignores taps and keyboard, including actions and remove', (tester) async {
      var calls = 0;
      await tester.pumpWidget(_app(MeayarFileUpload(
        enabled: false,
        onSelectFiles: () => calls++,
        onRemoveFile: (_) => calls++,
        files: const [_file],
        actions: [TextButton(onPressed: () => calls++, child: const Text('الكاميرا'))],
      )));

      await tester.tap(find.byIcon(MeayarIcons.upload));
      await tester.tap(find.text('الكاميرا'), warnIfMissed: false);
      await tester.tap(find.byIcon(MeayarIcons.close), warnIfMissed: false);
      for (var i = 0; i < 4; i++) {
        await _key(tester, LogicalKeyboardKey.tab);
        await _key(tester, LogicalKeyboardKey.enter);
        await _key(tester, LogicalKeyboardKey.space);
      }
      expect(calls, 0);
    });

    testWidgets('validator shows its message, clears once a file arrives, onSaved gets files', (tester) async {
      final form = GlobalKey<FormState>();
      final files = <MeayarFileItem>[];
      List<MeayarFileItem>? saved;
      late StateSetter rebuild;
      await tester.pumpWidget(_app(Form(
        key: form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: StatefulBuilder(builder: (context, setState) {
          rebuild = setState;
          return MeayarFileUpload(
            onSelectFiles: () {},
            files: files,
            validator: (value) => value!.isEmpty ? 'أرفق ملفًا' : null,
            onSaved: (value) => saved = value,
          );
        }),
      )));

      expect(find.text('أرفق ملفًا'), findsNothing);
      expect(form.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('أرفق ملفًا'), findsOneWidget);

      // Same list instance, mutated in place.
      rebuild(() => files.add(_file));
      await tester.pumpAndSettle();
      expect(find.text('أرفق ملفًا'), findsNothing);
      form.currentState!.save();
      expect(saved, [_file]);

      rebuild(files.clear);
      await tester.pumpAndSettle();
      expect(find.text('أرفق ملفًا'), findsOneWidget);
    });

    testWidgets('file name direction follows its script', (tester) async {
      await tester.pumpWidget(_app(Column(children: [
        for (final name in ['تقرير 2024.pdf', '2024.pdf'])
          MeayarAttachedFileRow(
            file: MeayarFileItem(id: name, name: name, sizeString: '1 MB'),
            onRemove: () {},
          ),
      ])));
      expect(tester.widget<Text>(find.text('تقرير 2024.pdf')).textDirection, TextDirection.rtl);
      expect(tester.widget<Text>(find.text('2024.pdf')).textDirection, TextDirection.ltr);
    });
  });

  group('tree', () {
    const children = {
      'الاتحاد': ['المكاتب', 'الهيئات'],
      'المكاتب': ['التنظيم'],
    };

    Widget tree({TextDirection direction = TextDirection.rtl, ValueChanged<String>? onTap}) => _app(
          MeayarTree<String>(
            roots: const ['الاتحاد'],
            childrenOf: (node) => children[node] ?? const [],
            builder: (_, node) => Text(node),
            onNodeTap: onTap,
          ),
          direction: direction,
        );

    for (final (direction, forward, back) in [
      (TextDirection.rtl, LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight),
      (TextDirection.ltr, LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.arrowLeft),
    ]) {
      testWidgets('arrows follow the $direction reading direction', (tester) async {
        final tapped = <String>[];
        await tester.pumpWidget(tree(direction: direction, onTap: tapped.add));
        await _key(tester, LogicalKeyboardKey.tab);

        await _key(tester, back); // closed root: nothing happens
        expect(find.text('المكاتب'), findsNothing);
        await _key(tester, forward); // opens
        expect(find.text('المكاتب'), findsOneWidget);
        await _key(tester, forward); // enters
        await _key(tester, LogicalKeyboardKey.enter);
        await _key(tester, LogicalKeyboardKey.arrowDown);
        await _key(tester, LogicalKeyboardKey.enter);
        await _key(tester, back); // leaf-like closed node: to parent
        await _key(tester, LogicalKeyboardKey.enter);
        expect(tapped, ['المكاتب', 'الهيئات', 'الاتحاد']);
        await _key(tester, back); // closes
        expect(find.text('المكاتب'), findsNothing);
      });
    }

    testWidgets('tapping a row or its chevron opens it', (tester) async {
      await tester.pumpWidget(tree());
      await tester.tap(find.text('الاتحاد'));
      await tester.pumpAndSettle();
      expect(find.text('المكاتب'), findsOneWidget);
      await tester.tap(find.byIcon(MeayarIcons.chevronDown));
      await tester.pumpAndSettle();
      expect(find.text('المكاتب'), findsNothing);
    });

    testWidgets('End and Home reach rows that are not built yet', (tester) async {
      final tapped = <int>[];
      await tester.pumpWidget(_app(MeayarTree<int>(
        roots: List.generate(500, (i) => i),
        childrenOf: (_) => const [],
        builder: (_, node) => Text('وحدة $node'),
        onNodeTap: tapped.add,
      )));
      expect(find.text('وحدة 499'), findsNothing);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.end);
      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.home);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(tapped, [499, 0]);
    });

    testWidgets('arrow up keeps the focused row in view past the top', (tester) async {
      final tapped = <int>[];
      await tester.pumpWidget(_app(MeayarTree<int>(
        roots: List.generate(500, (i) => i),
        childrenOf: (_) => const [],
        builder: (_, node) => Text('وحدة $node'),
        onNodeTap: tapped.add,
      )));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.end);
      for (var i = 0; i < 30; i++) {
        await _key(tester, LogicalKeyboardKey.arrowUp);
      }
      await _key(tester, LogicalKeyboardKey.enter);
      expect(tapped, [469]);
      expect(find.text('وحدة 469').hitTestable(), findsOneWidget);
    });

    testWidgets('back arrow reaches a parent far above', (tester) async {
      final tapped = <int>[];
      await tester.pumpWidget(_app(MeayarTree<int>(
        roots: const [0, 1],
        childrenOf: (node) => node == 1 ? List.generate(100, (i) => 100 + i) : const [],
        initiallyExpanded: const {1},
        builder: (_, node) => Text('وحدة $node'),
        onNodeTap: tapped.add,
      )));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.end);
      await _key(tester, LogicalKeyboardKey.arrowRight); // RTL back
      await _key(tester, LogicalKeyboardKey.enter);
      expect(tapped, [1]);
      expect(find.text('وحدة 1').hitTestable(), findsOneWidget);
    });
  });
}
