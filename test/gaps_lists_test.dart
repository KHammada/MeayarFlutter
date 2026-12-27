import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meayar_flutter/meayar.dart';

const longTitle = 'ملتقى الطلبة السنوي للتعريف بأعمال الهيئات والمكاتب في جميع الكليات والمعاهد';

Future<void> pump(
  WidgetTester tester,
  Widget child, {
  double textScale = 1.0,
  VisualDensity density = VisualDensity.standard,
}) async {
  tester.view.physicalSize = const Size(402, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: MeayarTheme.createThemeData().copyWith(visualDensity: density),
    builder: (context, app) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
      child: Directionality(textDirection: TextDirection.rtl, child: app!),
    ),
    home: Scaffold(body: Align(alignment: Alignment.topCenter, child: child)),
  ));
}

void main() {
  testWidgets('long Arabic content wraps at 402 wide and 2x text', (tester) async {
    await pump(
      tester,
      textScale: 2.0,
      SingleChildScrollView(
          child: Column(children: [
        MeayarListRow(
          leading: const Icon(MeayarIcons.check),
          title: longTitle,
          subtitle: longTitle,
          meta: const MeayarTag(text: longTitle),
          trailing: const Text('250,000 ليرة سورية'),
          onTap: () {},
        ),
        MeayarSectionHeader(
          title: longTitle,
          count: 128,
          action: MeayarButton(text: 'عرض جميع الملتقيات', onPressed: () {}),
        ),
        MeayarFilterChip(label: longTitle, selected: true, onChanged: (_) {}),
        const MeayarDescriptionList(columns: 2, items: [
          ('المسؤول', Text(longTitle)),
          ('البريد', Text('very.long.address@students-union.example.sy')),
          ('الحالة', MeayarTag(text: 'منتظر')),
        ]),
        MeayarComment(author: longTitle, time: '12 كانون الأول 2026، 10:30', body: longTitle, onAuthorTap: () {}),
      ])),
    );
    expect(tester.takeException(), isNull);
    // The title wraps instead of being clipped or cut to one line.
    expect(tester.getSize(find.text(longTitle).first).height, greaterThan(100));
  });

  testWidgets('list row can size itself to its content, as in a dialog', (tester) async {
    await pump(
      tester,
      const IntrinsicWidth(child: MeayarListRow(title: 'كتاب', trailing: Text('ذيل'))),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('list row is one button; a control in trailing keeps its own tap', (tester) async {
    final handle = tester.ensureSemantics();
    var row = 0;
    var delete = 0;
    await pump(
      tester,
      MeayarListRow(
        title: 'كتاب',
        subtitle: 'منتظر',
        onTap: () => row++,
        trailing: IconButton(tooltip: 'حذف', icon: const Icon(Icons.delete), onPressed: () => delete++),
      ),
    );
    expect(tester.getSemantics(find.text('كتاب')),
        isSemantics(label: 'كتاب\nمنتظر', isButton: true, hasTapAction: true));

    await tester.tap(find.byType(IconButton));
    expect((row, delete), (0, 1));
    await tester.tap(find.text('كتاب'));
    expect((row, delete), (1, 1));
    handle.dispose();
  });

  testWidgets('list row opens with Enter', (tester) async {
    var opened = 0;
    await pump(tester, MeayarListRow(title: 'كتاب', onTap: () => opened++));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(opened, 1);
  });

  testWidgets('list row starts at the right in RTL and follows the theme density', (tester) async {
    const row = MeayarListRow(leading: Icon(Icons.book), title: 'عنوان', subtitle: 'وصف', trailing: Text('ذيل'));
    await pump(tester, row);
    expect(tester.getCenter(find.byIcon(Icons.book)).dx, greaterThan(tester.getCenter(find.text('عنوان')).dx));
    expect(tester.getCenter(find.text('ذيل')).dx, lessThan(tester.getCenter(find.text('عنوان')).dx));
    final standard = tester.getSize(find.byType(MeayarListRow)).height;

    await pump(tester, row, density: VisualDensity.compact);
    await tester.pumpAndSettle();
    expect(standard - tester.getSize(find.byType(MeayarListRow)).height, 8.0);
  });

  testWidgets('section header announces a heading with its count', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, const MeayarSectionHeader(title: 'مهامي', count: 0));
    expect(tester.getSemantics(find.text('مهامي')), isSemantics(label: 'مهامي\n0', isHeader: true));
    await pump(
      tester,
      const MeayarSectionHeader(title: 'مهامي', count: 12, numberingSystem: MeayarNumberingSystem.arabicIndic),
    );
    expect(find.text('١٢'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('filter chip announces and toggles its selected state', (tester) async {
    final handle = tester.ensureSemantics();
    var selected = false;
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => MeayarFilterChip(
          label: 'مقبول',
          selected: selected,
          onChanged: (value) => setState(() => selected = value),
        ),
      ),
    );
    Matcher chip(bool on) => isSemantics(
        label: 'مقبول', isButton: true, hasSelectedState: true, isSelected: on, hasTapAction: true);

    expect(tester.getSemantics(find.text('مقبول')), chip(false));
    // 48px tall target around the 32px chip.
    await tester.tapAt(tester.getCenter(find.text('مقبول')) + const Offset(0, 22));
    await tester.pumpAndSettle();
    expect(selected, isTrue);
    expect(tester.getSemantics(find.text('مقبول')), chip(true));
    await tester.tap(find.text('مقبول'));
    expect(selected, isFalse);
    handle.dispose();
  });

  testWidgets('disabled filter chip offers no action', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, const MeayarFilterChip(label: 'ملغى', selected: true, onChanged: null));
    expect(
      tester.getSemantics(find.text('ملغى')),
      isSemantics(isSelected: true, hasEnabledState: true, isEnabled: false, hasTapAction: false),
    );
    handle.dispose();
  });

  testWidgets('description list fills columns from the right and reads pairs', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      const MeayarDescriptionList(columns: 2, items: [
        ('الاسم', Text('سلمى')),
        ('الكلية', Text('الطب')),
        ('السنة', Text('الثالثة')),
      ]),
    );
    final first = tester.getTopRight(find.text('الاسم'));
    final second = tester.getTopRight(find.text('الكلية'));
    final third = tester.getTopRight(find.text('السنة'));
    expect(second.dy, first.dy);
    expect(second.dx, lessThan(first.dx));
    expect(third.dx, first.dx);
    expect(third.dy, greaterThan(first.dy));
    expect(tester.getSemantics(find.text('سلمى')), isSemantics(label: 'الاسم\nسلمى'));
    handle.dispose();
  });

  testWidgets('comment author is a link only when it can be opened', (tester) async {
    final handle = tester.ensureSemantics();
    var opened = 0;
    await pump(
      tester,
      MeayarComment(author: 'سلمى الأحمد', time: 'أمس', body: 'تمت المراجعة', onAuthorTap: () => opened++),
    );
    expect(tester.getSemantics(find.text('سلمى الأحمد')), isSemantics(isLink: true, hasTapAction: true));
    await tester.tap(find.text('سلمى الأحمد'));
    expect(opened, 1);

    await pump(tester, const MeayarComment(author: 'مدرّب خارجي', time: 'أمس', body: 'تمت المراجعة'));
    await tester.pumpAndSettle();
    expect(find.byType(MeayarLink), findsNothing);
    expect(tester.getSemantics(find.text('تمت المراجعة')),
        isSemantics(label: 'مدرّب خارجي\nأمس\nتمت المراجعة'));
    handle.dispose();
  });

  testWidgets('tag text style enlarges the text and keeps the status colour', (tester) async {
    await pump(tester, const MeayarTag(text: 'مقبول', color: MeayarTagColor.green, textStyle: TextStyle(fontSize: 14)));
    final style = tester.widget<Text>(find.text('مقبول')).style!;
    expect(style.fontSize, 14);
    expect(style.color, const Color(0xFF367311));
  });
}
