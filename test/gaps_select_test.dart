import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meayar_flutter/meayar.dart';

typedef Page = MeayarSearchPage<String>;

class _Arabic extends LocalizationsDelegate<MeayarLocalizations> {
  const _Arabic();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MeayarLocalizations> load(Locale locale) => SynchronousFuture(MeayarLocalizations.arabic);

  @override
  bool shouldReload(_Arabic old) => false;
}

const people = ['أحمد', 'أمل', 'باسل', 'بشرى', 'تامر'];

/// Two results per page; the cursor is the offset of the next one.
Future<Page> search(String query, String? cursor) async {
  final found = [for (final person in people) if (person.contains(query)) person];
  final from = int.parse(cursor ?? '0');
  return Page(
    found.skip(from).take(2).toList(),
    nextCursor: from + 2 < found.length ? '${from + 2}' : null,
  );
}

Future<void> pump(WidgetTester tester, Widget child, {Size size = const Size(1280, 800)}) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(MaterialApp(
    theme: MeayarTheme.createThemeData(),
    localizationsDelegates: const [_Arabic(), DefaultMaterialLocalizations.delegate],
    builder: (context, app) => Directionality(textDirection: TextDirection.rtl, child: app!),
    home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
  ));
}

/// Owns the selection the way an app would.
Widget single({
  MeayarSearchCallback<String> find = search,
  GlobalKey<FormState>? form,
  FormFieldValidator<String>? validator,
  FormFieldSetter<String>? onSaved,
  List<String>? log,
  bool enabled = true,
}) {
  String? person;
  return Form(
    key: form,
    child: StatefulBuilder(
      builder: (context, setState) => MeayarSearchSelect<String>(
        label: 'المسؤول',
        enabled: enabled,
        search: find,
        itemLabel: (p) => p,
        selectedItem: person,
        validator: validator,
        onSaved: onSaved,
        onSelected: (p) {
          log?.add(p);
          setState(() => person = p);
        },
      ),
    ),
  );
}

Widget multi({
  MeayarSearchCallback<String> find = search,
  GlobalKey<FormState>? form,
  List<List<String>>? log,
  FormFieldSetter<List<String>>? onSaved,
  AutovalidateMode? autovalidateMode,
}) {
  var chosen = <String>[];
  return Form(
    key: form,
    autovalidateMode: autovalidateMode,
    child: StatefulBuilder(
      builder: (context, setState) => MeayarSearchSelect<String>.multiple(
        label: 'المدعوون',
        search: find,
        itemLabel: (p) => p,
        selectedItems: chosen,
        validator: (all) => all!.isEmpty ? 'اختر مدعواً' : null,
        onSaved: onSaved,
        onSelectionChanged: (all) {
          log?.add(all);
          setState(() => chosen = all);
        },
      ),
    ),
  );
}

final field = find.byType(MeayarSearchSelect<String>);
final searchBox = find.byType(EditableText);
Finder chip(String name) => find.widgetWithText(MeayarTag, name);
Finder row(String name) => find.descendant(of: find.byType(ListView), matching: find.text(name));
String get done => MeayarLocalizations.arabic.doneLabel;

Future<void> open(WidgetTester tester) async {
  await tester.tap(find.byIcon(MeayarIcons.search).first);
  await tester.pumpAndSettle();
}

Future<void> type(WidgetTester tester, String text) async {
  await tester.enterText(searchBox, text);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// Text of the focused control, to assert where the keyboard is.
Finder focused(String text) => find.descendant(
      of: find.byElementPredicate((e) => e == FocusManager.instance.primaryFocus?.context),
      matching: find.text(text),
    );

void main() {
  testWidgets('a slow older query never overwrites newer results', (tester) async {
    final answers = <String, Completer<Page>>{};
    await pump(tester, single(find: (q, c) => (answers[q] = Completer<Page>()).future));
    await tester.tap(find.byIcon(MeayarIcons.search));
    await tester.pump(const Duration(seconds: 1));

    await tester.enterText(searchBox, 'أ');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(searchBox, 'أم');
    await tester.pump(const Duration(milliseconds: 300));

    answers['أم']!.complete(const Page(['أمل']));
    await tester.pumpAndSettle();
    answers['أ']!.complete(const Page(['أحمد']));
    answers['']!.completeError('late failure');
    await tester.pumpAndSettle();

    expect(row('أمل'), findsOneWidget);
    expect(find.text('أحمد'), findsNothing);
    expect(find.text(MeayarLocalizations.arabic.searchError), findsNothing);
  });

  testWidgets('an answer arriving during the debounce of a newer query is dropped', (tester) async {
    final answers = <String, Completer<Page>>{};
    await pump(tester, single(find: (q, c) => (answers[q] = Completer<Page>()).future));
    await tester.tap(find.byIcon(MeayarIcons.search));
    await tester.pump(const Duration(seconds: 1));

    await tester.enterText(searchBox, 'أم');
    answers['']!.complete(const Page(['تامر']));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('تامر'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    answers['أم']!.complete(const Page(['أمل']));
    await tester.pumpAndSettle();
    expect(row('أمل'), findsOneWidget);
  });

  testWidgets('typing is debounced into one search', (tester) async {
    final queries = <String>[];
    await pump(tester, single(find: (q, c) {
      queries.add(q);
      return search(q, c);
    }));
    await open(tester);

    for (final text in ['ب', 'با', 'باس']) {
      await tester.enterText(searchBox, text);
      await tester.pump(const Duration(milliseconds: 299));
    }
    expect(queries, ['']);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(queries, ['', 'باس']);
    await tester.enterText(searchBox, 'باس ');
    await tester.pump(const Duration(seconds: 1));
    expect(queries, ['', 'باس']);
  });

  testWidgets('Enter in the search box searches at once and keeps the focus', (tester) async {
    final queries = <String>[];
    await pump(tester, single(find: (q, c) {
      queries.add(q);
      return search(q, c);
    }));
    await open(tester);
    await tester.enterText(searchBox, 'تا');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(queries, ['', 'تا']);
    expect(row('تامر'), findsOneWidget);
    expect(tester.widget<EditableText>(searchBox).focusNode.hasFocus, isTrue);
  });

  testWidgets('the multiple picker fits a short phone with the keyboard up', (tester) async {
    await pump(tester, multi(), size: const Size(800, 390));
    await open(tester);
    await tester.tap(row('أحمد'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 210);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(done));
    await tester.pumpAndSettle();
    expect(searchBox, findsNothing);
    expect(chip('أحمد'), findsOneWidget);
  });

  testWidgets('load more follows the cursor and ends on the last page', (tester) async {
    final cursors = <String?>[];
    await pump(tester, single(find: (q, c) {
      cursors.add(c);
      return search(q, c);
    }));
    await open(tester);
    expect(row('باسل'), findsNothing);

    await tester.tap(find.text('تحميل المزيد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تحميل المزيد'));
    await tester.pumpAndSettle();

    expect(cursors, [null, '2', '4']);
    for (final person in people) {
      expect(row(person), findsOneWidget);
    }
    expect(find.text('تحميل المزيد'), findsNothing);
  });

  testWidgets('a page still loading for an old query is not appended', (tester) async {
    final more = Completer<Page>();
    await pump(tester, single(find: (q, c) => c == null ? search(q, c) : more.future));
    await open(tester);
    await tester.tap(find.text('تحميل المزيد'));
    await tester.pump();
    await type(tester, 'تا');
    more.complete(const Page(['باسل']));
    await tester.pumpAndSettle();

    expect(row('تامر'), findsOneWidget);
    expect(find.text('باسل'), findsNothing);
  });

  testWidgets('errors show the server message and retry', (tester) async {
    var fail = true;
    await pump(
      tester,
      MeayarSearchSelect<String>(
        search: (q, c) async => fail ? throw 'الخادم متوقف' : await search(q, c),
        searchErrorMessage: (error) => '$error',
        itemLabel: (p) => p,
        selectedItem: null,
        onSelected: (_) {},
      ),
    );
    await open(tester);
    expect(find.text('الخادم متوقف'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('أعد المحاولة'));
    await tester.pumpAndSettle();
    expect(row('أحمد'), findsOneWidget);

    fail = true;
    await tester.tap(find.text('تحميل المزيد'));
    await tester.pumpAndSettle();
    expect(row('أحمد'), findsOneWidget);
    expect(find.text('الخادم متوقف'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('أعد المحاولة'));
    await tester.pumpAndSettle();
    expect(row('بشرى'), findsOneWidget);
    expect(find.text('الخادم متوقف'), findsNothing);
  });

  testWidgets('no results', (tester) async {
    await pump(tester, single());
    await open(tester);
    await type(tester, 'زززز');
    expect(find.text('لا نتائج لهذا البحث'), findsOneWidget);
  });

  testWidgets('multiple keeps selections across searches and removes chips', (tester) async {
    final log = <List<String>>[];
    await pump(tester, multi(log: log));
    await open(tester);
    await type(tester, 'أم');
    await tester.tap(row('أمل'));
    await tester.pumpAndSettle();
    await type(tester, 'تا');
    await tester.tap(row('تامر'));
    await tester.pumpAndSettle();
    expect(log.last, ['أمل', 'تامر']);
    // The picker lists what is already chosen (as the field behind it does), and
    // marks it when found again.
    expect(chip('أمل'), findsNWidgets(2));
    await type(tester, 'أم');
    expect(tester.getSemantics(row('أمل')), isSemantics(hasCheckedState: true, isChecked: true));

    await tester.tap(find.text(done));
    await tester.pumpAndSettle();
    expect(searchBox, findsNothing);
    expect(chip('أمل'), findsOneWidget);
    expect(chip('تامر'), findsOneWidget);

    await tester.tap(chip('أمل'));
    await tester.pumpAndSettle();
    expect(log.last, ['تامر']);
    expect(chip('أمل'), findsNothing);
    expect(searchBox, findsNothing, reason: 'removing a chip does not open the search');
  });

  testWidgets('single picks one and closes; validator and onSaved work in a Form', (tester) async {
    final form = GlobalKey<FormState>();
    final log = <String>[];
    String? saved;
    await pump(
      tester,
      single(form: form, log: log, validator: (p) => p == null ? 'مطلوب' : null, onSaved: (p) => saved = p),
    );
    expect(form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('مطلوب'), findsOneWidget);

    await open(tester);
    await tester.tap(row('أمل'));
    await tester.pumpAndSettle();
    expect(searchBox, findsNothing);
    expect(log, ['أمل']);
    expect(find.text('أمل'), findsOneWidget);
    expect(form.currentState!.validate(), isTrue);
    form.currentState!.save();
    expect(saved, 'أمل');
  });

  testWidgets('multiple revalidates on user interaction and saves the list', (tester) async {
    final form = GlobalKey<FormState>();
    List<String>? saved;
    await pump(
      tester,
      multi(form: form, onSaved: (all) => saved = all, autovalidateMode: AutovalidateMode.onUserInteraction),
    );
    await open(tester);
    await tester.tap(row('أحمد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(done));
    await tester.pumpAndSettle();
    expect(find.text('اختر مدعواً'), findsNothing);
    form.currentState!.save();
    expect(saved, ['أحمد']);

    await tester.tap(chip('أحمد'));
    await tester.pumpAndSettle();
    expect(find.text('اختر مدعواً'), findsOneWidget);
    expect(form.currentState!.validate(), isFalse);
  });

  testWidgets('desktop opens a panel by the field, a phone opens a full page', (tester) async {
    await pump(tester, single());
    await open(tester);
    expect(find.byType(MeayarTopAppBar), findsNothing);
    final box = tester.getRect(field);
    final panel = tester.getRect(find.ancestor(of: searchBox, matching: find.byType(Material)).last);
    expect(panel.top, greaterThan(box.top));
    expect(panel.width, box.width);
    // A click outside closes it.
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(searchBox, findsNothing);

    tester.view.physicalSize = const Size(402, 800);
    await tester.pumpAndSettle();
    await open(tester);
    expect(tester.getSize(find.byType(Scaffold).last), const Size(402, 800));
    expect(find.widgetWithText(MeayarTopAppBar, 'المسؤول'), findsOneWidget);
    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    expect(searchBox, findsNothing);
  });

  testWidgets('a field low in the window opens its panel upwards', (tester) async {
    await pump(tester, Align(alignment: Alignment.bottomCenter, child: single()));
    final box = tester.getRect(find.byIcon(MeayarIcons.search));
    await open(tester);
    final panel = tester.getRect(find.ancestor(of: searchBox, matching: find.byType(Material)).last);
    expect(panel.bottom, lessThan(box.top));
    expect(panel.top, greaterThanOrEqualTo(0));
  });

  for (final size in const [Size(1280, 800), Size(402, 800)]) {
    testWidgets('keyboard only, width ${size.width.toInt()}', (tester) async {
      final log = <String>[];
      await pump(tester, single(log: log), size: size);
      await press(tester, LogicalKeyboardKey.tab);
      await press(tester, LogicalKeyboardKey.enter);
      expect(searchBox, findsOneWidget);
      expect(tester.widget<EditableText>(searchBox).focusNode.hasFocus, isTrue);

      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(focused('أحمد'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(focused('أمل'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(focused('أحمد'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(focused('تحميل المزيد'), findsOneWidget);
      // The new page takes the place of the button, and the focus with it.
      await press(tester, LogicalKeyboardKey.enter);
      expect(focused('باسل'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.enter);
      expect(log, ['باسل']);
      expect(searchBox, findsNothing);

      // Focus is back on the field; Escape leaves the search unchanged.
      await press(tester, LogicalKeyboardKey.enter);
      expect(searchBox, findsOneWidget);
      await press(tester, LogicalKeyboardKey.escape);
      expect(searchBox, findsNothing);
      expect(log, ['باسل']);
    });
  }

  testWidgets('screen reader names', (tester) async {
    await pump(tester, multi());
    await open(tester);
    await tester.tap(row('أمل'));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(row('أحمد')), isSemantics(hasCheckedState: true, isChecked: false, hasTapAction: true));
    await tester.tap(find.text(done));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(chip('أمل')), isSemantics(label: 'أمل\nإزالة', isButton: true, hasTapAction: true));
    expect(
      tester.getSemantics(find.byIcon(MeayarIcons.search)),
      isSemantics(label: 'المدعوون\nاختر من القائمة...', isButton: true, hasTapAction: true),
    );
  });

  testWidgets('disabled does not open', (tester) async {
    await pump(tester, single(enabled: false));
    await open(tester);
    expect(searchBox, findsNothing);
  });
}
