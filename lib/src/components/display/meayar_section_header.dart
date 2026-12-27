import 'package:material_ui/material_ui.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/utils/meayar_numbering.dart';

/// The heading above a section or list: [title], an optional [count] and an
/// optional [action] at the end. The action moves under the title when both do
/// not fit on one line.
class MeayarSectionHeader extends StatelessWidget {
  const MeayarSectionHeader({
    super.key,
    required this.title,
    this.count,
    this.action,
    this.numberingSystem = MeayarNumberingSystem.latin,
    this.padding,
  });

  final String title;

  /// Number of items in the section, shown beside the title.
  final int? count;

  /// Usually a ghost `MeayarButton` or a `MeayarLink`.
  final Widget? action;

  /// Digits of [count].
  final MeayarNumberingSystem numberingSystem;

  /// Replaces the default padding, which follows the theme's density.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;
    final density = Theme.of(context).visualDensity.baseSizeAdjustment.dy;

    return Padding(
      padding: padding ?? EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0 + density / 2),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12.0,
          children: [
            Semantics(
              container: true,
              header: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8.0,
                children: [
                  Flexible(
                    child: Text(title, style: typography.textMdBold.copyWith(color: colors.textPrimary)),
                  ),
                  if (count != null)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.backgroundMuted,
                        borderRadius: meayar.shapes.pill,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Text(
                          numberingSystem.format('$count'),
                          style: typography.textSmMedium.copyWith(color: colors.textSecondary),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}
