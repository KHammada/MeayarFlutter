import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/widgets/meayar_focus_ring.dart';
import '../../core/widgets/meayar_rail_item.dart';
import '../../core/widgets/meayar_tap_target.dart';

/// One event of a [MeayarTimeline]: who did what, and when.
class MeayarTimelineEntry {
  const MeayarTimelineEntry({
    required this.action,
    this.icon,
    this.actor,
    this.onActorTap,
    this.time,
    this.note,
  });

  /// What happened, read after [actor]: "وافق على الكتاب".
  final String action;

  /// Drawn in the marker; a dot without it.
  final IconData? icon;

  /// Who did it.
  final String? actor;

  /// Makes [actor] a link, to open the person's page.
  final VoidCallback? onActorTap;

  /// Already formatted by the app.
  final String? time;

  /// The reason or comment given with the action.
  final String? note;
}

/// Official MEAYAR history log: [entries] from top to bottom, in the order given.
///
/// It does not scroll; place it in the page's scroll view.
class MeayarTimeline extends StatelessWidget {
  const MeayarTimeline({super.key, required this.entries});

  final List<MeayarTimelineEntry> entries;

  // Room above the first line for the name link's 48px touch target; the marker
  // sits beside the middle of that line.
  static const double _top = 14.0;
  static const double _marker = 28.0;
  static const double _markerTop = 10.0;

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;
    final body = typography.textSm.copyWith(color: colors.textPrimary);

    return Semantics(
      role: SemanticsRole.list,
      container: true,
      explicitChildNodes: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(entries.length, (index) {
          final entry = entries[index];
          final actor = entry.actor;
          final linked = actor != null && entry.onActorTap != null;

          final Widget header = linked
              ? Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4.0,
                  children: [
                    _ActorLink(name: actor, onTap: entry.onActorTap!),
                    Text(entry.action, style: body),
                  ],
                )
              : Text.rich(
                  TextSpan(children: [
                    if (actor != null)
                      TextSpan(text: '$actor ', style: typography.textSmMedium),
                    TextSpan(text: entry.action),
                  ]),
                  style: body,
                );

          // With nothing under the name, the padding has to hold the rest of the
          // link's target.
          final bottom = linked && entry.time == null && entry.note == null
              ? _top
              : index == entries.length - 1
                  ? 0.0
                  : 8.0;

          Widget content = Padding(
            padding: EdgeInsets.only(top: _top, bottom: bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                header,
                if (entry.time != null)
                  Text(entry.time!, style: typography.textSm.copyWith(color: colors.textTertiary)),
                if (entry.note != null)
                  Container(
                    margin: const EdgeInsets.only(top: 8.0),
                    padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                    decoration: BoxDecoration(
                      // Dark subtle is the page colour, which would hide the box.
                      color: colors.isDark ? colors.backgroundMuted : colors.backgroundSubtle,
                      borderRadius: meayar.shapes.small,
                    ),
                    child: Text(entry.note!, style: typography.textSm.copyWith(color: colors.textSecondary)),
                  ),
              ],
            ),
          );
          // A link keeps its own node and takes taps around its text; a plain
          // entry is read as one.
          content = linked ? MeayarHitHost(child: content) : MergeSemantics(child: content);

          return Semantics(
            role: SemanticsRole.listItem,
            container: true,
            // Keeps a linked name before the action it belongs to.
            explicitChildNodes: true,
            child: MeayarRailItem(
              markerSize: _marker,
              markerTop: _markerTop,
              lineAbove: index == 0 ? null : colors.borderSubtle,
              lineBelow: index == entries.length - 1 ? null : colors.borderSubtle,
              marker: Container(
                width: _marker,
                height: _marker,
                decoration: BoxDecoration(shape: BoxShape.circle, color: colors.backgroundMuted),
                alignment: Alignment.center,
                child: entry.icon != null
                    ? Icon(entry.icon, size: 16.0, color: colors.iconSecondary)
                    : SizedBox.square(
                        dimension: 8.0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(shape: BoxShape.circle, color: colors.iconSecondary),
                        ),
                      ),
              ),
              child: content,
            ),
          );
        }),
      ),
    );
  }
}

/// A [MeayarLink] reserves 48px of height, which would pull the name's line away
/// from the time under it; this one only enlarges the hit area.
class _ActorLink extends StatelessWidget {
  const _ActorLink({required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final color = meayar.colors.textBrand;
    const radius = BorderRadius.all(Radius.circular(2.0));

    return MeayarHitSlop(
      child: MergeSemantics(
        child: Semantics(
          link: true,
          child: MeayarFocusRing(
            borderRadius: radius,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                borderRadius: radius,
                child: Text(
                  name,
                  style: meayar.typography.textSmMedium.copyWith(
                    color: color,
                    decoration: TextDecoration.underline,
                    decorationColor: color,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
