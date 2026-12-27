import 'package:material_ui/material_ui.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/widgets/meayar_tap_target.dart';

/// A bar of page actions fixed to the bottom of a phone screen, typically as
/// [Scaffold.bottomNavigationBar]. It keeps clear of the system gesture area.
///
/// The buttons share the width equally. [primary] sits at the end edge (the
/// left in right-to-left layouts), like the confirm button of `MeayarDialog`.
class MeayarActionBar extends StatelessWidget {
  const MeayarActionBar({super.key, required this.primary, this.secondary});

  final Widget primary;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final colors = context.meayar.colors;

    return MeayarHitHost(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.backgroundSurface,
          border: Border(top: BorderSide(color: colors.borderSubtle)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
            child: Row(
              children: [
                if (secondary != null) ...[
                  Expanded(child: secondary!),
                  const SizedBox(width: 12.0),
                ],
                Expanded(child: primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
