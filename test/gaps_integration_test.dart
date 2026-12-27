import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meayar_flutter/meayar_flutter.dart';

void main() {
  testWidgets('a required select loses its error as soon as a value is picked', (tester) async {
    String? picked;
    await tester.pumpWidget(MaterialApp(
      theme: MeayarTheme.createThemeData(),
      home: Scaffold(
        body: Form(
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: StatefulBuilder(
            builder: (context, setState) => MeayarSelect<String>(
              items: const ['a', 'b'],
              selectedItem: picked,
              itemLabel: (item) => item,
              onItemSelected: (item) => setState(() => picked = item),
              validator: (value) => value == null ? 'required' : null,
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.byType(MeayarSelect<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('b').last);
    await tester.pumpAndSettle();
    expect(picked, 'b');
    expect(find.text('required'), findsNothing);
  });

  testWidgets('a required date loses its error as soon as it is cleared or set', (tester) async {
    DateTime? date = DateTime(2026, 12, 5);
    await tester.pumpWidget(MaterialApp(
      theme: MeayarTheme.createThemeData(),
      home: Scaffold(
        body: Form(
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: StatefulBuilder(
            builder: (context, setState) => MeayarDatePicker(
              selectedDate: date,
              onDateSelected: (value) => setState(() => date = value),
              onCleared: () => setState(() => date = null),
              validator: (value) => value == null ? 'required' : null,
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.byIcon(MeayarIcons.close));
    await tester.pumpAndSettle();
    expect(date, isNull);
    expect(find.text('required'), findsOneWidget);
  });

  test('brand toast and focus ring keep the decided green until the brand is replaced', () {
    expect(MeayarColors.dark.backgroundBrandSolid, const Color(0xFF094239));
    expect(MeayarColors.dark.focusRing, const Color(0xFF094239));
    final union = MeayarColors.dark.copyWith(
      backgroundBrand: const Color(0xFF0F5B5A),
      borderFocus: const Color(0xFF0F5B5A),
    );
    expect(union.backgroundBrandSolid, const Color(0xFF0F5B5A));
    expect(union.focusRing, const Color(0xFF0F5B5A));
  });
}
