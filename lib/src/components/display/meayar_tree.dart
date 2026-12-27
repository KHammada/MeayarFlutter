import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/icons/meayar_icons.dart';
import '../../core/localization/meayar_localizations.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/widgets/meayar_focus_ring.dart';

typedef _Row<T> = ({T node, T? parent, int depth, List<T> children});

/// A tree of expandable rows, such as an organisation chart.
///
/// Only the rows on screen are built, so it needs a bounded height. Nodes are
/// told apart by `==`, so each must be unique in the tree and stay equal across
/// rebuilds.
///
/// Keyboard: up and down move between rows, Home and End jump to the first and
/// last one. The arrow pointing along the reading direction (left in Arabic)
/// opens a row, then enters it; the opposite arrow closes it, then goes to its
/// parent. Enter and space act like a tap. Tab treats the tree as one stop.
class MeayarTree<T> extends StatefulWidget {
  const MeayarTree({
    super.key,
    required this.roots,
    required this.childrenOf,
    required this.builder,
    this.initiallyExpanded = const {},
    this.selected,
    this.onNodeTap,
  });

  final List<T> roots;

  /// Children of a node; empty for a leaf. Called on every rebuild for each
  /// visible node, so it should be cheap.
  final List<T> Function(T node) childrenOf;

  /// Content of a row, after the indent and the expand button.
  final Widget Function(BuildContext context, T node) builder;

  /// Nodes open when the tree first appears.
  final Set<T> initiallyExpanded;

  /// Highlighted node.
  final T? selected;

  /// Called when a row is tapped. When null, tapping a row opens or closes it.
  final ValueChanged<T>? onNodeTap;

  @override
  State<MeayarTree<T>> createState() => _MeayarTreeState<T>();
}

class _MeayarTreeState<T> extends State<MeayarTree<T>> {
  late final Set<T> _expanded = {...widget.initiallyExpanded};
  final _focusNodes = <T, FocusNode>{};
  final _scroll = ScrollController();

  /// The tree's one Tab stop. It hands focus to a row, which may first have to
  /// be scrolled back into existence.
  final _entry = FocusNode();
  List<_Row<T>> _rows = const [];

  /// The row focused last, where Tab returns.
  T? _active;

  @override
  void dispose() {
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    _scroll.dispose();
    _entry.dispose();
    super.dispose();
  }

  void _flatten(List<T> nodes, T? parent, int depth, List<_Row<T>> into) {
    for (final node in nodes) {
      final children = widget.childrenOf(node);
      into.add((node: node, parent: parent, depth: depth, children: children));
      if (_expanded.contains(node)) _flatten(children, node, depth + 1, into);
    }
  }

  FocusNode _focusNode(T node) => _focusNodes.putIfAbsent(node, FocusNode.new);

  void _toggle(T node) {
    if (_expanded.contains(node)) {
      // Focus inside the closing branch moves to its node instead of being lost.
      final index = _rows.indexWhere((r) => r.node == node);
      final focused = _rows.indexWhere((r) => _focusNodes[r.node]?.hasFocus ?? false);
      if (focused > index && _rows.sublist(index + 1, focused + 1).every((r) => r.depth > _rows[index].depth)) {
        _focusNode(node).requestFocus();
      }
    }
    setState(() {
      if (!_expanded.remove(node)) _expanded.add(node);
    });
  }

  void _activate(_Row<T> row) {
    if (widget.onNodeTap != null) {
      widget.onNodeTap!(row.node);
    } else if (row.children.isNotEmpty) {
      _toggle(row.node);
    }
  }

  bool _isBuilt(_Row<T> row) =>
      // The context outlives a row that scrolled away.
      _focusNodes[row.node]?.context?.mounted ?? false;

  void _focus(int index) {
    final node = _focusNode(_rows[index].node);
    if (_isBuilt(_rows[index])) {
      node.requestFocus();
      // Each policy scrolls one way only, so together they reveal either side.
      for (final policy in const [
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ]) {
        Scrollable.ensureVisible(node.context!, alignmentPolicy: policy);
      }
      return;
    }
    // Not built (far from what is on screen): scroll towards it until it is.
    var near = _rows.indexWhere(_isBuilt);
    if (near < 0) return;
    if (index > near) near = _rows.lastIndexWhere(_isBuilt);
    final position = _scroll.position;
    // Rows are at least 48 high, so this does not overshoot.
    final target = (position.pixels + (index - near) * 48.0)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (target == position.pixels) return;
    _scroll.jumpTo(target);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && index < _rows.length) _focus(index);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  KeyEventResult _handleKey(int index, KeyEvent event) {
    final row = _rows[index];
    final keyboard = HardwareKeyboard.instance;
    // Keys meant for a control inside the row are left to it, and chords such as
    // Alt+Left belong to the platform.
    if (event is KeyUpEvent ||
        !_focusNode(row.node).hasPrimaryFocus ||
        keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final key = event.logicalKey;
    final open = _expanded.contains(row.node);
    if (key == LogicalKeyboardKey.arrowDown) {
      if (index + 1 < _rows.length) _focus(index + 1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      if (index > 0) _focus(index - 1);
    } else if (key == LogicalKeyboardKey.home) {
      _focus(0);
    } else if (key == LogicalKeyboardKey.end) {
      _focus(_rows.length - 1);
    } else if (key == (rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight)) {
      if (row.children.isNotEmpty) open ? _focus(index + 1) : _toggle(row.node);
    } else if (key == (rtl ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft)) {
      if (open && row.children.isNotEmpty) {
        _toggle(row.node);
      } else if (row.parent != null) {
        _focus(_rows.indexWhere((r) => r.node == row.parent));
      }
    } else if (event is KeyDownEvent &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.space)) {
      _activate(row);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final rows = <_Row<T>>[];
    _flatten(widget.roots, null, 0, rows);
    _rows = rows;
    return Focus(
      focusNode: _entry,
      includeSemantics: false,
      onFocusChange: (focused) {
        // Out of the way while a row has focus, so Shift+Tab leaves the tree.
        _entry.skipTraversal = focused && !_entry.hasPrimaryFocus;
        if (_entry.hasPrimaryFocus && _rows.isNotEmpty) {
          _focus(math.max(0, _rows.indexWhere((r) => r.node == _active)));
        }
      },
      child: ListView.builder(
        controller: _scroll,
        itemCount: rows.length,
        itemBuilder: _buildRow,
      ),
    );
  }

  Widget _buildRow(BuildContext context, int index) {
    final row = _rows[index];
    final meayar = context.meayar;
    final colors = meayar.colors;
    final loc = MeayarLocalizations.of(context);
    final hasChildren = row.children.isNotEmpty;
    final open = hasChildren && _expanded.contains(row.node);
    final selected = widget.selected != null && widget.selected == row.node;
    final focusNode = _focusNode(row.node)..skipTraversal = true;

    return KeyedSubtree(
      key: ValueKey<T>(row.node),
      child: Semantics(
        container: true,
        expanded: hasChildren ? open : null,
        selected: selected,
        child: Focus(
          focusNode: focusNode,
          onFocusChange: (_) {
            if (focusNode.hasFocus) _active = row.node;
          },
          onKeyEvent: (_, event) => _handleKey(index, event),
          child: MeayarFocusRing(
            inset: true,
            fromAncestor: true,
            child: Material(
              color: selected ? colors.backgroundBrandSubtle : Colors.transparent,
              borderRadius: meayar.shapes.small,
              child: InkWell(
                canRequestFocus: false,
                borderRadius: meayar.shapes.small,
                onTap: () {
                  focusNode.requestFocus();
                  _activate(row);
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48.0),
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(start: row.depth * 24.0, end: 8.0),
                    child: Row(
                      children: [
                        if (hasChildren)
                          Semantics(
                            container: true,
                            button: true,
                            label: open ? loc.treeCollapseLabel : loc.treeExpandLabel,
                            child: InkWell(
                              canRequestFocus: false,
                              customBorder: const CircleBorder(),
                              onTap: () => _toggle(row.node),
                              child: SizedBox.square(
                                dimension: 48.0,
                                // chevronRight mirrors itself in right-to-left.
                                child: Icon(
                                  open ? MeayarIcons.chevronDown : MeayarIcons.chevronRight,
                                  size: 20.0,
                                  color: colors.iconSecondary,
                                ),
                              ),
                            ),
                          )
                        else
                          const SizedBox(width: 48.0),
                        Expanded(
                          child: DefaultTextStyle.merge(
                            style: meayar.typography.textSm.copyWith(color: colors.textPrimary),
                            child: widget.builder(context, row.node),
                          ),
                        ),
                      ],
                    ),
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
