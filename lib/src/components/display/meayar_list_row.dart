import 'package:material_ui/material_ui.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/widgets/meayar_focus_ring.dart';

/// A list row for phone lists and cards: [leading], then [title], [subtitle]
/// and [meta] stacked, then [trailing]. Texts wrap, and [trailing] is at most
/// 160 wide so it never squeezes the text away on a phone.
///
/// The row draws no background: put it in a `MeayarCard` with zero padding, or
/// separate rows with a `MeayarDivider`. The theme's `visualDensity` changes
/// its vertical padding.
class MeayarListRow extends StatelessWidget {
  const MeayarListRow({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.meta,
    this.trailing,
    this.onTap,
    this.padding,
  });

  /// An icon or avatar before the text.
  final Widget? leading;
  final String title;
  final String? subtitle;

  /// Extra line under [subtitle], such as a `MeayarTag` or a `Wrap` of them.
  final Widget? meta;

  /// An amount, icon or control at the end of the row.
  final Widget? trailing;

  /// Makes the whole row a button, reachable by keyboard. Controls inside
  /// [trailing] keep their own taps.
  final VoidCallback? onTap;

  /// Replaces the default padding, which follows the theme's density.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;
    final density = Theme.of(context).visualDensity.baseSizeAdjustment.dy;

    final secondary = typography.textSm.copyWith(color: colors.textSecondary);
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48.0),
      child: Padding(
        padding: padding ?? EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0 + density / 2),
        child: Row(
          spacing: 12.0,
          children: [
            if (leading != null)
              IconTheme.merge(
                data: IconThemeData(color: colors.iconSecondary, size: 24.0),
                child: leading!,
              ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: typography.textSmMedium.copyWith(color: colors.textPrimary)),
                  if (subtitle != null) Text(subtitle!, style: secondary),
                  if (meta != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: DefaultTextStyle(style: secondary, child: meta!),
                    ),
                ],
              ),
            ),
            if (trailing != null)
              // shortcut: a fixed cap, because a share of the width needs
              // LayoutBuilder, which breaks rows inside dialogs and other
              // intrinsic-size parents. Revisit if desktop rows need more.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160.0),
                child: DefaultTextStyle(
                  style: secondary,
                  textAlign: TextAlign.end,
                  child: IconTheme.merge(
                    data: IconThemeData(color: colors.iconSecondary, size: 20.0),
                    child: trailing!,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (onTap == null) return Semantics(container: true, child: content);

    return Semantics(
      container: true,
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          // Follows the row's own focus only, so a focused control in
          // [trailing] does not ring the whole row.
          child: MeayarFocusRing(fromAncestor: true, inset: true, child: content),
        ),
      ),
    );
  }
}
