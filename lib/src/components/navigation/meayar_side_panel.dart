import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import '../../core/localization/meayar_localizations.dart';
import '../../core/theme/meayar_theme.dart';

/// The edge a side panel opens from, following the text direction: [end] is the
/// left edge in right-to-left layouts.
enum MeayarSidePanelSide { start, end }

/// Slides a modal panel holding [child] in from one side of the screen.
///
/// Keyboard focus stays inside the panel. Escape, the back button and a tap
/// outside close it unless [barrierDismissible] is false. The result is the
/// value [child] passes to [Navigator.pop]. [child] scrolls itself when it is
/// taller than the screen. On narrow screens the panel is narrower than [width]
/// so that part of the page stays visible to tap.
Future<T?> showMeayarSidePanel<T>(
  BuildContext context,
  Widget child, {
  MeayarSidePanelSide side = MeayarSidePanelSide.end,
  double width = 400.0,
  bool barrierDismissible = true,
  String? semanticLabel,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final textDirection = Directionality.of(context);
  final atStart = side == MeayarSidePanelSide.start;
  final onLeft = atStart == (textDirection == TextDirection.ltr);

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MeayarLocalizations.of(context).closeLabel,
    barrierColor: const Color(0x80000000),
    transitionDuration: const Duration(milliseconds: 250),
    transitionBuilder: (context, animation, secondaryAnimation, panel) => SlideTransition(
      position: Tween(begin: Offset(onLeft ? -1.0 : 1.0, 0.0), end: Offset.zero)
          .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: panel,
    ),
    pageBuilder: (context, animation, secondaryAnimation) => themes.wrap(
      Directionality(
        textDirection: textDirection,
        child: Builder(
          builder: (context) {
            const corner = Radius.circular(16.0);
            return Align(
              alignment: onLeft ? Alignment.centerLeft : Alignment.centerRight,
              child: SizedBox(
                width: math.min(width, MediaQuery.sizeOf(context).width - 56.0),
                height: double.infinity,
                child: Semantics(
                  scopesRoute: true,
                  namesRoute: semanticLabel != null,
                  explicitChildNodes: true,
                  label: semanticLabel,
                  child: Material(
                    color: context.meayar.colors.backgroundSurface,
                    elevation: 16.0,
                    clipBehavior: Clip.antiAlias,
                    borderRadius: BorderRadius.horizontal(
                      left: onLeft ? Radius.zero : corner,
                      right: onLeft ? corner : Radius.zero,
                    ),
                    child: Padding(
                      // Fields stay above the on-screen keyboard.
                      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
                      child: SafeArea(left: onLeft, right: !onLeft, child: child),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
