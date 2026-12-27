import 'package:material_ui/material_ui.dart';
import '../../core/theme/meayar_theme.dart';
import '../navigation/meayar_link.dart';

/// One comment on a record: who wrote it, when, and what they wrote.
class MeayarComment extends StatelessWidget {
  const MeayarComment({
    super.key,
    required this.author,
    required this.time,
    required this.body,
    this.onAuthorTap,
  });

  final String author;

  /// Already formatted by the app, e.g. `12 كانون الأول، 10:30`.
  final String time;
  final String body;

  /// Turns [author] into a link to that person's page.
  final VoidCallback? onAuthorTap;

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;

    return Semantics(
      container: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8.0,
            children: [
              if (onAuthorTap != null)
                MeayarLink(label: author, onPressed: onAuthorTap, size: MeayarLinkSize.sm)
              else
                Text(author, style: typography.textSmBold.copyWith(color: colors.textPrimary)),
              Text(time, style: typography.textSm.copyWith(color: colors.textTertiary)),
            ],
          ),
          Text(body, style: typography.textSm.copyWith(color: colors.textPrimary)),
        ],
      ),
    );
  }
}
