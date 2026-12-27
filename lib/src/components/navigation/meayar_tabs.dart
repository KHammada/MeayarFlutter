import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/utils/meayar_numbering.dart';
import '../../core/widgets/meayar_tap_target.dart';
import '../../core/widgets/meayar_focus_ring.dart';

enum MeayarTabStyle {
  line,
  pill,
}

/// A tab of [MeayarTabs.items]: a label with an optional icon and count.
class MeayarTab {
  const MeayarTab(this.label, {this.icon, this.count});

  final String label;

  /// Drawn before the label.
  final IconData? icon;

  /// Shown after the label, such as the number of waiting requests; zero is
  /// shown too.
  final int? count;
}

/// Official MEAYAR Tabs component with line and pill styles.
///
/// The left and right arrow keys move to the neighbouring tab and select it,
/// following the reading direction and wrapping at the ends.
class MeayarTabs extends StatefulWidget {
  const MeayarTabs({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onTabSelected,
    this.numberingSystem = MeayarNumberingSystem.latin,
    MeayarTabStyle? variant,
    @Deprecated('Use variant instead.') MeayarTabStyle? style,
  })  : _items = null,
        variant = variant ?? style ?? MeayarTabStyle.line;

  /// Tabs with icons or counts.
  MeayarTabs.items({
    super.key,
    required List<MeayarTab> items,
    required this.selectedIndex,
    required this.onTabSelected,
    this.numberingSystem = MeayarNumberingSystem.latin,
    this.variant = MeayarTabStyle.line,
  })  : _items = items,
        tabs = [for (final item in items) item.label];

  /// Labels of the tabs.
  final List<String> tabs;
  final List<MeayarTab>? _items;
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final MeayarTabStyle variant;

  /// Digits of the counts.
  final MeayarNumberingSystem numberingSystem;

  /// Old name of [variant].
  @Deprecated('Use variant instead.')
  MeayarTabStyle get style => variant;

  @override
  State<MeayarTabs> createState() => _MeayarTabsState();
}

class _MeayarTabsState extends State<MeayarTabs> {
  // Only grows: a removed tab may still be attached to its node.
  final _nodes = <FocusNode>[];

  FocusNode _node(int index) {
    while (_nodes.length <= index) {
      _nodes.add(FocusNode());
    }
    return _nodes[index];
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult _handleKey(FocusNode _, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    // Chords such as Alt+Left belong to the platform.
    if (event is KeyUpEvent ||
        keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    var step = event.logicalKey == LogicalKeyboardKey.arrowRight
        ? 1
        : event.logicalKey == LogicalKeyboardKey.arrowLeft
            ? -1
            : 0;
    final from = _nodes.indexWhere((node) => node.hasFocus);
    if (step == 0 || from < 0) return KeyEventResult.ignored;
    if (Directionality.of(context) == TextDirection.rtl) step = -step;
    final to = (from + step) % widget.tabs.length;
    final node = _node(to)..requestFocus();
    // Only the policy for the edge the tab is past moves the row; asking for
    // both spares working out which edge that is in each direction.
    Scrollable.ensureVisible(node.context!, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
    Scrollable.ensureVisible(node.context!, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    widget.onTabSelected(to);
    return KeyEventResult.handled;
  }

  /// One tab as screen readers see it, announced as Flutter's [TabBar] does.
  Widget _semantics(BuildContext context, int index, Widget child) => MergeSemantics(
        child: Semantics(
          // Above [child], to override the button role it sets.
          role: SemanticsRole.tab,
          selected: widget.selectedIndex == index,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              child,
              Semantics(
                label: kIsWeb
                    ? null
                    : MaterialLocalizations.of(context)
                        .tabLabel(tabIndex: index + 1, tabCount: widget.tabs.length),
              ),
            ],
          ),
        ),
      );

  Widget _label(BuildContext context, int index, Color color, TextStyle style) {
    final item = widget._items?[index];
    final text = Flexible(
      child: AnimatedDefaultTextStyle(
        duration: const Duration(milliseconds: 150),
        style: style.copyWith(color: color),
        child: Text(widget.tabs[index]),
      ),
    );
    final icon = item?.icon;
    final count = item?.count;
    if (icon == null && count == null) {
      return Row(mainAxisSize: MainAxisSize.min, children: [text]);
    }
    final meayar = context.meayar;
    final colors = meayar.colors;
    final isSelected = widget.selectedIndex == index;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6.0,
      children: [
        if (icon != null) Icon(icon, size: _iconSize, color: color),
        text,
        if (count != null)
          Container(
            constraints: const BoxConstraints(minWidth: 20.0),
            padding: const EdgeInsets.symmetric(horizontal: 6.0),
            decoration: BoxDecoration(
              color: isSelected ? colors.backgroundBrandSubtle : colors.backgroundMuted,
              borderRadius: const BorderRadius.all(Radius.circular(999.0)),
            ),
            child: Text(
              widget.numberingSystem.format('$count'),
              textAlign: TextAlign.center,
              style: meayar.typography.textXsMedium
                  .copyWith(color: isSelected ? colors.textBrand : colors.textSecondary),
            ),
          ),
      ],
    );
  }

  static const double _iconSize = 18.0;

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;

    if (widget.variant == MeayarTabStyle.pill) {
      return Stack(
        children: [
          Positioned.fill(
            top: 2.0,
            bottom: 2.0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.backgroundSubtle,
                borderRadius: meayar.shapes.medium,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            child: _row(context, typography.textSmMedium, (index, fit) {
            final isSelected = widget.selectedIndex == index;
            // Matched-RGB alpha interpolation avoids interpolating through dark grey
            final targetBg = isSelected
                ? colors.backgroundSurface
                : colors.backgroundSurface.withValues(alpha: 0.0);
            final targetText = isSelected ? colors.textBrand : colors.textTertiary;

            return fit(
              MeayarTapTarget(child: _semantics(context, index, MeayarFocusRing(borderRadius: meayar.shapes.small, child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                decoration: BoxDecoration(
                  color: targetBg,
                  borderRadius: meayar.shapes.small,
                ),
                child: InkWell(
                  focusNode: _node(index),
                  onTap: () => widget.onTabSelected(index),
                  borderRadius: meayar.shapes.small,
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 8.0, horizontal: fit == _scrolled ? 12.0 : 0.0),
                    child: Center(child: _label(context, index, targetText, typography.textSmMedium)),
                  ),
                ),
              )))),
            );
          }),
          ),
        ],
      );
    }

    // Line Style (Underline)
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.borderSubtle, width: 1.0)),
      ),
      child: _row(context, typography.textSmMedium, (index, fit) {
          final isSelected = widget.selectedIndex == index;
          final targetText = isSelected ? colors.textBrand : colors.textTertiary;
          final targetLine = isSelected
              ? colors.borderBrand
              : colors.borderBrand.withValues(alpha: 0.0);

          return fit(
            _semantics(context, index, MeayarFocusRing(inset: true, child: InkWell(
              focusNode: _node(index),
              onTap: () => widget.onTabSelected(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: EdgeInsets.symmetric(vertical: 13.0, horizontal: fit == _scrolled ? 12.0 : 0.0),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: targetLine,
                      width: 2.0,
                    ),
                  ),
                ),
                child: Center(child: _label(context, index, targetText, typography.textSmMedium)),
              ),
            ))),
          );
        }),
    );
  }

  static Widget _shared(Widget tab) => Expanded(child: tab);
  static Widget _scrolled(Widget tab) => tab;

  /// Equal-width tabs; a scrolling row of natural widths when an equal share
  /// would split a word.
  Widget _row(
    BuildContext context,
    TextStyle style,
    Widget Function(int index, Widget Function(Widget) fit) tab,
  ) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    double widthOf(String text, TextStyle style) {
      painter
        ..text = TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style))
        ..layout();
      return painter.width;
    }

    // The narrowest share that holds every tab: its longest word, icon and count.
    var needed = 0.0;
    for (var index = 0; index < widget.tabs.length; index++) {
      var width = 0.0;
      for (final word in widget.tabs[index].split(RegExp(r'\s+'))) {
        width = math.max(width, widthOf(word, style));
      }
      final item = widget._items?[index];
      if (item?.icon != null) width += _iconSize + 6.0;
      final count = item?.count;
      if (count != null) {
        final digits = widthOf(widget.numberingSystem.format('$count'), context.meayar.typography.textXsMedium);
        width += math.max(20.0, digits + 12.0) + 6.0;
      }
      needed = math.max(needed, width);
    }
    painter.dispose();

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _handleKey,
      child: LayoutBuilder(builder: (context, constraints) {
        final fits = needed <= constraints.maxWidth / widget.tabs.length;
        final fit = fits ? _shared : _scrolled;
        // Inside the scroll view: the tab bar's semantic children must be tabs.
        final row = Semantics(
          role: SemanticsRole.tabBar,
          container: true,
          explicitChildNodes: true,
          child: Row(children: List.generate(widget.tabs.length, (index) => tab(index, fit))),
        );
        return fits ? row : SingleChildScrollView(scrollDirection: Axis.horizontal, child: row);
      }),
    );
  }
}
