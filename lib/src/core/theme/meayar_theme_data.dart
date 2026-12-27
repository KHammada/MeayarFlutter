import 'package:material_ui/material_ui.dart';
import 'meayar_colors.dart';
import 'meayar_shapes.dart';
import 'meayar_typography.dart';

/// Complete theme data bundle for MEAYAR Design System.
/// Implements [ThemeExtension] to allow smooth Flutter theme transitions.
@immutable
class MeayarThemeData extends ThemeExtension<MeayarThemeData> {
  const MeayarThemeData({
    required this.colors,
    this.typography = const MeayarTypography(),
    this.shapes = const MeayarShapes(),
    this.density = VisualDensity.standard,
  });

  final MeayarColors colors;
  final MeayarTypography typography;
  final MeayarShapes shapes;

  /// How compact controls are, applied as [ThemeData.visualDensity] by
  /// `MeayarTheme.createThemeData`. Use [VisualDensity.compact] on desktop.
  final VisualDensity density;

  bool get isDark => colors.isDark;

  static const MeayarThemeData light = MeayarThemeData(
    colors: MeayarColors.light,
  );

  static const MeayarThemeData dark = MeayarThemeData(
    colors: MeayarColors.dark,
  );

  @override
  MeayarThemeData copyWith({
    MeayarColors? colors,
    MeayarTypography? typography,
    MeayarShapes? shapes,
    VisualDensity? density,
  }) {
    return MeayarThemeData(
      colors: colors ?? this.colors,
      typography: typography ?? this.typography,
      shapes: shapes ?? this.shapes,
      density: density ?? this.density,
    );
  }

  @override
  MeayarThemeData lerp(ThemeExtension<MeayarThemeData>? other, double t) {
    if (other is! MeayarThemeData) return this;
    return MeayarThemeData(
      colors: colors.lerp(other.colors, t),
      typography: typography.lerp(other.typography, t),
      shapes: shapes.lerp(other.shapes, t),
      density: VisualDensity.lerp(density, other.density, t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MeayarThemeData &&
        other.colors == colors &&
        other.typography == typography &&
        other.shapes == shapes &&
        other.density == density;
  }

  @override
  int get hashCode => Object.hash(colors, typography, shapes, density);
}
