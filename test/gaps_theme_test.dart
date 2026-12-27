import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meayar_flutter/src/core/widgets/meayar_focus_ring.dart';
import 'package:meayar_flutter/src/core/widgets/meayar_tap_target.dart';
import 'package:meayar_flutter/meayar_flutter.dart';

const builtInGreens = [
  Color(0xFF094239),
  Color(0xFF002623),
  Color(0xFF427F77),
  Color(0xFF3B877B),
  Color(0xFF53A99C),
];

Future<void> pump(WidgetTester tester, Widget child, {required MeayarThemeData data}) => tester.pumpWidget(
      MaterialApp(
        theme: MeayarTheme.createThemeData(meayarData: data),
        home: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  for (final base in [MeayarThemeData.light, MeayarThemeData.dark]) {
    final mode = base.isDark ? 'dark' : 'light';
    // Dark needs a light brand, because text on it is near-black.
    final brand = base.isDark ? const Color(0xFFCE93D8) : const Color(0xFF6A1B9A);
    final hover = base.isDark ? const Color(0xFFE1BEE7) : const Color(0xFF4A126C);
    final data = base.copyWith(colors: base.colors.withBrand(brand, hover: hover));
    final foreground = base.isDark ? hover : brand;

    testWidgets('$mode: a custom brand repaints ring, snackbar, link, switcher and button', (tester) async {
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
      addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
      await pump(
        tester,
        Column(mainAxisSize: MainAxisSize.min, children: [
          MeayarButton(text: 'go', onPressed: () {}),
          MeayarLink(label: 'link', onPressed: () {}),
          MeayarLanguageSwitcher(
              value: 'ar', onChanged: (_) {}, variant: MeayarLanguageSwitcherVariant.brand),
          const MeayarSnackbarWidget(message: 'saved', variant: MeayarSnackbarStyle.brand),
        ]),
        data: data,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      Color? fill(Finder of) => tester
          .widget<Material>(find.ancestor(of: of, matching: find.byType(Material)).first)
          .color;
      expect(fill(find.text('go')), brand);
      expect(fill(find.text('العربية', findRichText: true)), brand);
      expect(fill(find.text('saved')), brand);
      expect(tester.widget<Text>(find.text('link')).style!.color, foreground);
      expect(
        find.ancestor(of: find.text('go'), matching: find.byType(MeayarFocusRing)),
        paints
          ..rrect(color: const Color(0xFFFFFFFF))
          ..rrect(color: data.colors.focusRing),
      );
      for (final green in builtInGreens) {
        expect(find.byType(Scaffold), isNot(paints..rrect(color: green)));
      }

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('link')));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.text('link')).style!.color, hover);

      final theme = MeayarTheme.createThemeData(meayarData: data);
      expect(theme.floatingActionButtonTheme.backgroundColor, brand);
      expect(builtInGreens, isNot(contains(theme.colorScheme.inversePrimary)));
    });
  }

  testWidgets('the default snackbar follows the inverse tokens', (tester) async {
    await pump(
      tester,
      const MeayarSnackbarWidget(message: 'm'),
      data: MeayarThemeData.light.copyWith(
          colors: MeayarColors.light.copyWith(backgroundInverse: Colors.purple, textInverse: Colors.pink)),
    );
    expect(tester.widget<Material>(find.ancestor(of: find.text('m'), matching: find.byType(Material)).first).color,
        Colors.purple);
    expect(tester.widget<Text>(find.text('m')).style!.color, Colors.pink);
  });

  test('withBrand with the built-in shades reproduces the built-in themes', () {
    expect(
      MeayarColors.light.withBrand(const Color(0xFF094239),
          hover: const Color(0xFF002623), subtle: const Color(0xFFD8DFDE)),
      MeayarColors.light,
    );
    expect(
      MeayarColors.dark.withBrand(const Color(0xFF3B877B),
          hover: const Color(0xFF53A99C), subtle: const Color(0xFF001312)),
      MeayarColors.dark,
    );
  });

  test('dark subtle tokens differ from the surface', () {
    expect(MeayarColors.dark.backgroundSubtle, isNot(MeayarColors.dark.backgroundSurface));
    expect(MeayarColors.dark.borderSubtle, isNot(MeayarColors.dark.backgroundSurface));
  });

  testWidgets('compact density shrinks buttons but not their touch area', (tester) async {
    var taps = 0;
    await pump(
      tester,
      MeayarButton(text: 'go', onPressed: () => taps++),
      data: MeayarThemeData.light.copyWith(density: VisualDensity.compact),
    );
    final face = find.ancestor(of: find.text('go'), matching: find.byType(Material)).first;
    expect(tester.getSize(face).height, 36);
    expect(tester.getSize(find.byType(MeayarTapTarget)).height, 48);
    await tester.tapAt(tester.getCenter(face) + const Offset(0, 22));
    expect(taps, 1);
    expect(Theme.of(tester.element(face)).visualDensity, VisualDensity.compact);
  });

  testWidgets('without a MEAYAR theme, desktop density leaves buttons at 44', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(visualDensity: VisualDensity.compact),
      home: Scaffold(body: Center(child: MeayarButton(text: 'go', onPressed: () {}))),
    ));
    expect(tester.getSize(find.ancestor(of: find.text('go'), matching: find.byType(Material)).first).height, 44);
  });
}
