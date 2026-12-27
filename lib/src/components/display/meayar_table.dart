import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/localization/meayar_localizations.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/widgets/meayar_focus_ring.dart';

/// Single column definition for [MeayarTable].
class MeayarColumn<T> {
  const MeayarColumn({
    required this.title,
    required this.cellBuilder,
    this.width,
    AlignmentDirectional? alignment,
    this.flex = 1,
    this.minWidth,
    this.numeric = false,
    this.total,
    this.sortable = false,
  })  : assert(flex > 0),
        alignment = alignment ?? (numeric ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart);

  final String title;
  final Widget Function(T item) cellBuilder;

  /// Fixed width. When null the column takes a [flex] share of the free width.
  final double? width;

  /// Defaults to the start, or to the end for a [numeric] column.
  final AlignmentDirectional alignment;

  /// Share of the free width relative to the other columns without a [width].
  final int flex;

  /// Narrowest a column without a [width] may get (80 when null). The table
  /// scrolls horizontally when the columns do not fit.
  final double? minWidth;

  /// Aligns header and cells to the end and uses tabular digits.
  final bool numeric;

  /// Content of this column in the totals row, which is shown under the last
  /// row when any column has one.
  final Widget? total;

  /// Makes the header pressable when [MeayarTable.onSort] is set.
  final bool sortable;
}

/// Official MEAYAR Data Table component with zebra striping, Syrian styling,
/// responsive horizontal scroll, and lazy row virtualization support.
///
/// Rows are lazy, under a sticky header, when [isLazy], [maxHeight] or
/// [onEndReached] is set. The table then needs a height: [maxHeight], or the
/// height its parent bounds it to (e.g. inside [Expanded]), else 400.
///
/// Screen readers get table, row and cell roles, and cells are also labelled
/// with their column title off the web. In a lazy table the totals, pinned
/// below the scrolling rows, are a one-row table of their own.
class MeayarTable<T> extends StatefulWidget {
  const MeayarTable({
    super.key,
    required this.columns,
    required this.items,
    this.zebraStriping = true,
    this.emptyMessage,
    this.borderRadius,
    this.maxHeight,
    this.isLazy = false,
    this.minWidth,
    this.onRowTap,
    this.footer,
    this.onEndReached,
    this.density,
    this.rowStyle,
    this.headerStyle,
    this.cellStyle,
    this.sortColumn,
    this.sortAscending = true,
    this.onSort,
  });

  final List<MeayarColumn<T>> columns;
  final List<T> items;
  final bool zebraStriping;
  final String? emptyMessage;
  final BorderRadius? borderRadius;

  /// Optional maximum height for the header, rows and totals. When provided,
  /// rows scroll lazily beneath a sticky header. The [footer] sits below it.
  final double? maxHeight;

  /// Whether to render rows lazily, building only those near the viewport.
  final bool isLazy;

  /// Optional minimum width for the table. If null, automatically calculated
  /// from explicit column widths and row padding.
  final double? minWidth;

  /// Makes every row pressable, with hover, keyboard focus and Enter/Space.
  final void Function(T item)? onRowTap;

  /// Shown under the rows at the visible width of the table, e.g. a
  /// "load more" button or a progress indicator. Also shown when [items] is
  /// empty.
  final Widget? footer;

  /// Called when the rows are scrolled near their end, or do not fill the
  /// table; never while [items] is empty. Not called again until the number of
  /// [items] changes: after a failed load offer a retry in the [footer], and
  /// give the table a new [key] when a new query may return the same number of
  /// items. May be null while loading or on the last page; set [isLazy] if it
  /// can already be null when the table first appears.
  final VoidCallback? onEndReached;

  /// Cell padding density. Defaults to [ThemeData.visualDensity].
  final VisualDensity? density;

  /// Text style merged over the cells of one row, e.g. line-through for a
  /// reversed entry. A cell's own explicit style properties win.
  final TextStyle? Function(T item)? rowStyle;

  /// Merged over the default header text style.
  final TextStyle? headerStyle;

  /// Merged over the ambient text style of all cells.
  final TextStyle? cellStyle;

  /// Index in [columns] of the column [items] are sorted by.
  final int? sortColumn;
  final bool sortAscending;

  /// Called when a [MeayarColumn.sortable] header is pressed. The table does
  /// not sort: pass back sorted [items], [sortColumn] and [sortAscending].
  final void Function(int columnIndex, bool ascending)? onSort;

  @override
  State<MeayarTable<T>> createState() => _MeayarTableState<T>();
}

class _MeayarTableState<T> extends State<MeayarTable<T>> {
  static const double _endThreshold = 200.0;

  /// The item count [MeayarTable.onEndReached] was last called for.
  int? _reportedLength;

  late final ScrollController _scroll = ScrollController()..addListener(_checkEnd);

  /// Stays true once [MeayarTable.onEndReached] was set, so that passing null
  /// while loading does not take the rows' own scroll away.
  bool _paged = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _checkEnd() {
    final onEndReached = widget.onEndReached;
    if (onEndReached != null &&
        mounted &&
        _scroll.hasClients &&
        _scroll.position.extentAfter <= _endThreshold &&
        _reportedLength != widget.items.length) {
      _reportedLength = widget.items.length;
      onEndReached();
    }
  }

  /// Fixed width per column, or null for the columns that share the rest by
  /// flex. A column whose share would fall under its minimum gets the minimum.
  List<double?> _columnWidths(double contentWidth) {
    final columns = widget.columns;
    final widths = [for (final c in columns) c.width];
    final flexible = [
      for (var i = 0; i < columns.length; i++)
        if (columns[i].width == null) i,
    ];
    var free = widths.fold<double>(contentWidth, (rest, width) => rest - (width ?? 0.0));
    while (flexible.isNotEmpty) {
      final flexSum = flexible.fold<int>(0, (sum, i) => sum + columns[i].flex);
      final short = [
        for (final i in flexible)
          if (free * columns[i].flex / flexSum < _minColumnWidth(columns[i])) i,
      ];
      if (short.isEmpty) break;
      for (final i in short) {
        widths[i] = _minColumnWidth(columns[i]);
        free -= widths[i]!;
        flexible.remove(i);
      }
    }
    return widths;
  }

  static double _minColumnWidth(MeayarColumn<Object?> column) => column.minWidth ?? 80.0;

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;
    final shape = widget.borderRadius ?? meayar.shapes.medium;
    final l10n = MeayarLocalizations.of(context);
    final columns = widget.columns;
    final items = widget.items;
    final footer = widget.footer;
    // A later return to this count (e.g. after a refresh) must load again.
    if (_reportedLength != items.length) _reportedLength = null;

    final density = widget.density ?? Theme.of(context).visualDensity;
    final horizontal = math.max(8.0, 16.0 + density.horizontal * 2);
    final vertical = math.max(4.0, 12.0 + density.vertical * 2);
    final rowPadding = EdgeInsets.symmetric(horizontal: horizontal, vertical: vertical);
    // 48 px touch target, smaller only when a compact density asks for it.
    final minTarget = math.min(48.0, 48.0 + density.baseSizeAdjustment.dy);

    final decoration = BoxDecoration(
      color: colors.backgroundSurface,
      borderRadius: shape,
      border: Border.all(color: colors.borderSubtle, width: 1.0),
    );

    if (items.isEmpty) {
      final message = Text(
        widget.emptyMessage ?? l10n.tableEmptyMessage,
        style: typography.textSm.copyWith(color: colors.textTertiary),
      );
      return Container(
        padding: const EdgeInsets.all(24.0),
        decoration: decoration,
        alignment: Alignment.center,
        child: footer == null
            ? message
            : Column(mainAxisSize: MainAxisSize.min, spacing: 12.0, children: [message, footer]),
      );
    }

    _paged = _paged || widget.onEndReached != null;
    final lazy = widget.isLazy || widget.maxHeight != null || _paged;
    final hasTotals = columns.any((c) => c.total != null);
    final headerStyle = typography.textXsMedium.copyWith(color: colors.textSecondary).merge(widget.headerStyle);
    final ambientStyle = DefaultTextStyle.of(context).style;
    final hoverColor = colors.textPrimary.withValues(alpha: 0.06);

    Widget pressable({required Color color, required VoidCallback onTap, required Widget child}) {
      return Material(
        color: color,
        textStyle: ambientStyle,
        child: InkWell(
          onTap: onTap,
          hoverColor: hoverColor,
          child: MeayarFocusRing(
            inset: true,
            fromAncestor: true,
            borderRadius: BorderRadius.zero,
            child: ConstrainedBox(constraints: BoxConstraints(minHeight: minTarget), child: child),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
        final minContentWidth =
            columns.fold<double>(0.0, (sum, c) => sum + (c.width ?? _minColumnWidth(c))) + 2 * horizontal;
        // Less the 1 px border on each side, or the table always scrolls by 2 px.
        final tableWidth = math.max(availableWidth - 2.0, math.max(widget.minWidth ?? 0.0, minContentWidth));
        final widths = _columnWidths(tableWidth - 2 * horizontal);

        Widget line(Widget Function(int index) cell) {
          return Row(
            children: [
              for (var i = 0; i < columns.length; i++)
                if (widths[i] != null)
                  SizedBox(width: widths[i], child: cell(i))
                else
                  Expanded(flex: columns[i].flex, child: cell(i)),
            ],
          );
        }

        // [underHeader]: in the same table as the column headers.
        Widget dataCell(MeayarColumn<T> column, Widget? child, {bool underHeader = true}) {
          if (child != null && column.numeric) {
            child = DefaultTextStyle.merge(
              style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
              child: child,
            );
          }
          return Semantics(
            container: true,
            role: SemanticsRole.cell,
            // On the web the column header is linked through the table roles.
            label: child == null || (underHeader && kIsWeb) ? null : column.title,
            // An empty cell keeps a height, or it drops out of the semantics row.
            child: Align(alignment: column.alignment, child: child ?? const SizedBox(height: 1.0)),
          );
        }

        Widget buildRow(int index, {bool indexed = false}) {
          final item = items[index];
          final isZebra = widget.zebraStriping && index.isOdd;
          final color = isZebra ? colors.backgroundSubtle : colors.backgroundSurface;
          final onRowTap = widget.onRowTap;
          final rowStyle = widget.rowStyle?.call(item);
          final content = DefaultTextStyle.merge(
            style: widget.cellStyle?.merge(rowStyle) ?? rowStyle,
            child: Padding(
              padding: rowPadding,
              child: line((i) => dataCell(columns[i], columns[i].cellBuilder(item))),
            ),
          );
          final Widget body = onRowTap == null
              ? ColoredBox(color: color, child: content)
              : pressable(color: color, onTap: () => onRowTap(item), child: content);
          return Semantics(
            container: true,
            role: SemanticsRole.row,
            button: onRowTap == null ? null : true,
            child: indexed ? IndexedSemantics(index: index, child: body) : body,
          );
        }

        Widget headerCell(int index) {
          final column = columns[index];
          final onSort = widget.onSort;
          final sortable = column.sortable && onSort != null;
          final sorted = widget.sortColumn == index;

          Widget content = Text(column.title, style: headerStyle);
          if (sortable || sorted) {
            content = Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4.0,
              children: [
                Flexible(child: content),
                Icon(
                  !sorted
                      ? Icons.unfold_more
                      : widget.sortAscending
                          ? Icons.arrow_upward
                          : Icons.arrow_downward,
                  size: 16.0,
                  color: sorted ? colors.textPrimary : colors.textTertiary,
                ),
              ],
            );
          }
          content = Padding(
            padding: EdgeInsets.symmetric(vertical: vertical),
            child: Align(alignment: column.alignment, child: content),
          );

          return Semantics(
            container: true,
            role: SemanticsRole.columnHeader,
            button: sortable ? true : null,
            value: !sorted
                ? null
                : widget.sortAscending
                    ? l10n.tableSortedAscending
                    : l10n.tableSortedDescending,
            child: sortable
                ? pressable(
                    color: Colors.transparent,
                    onTap: () => onSort(index, !sorted || !widget.sortAscending),
                    child: content,
                  )
                : content,
          );
        }

        final headerRow = Semantics(
          container: true,
          role: SemanticsRole.row,
          child: ColoredBox(
            color: colors.backgroundMuted,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontal),
              child: line(headerCell),
            ),
          ),
        );

        final totalsRow = !hasTotals
            ? null
            : Semantics(
                container: true,
                role: SemanticsRole.row,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.backgroundMuted,
                    border: Border(top: BorderSide(color: colors.borderDefault)),
                  ),
                  child: DefaultTextStyle.merge(
                    style: (widget.cellStyle ?? const TextStyle())
                        .copyWith(color: colors.textPrimary, fontWeight: FontWeight.w700),
                    child: Padding(
                      padding: rowPadding,
                      child: line((i) => dataCell(columns[i], columns[i].total, underHeader: !lazy)),
                    ),
                  ),
                ),
              );

        // Scrolling alone misses rows that do not fill the table, at first or
        // after a load, so also check once they are laid out.
        if (widget.onEndReached != null && _reportedLength == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _checkEnd());
        }

        Widget table(Widget child) =>
            Semantics(container: true, explicitChildNodes: true, role: SemanticsRole.table, child: child);

        final Widget tableBody;
        if (lazy) {
          tableBody = SizedBox(
            height: widget.maxHeight ?? (constraints.maxHeight.isFinite ? constraints.maxHeight : 400.0),
            child: Column(
              children: [
                Expanded(
                  // Header first, then rows by index: by position alone the
                  // pinned header falls between rows scrolled past it.
                  child: FocusTraversalGroup(
                    policy: OrderedTraversalPolicy(),
                    child: CustomScrollView(
                      controller: _paged ? _scroll : null,
                      semanticChildCount: items.length,
                      slivers: [
                        // Inside the scroll view: its semantics node must not
                        // come between the table and the rows.
                        SliverSemantics(
                          container: true,
                          explicitChildNodes: true,
                          role: SemanticsRole.table,
                          sliver: SliverMainAxisGroup(
                            slivers: [
                              _PinnedRowSliver(
                                child: FocusTraversalOrder(order: const NumericFocusOrder(0), child: headerRow),
                              ),
                              SliverList.builder(
                                // Indexed inside the row, or the index gets a
                                // node of its own between the table and the row.
                                addSemanticIndexes: false,
                                itemCount: items.length,
                                itemBuilder: (context, index) => FocusTraversalOrder(
                                  order: NumericFocusOrder(index + 1.0),
                                  child: buildRow(index, indexed: true),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (totalsRow != null) table(totalsRow),
              ],
            ),
          );
        } else {
          tableBody = table(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                headerRow,
                ...List.generate(items.length, buildRow),
                ?totalsRow,
              ],
            ),
          );
        }

        final scroller = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: tableWidth, child: tableBody),
        );

        return Container(
          decoration: decoration,
          clipBehavior: Clip.antiAlias,
          child: footer == null
              ? scroller
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: scroller),
                    Padding(padding: rowPadding, child: footer),
                  ],
                ),
        );
      },
    );
  }
}

/// [PinnedHeaderSliver] without the semantics node it wraps its child in, which
/// would sit between a table and its header row.
class _PinnedRowSliver extends SingleChildRenderObjectWidget {
  const _PinnedRowSliver({super.child});

  @override
  RenderSliver createRenderObject(BuildContext context) => _RenderPinnedRowSliver();
}

class _RenderPinnedRowSliver extends RenderSliverSingleBoxAdapter {
  @override
  double childMainAxisPosition(RenderBox child) => 0.0;

  @override
  void performLayout() {
    child!.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    final extent = child!.size.height;
    final paintExtent = math.max(0.0, math.min(extent, constraints.remainingPaintExtent - constraints.overlap));
    geometry = SliverGeometry(
      scrollExtent: extent,
      paintOrigin: constraints.overlap,
      paintExtent: paintExtent,
      layoutExtent: (extent - constraints.scrollOffset).clamp(0.0, paintExtent),
      maxPaintExtent: extent,
      maxScrollObstructionExtent: extent,
      cacheExtent: calculateCacheOffset(constraints, from: 0.0, to: extent),
      hasVisualOverflow: true,
    );
  }
}
