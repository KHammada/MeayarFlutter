import 'package:material_ui/material_ui.dart';
import '../../core/theme/meayar_theme.dart';

/// "Label: value" pairs of a record page, each label above its value, in
/// [columns] equal columns filled from the start side.
class MeayarDescriptionList extends StatelessWidget {
  const MeayarDescriptionList({
    super.key,
    required this.items,
    this.columns = 1,
  }) : assert(columns > 0);

  /// The pairs in reading order. A value is usually a `Text`, which takes the
  /// list's value style; it may also be a link or a tag.
  final List<(String label, Widget value)> items;

  final int columns;

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;
    final density = Theme.of(context).visualDensity.baseSizeAdjustment.dy;
    final labelStyle = typography.textSm.copyWith(color: colors.textTertiary);
    final valueStyle = typography.textSmMedium.copyWith(color: colors.textPrimary);

    Widget cell((String, Widget) item) => Semantics(
          container: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.$1, style: labelStyle),
              DefaultTextStyle(style: valueStyle, child: item.$2),
            ],
          ),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12.0 + density / 2,
      children: [
        for (var first = 0; first < items.length; first += columns)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16.0,
            children: [
              for (var i = first; i < first + columns; i++)
                Expanded(child: i < items.length ? cell(items[i]) : const SizedBox.shrink()),
            ],
          ),
      ],
    );
  }
}
