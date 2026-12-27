import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/icons/meayar_icons.dart';
import '../../core/localization/meayar_localizations.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/widgets/meayar_focus_ring.dart';
import '../../core/widgets/meayar_tap_target.dart';
import '../buttons/meayar_button.dart';
import '../controls/meayar_controls.dart';
import '../display/meayar_tag.dart';
import '../indicators/meayar_indicators.dart';
import '../navigation/meayar_top_app_bar.dart';
import 'meayar_form_field_wrapper.dart';
import 'meayar_text_field.dart';

/// One page of results of a [MeayarSearchSelect] search.
class MeayarSearchPage<T> {
  const MeayarSearchPage(this.items, {this.nextCursor});

  final List<T> items;

  /// The server's cursor for the following page, null on the last page.
  final String? nextCursor;
}

/// Returns the results for [query]. [cursor] is null for the first page, then
/// the previous page's [MeayarSearchPage.nextCursor].
typedef MeayarSearchCallback<T> = Future<MeayarSearchPage<T>> Function(String query, String? cursor);

/// A select whose options come from an asynchronous search, for lists too long
/// for [MeayarSelect] such as people or units.
///
/// From 1024 logical pixels of window width the search opens in a panel next to
/// the field, below that on a full page. Typing is debounced by [debounce], and
/// the answer to an older query never replaces a newer one. While a page has a
/// [MeayarSearchPage.nextCursor], a "load more" button follows the results.
///
/// The selection is owned by the caller: pass it back in [selectedItem] or
/// [selectedItems] from [onSelected] or [onSelectionChanged]. Items are
/// compared with `==`, so [T] must override it if the server returns new
/// objects for the same record.
///
/// Keyboard: Enter or Space opens the search, the up and down arrows move
/// between the results, Enter selects, Escape closes.
class MeayarSearchSelect<T> extends StatefulWidget {
  /// Selects one item and closes the search.
  const MeayarSearchSelect({
    super.key,
    required this.search,
    required this.itemLabel,
    required this.selectedItem,
    required ValueChanged<T> this.onSelected,
    this.itemBuilder,
    this.searchErrorMessage,
    this.debounce = const Duration(milliseconds: 300),
    this.label,
    this.isMandatory = false,
    this.placeholder,
    this.helperText,
    this.errorMessage,
    this.isError = false,
    this.enabled = true,
    this.leading,
    this.borderRadius,
    this.validator,
    this.onSaved,
  })  : multiple = false,
        selectedItems = const [],
        onSelectionChanged = null,
        _itemsValidator = null,
        _itemsOnSaved = null;

  /// Selects any number of items, shown as removable chips. The search stays
  /// open until "done", and the selection is kept across searches.
  const MeayarSearchSelect.multiple({
    super.key,
    required this.search,
    required this.itemLabel,
    required this.selectedItems,
    required ValueChanged<List<T>> this.onSelectionChanged,
    this.itemBuilder,
    this.searchErrorMessage,
    this.debounce = const Duration(milliseconds: 300),
    this.label,
    this.isMandatory = false,
    this.placeholder,
    this.helperText,
    this.errorMessage,
    this.isError = false,
    this.enabled = true,
    this.leading,
    this.borderRadius,
    FormFieldValidator<List<T>>? validator,
    FormFieldSetter<List<T>>? onSaved,
  })  : multiple = true,
        selectedItem = null,
        onSelected = null,
        validator = null,
        onSaved = null,
        _itemsValidator = validator,
        _itemsOnSaved = onSaved;

  final MeayarSearchCallback<T> search;

  /// Text of an item in the field, on its chip and, without an [itemBuilder],
  /// in the results.
  final String Function(T) itemLabel;

  /// Content of a result row, e.g. a name with its unit. The row's selection
  /// mark is drawn around it.
  final Widget Function(BuildContext context, T item)? itemBuilder;

  final bool multiple;
  final T? selectedItem;
  final ValueChanged<T>? onSelected;
  final List<T> selectedItems;
  final ValueChanged<List<T>>? onSelectionChanged;

  /// Turns a failed [search] into the message shown above the retry button, e.g.
  /// the server's own. Defaults to [MeayarLocalizations.searchError].
  final String Function(Object error)? searchErrorMessage;

  /// Pause in typing after which [search] runs.
  final Duration debounce;

  final String? label;
  final bool isMandatory;
  final String? placeholder;
  final String? helperText;
  final String? errorMessage;
  final bool isError;
  final bool enabled;
  final Widget? leading;
  final BorderRadius? borderRadius;

  /// Validates [selectedItem] inside an enclosing [Form]; with
  /// [MeayarSearchSelect.multiple] the validator passed there receives
  /// [selectedItems]. The message is shown unless [errorMessage] is set.
  /// [FormState.reset] clears the message but not the selection.
  final FormFieldValidator<T>? validator;

  /// Receives [selectedItem] on [FormState.save].
  final FormFieldSetter<T>? onSaved;

  final FormFieldValidator<List<T>>? _itemsValidator;
  final FormFieldSetter<List<T>>? _itemsOnSaved;

  @override
  State<MeayarSearchSelect<T>> createState() => _MeayarSearchSelectState<T>();
}

class _MeayarSearchSelectState<T> extends State<MeayarSearchSelect<T>> {
  final _boxKey = GlobalKey();
  final _triggerFocus = FocusNode();

  List<T> get _selection => widget.multiple ? widget.selectedItems : [?widget.selectedItem];

  @override
  void dispose() {
    _triggerFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final validates = widget.multiple ? widget._itemsValidator != null : widget.validator != null;
    final saves = widget.multiple ? widget._itemsOnSaved != null : widget.onSaved != null;
    return FormField<List<T>>(
      enabled: widget.enabled,
      validator: !validates
          ? null
          : (_) => widget.multiple
              ? widget._itemsValidator!(widget.selectedItems)
              : widget.validator!(widget.selectedItem),
      onSaved: !saves
          ? null
          : (_) => widget.multiple
              ? widget._itemsOnSaved!(widget.selectedItems)
              : widget.onSaved!(widget.selectedItem),
      builder: _buildField,
    );
  }

  Widget _buildField(FormFieldState<List<T>> field) {
    final context = field.context;
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;
    final strings = MeayarLocalizations.of(context);
    final enabled = widget.enabled;
    final selection = _selection;

    final message = widget.errorMessage?.isNotEmpty == true ? widget.errorMessage : field.errorText;
    final invalid = widget.isError || field.hasError;
    final hasError = invalid || (message != null && message.isNotEmpty);
    final radius = widget.borderRadius ?? meayar.shapes.small;
    final text = widget.multiple || widget.selectedItem == null
        ? null
        : widget.itemLabel(widget.selectedItem as T);
    final iconColor = enabled ? colors.iconSecondary : colors.iconDisabled;

    final trigger = MergeSemantics(child: Semantics(
      button: true,
      enabled: enabled,
      label: widget.label == null || !widget.isMandatory
          ? widget.label
          : '${widget.label} (${strings.requiredLabel})',
      child: MeayarFocusRing(borderRadius: radius, child: InkWell(
        focusNode: _triggerFocus,
        onTap: enabled ? () => _open(field) : null,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44.0),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: Row(children: [
              if (widget.leading != null) ...[
                IconTheme(data: IconThemeData(color: iconColor, size: 20.0), child: widget.leading!),
                const SizedBox(width: 8.0),
              ],
              Expanded(
                child: Text(
                  text ?? widget.placeholder ?? strings.selectPlaceholder,
                  style: typography.textSm.copyWith(
                    color: !enabled
                        ? colors.textDisabled
                        : text != null
                            ? colors.textPrimary
                            : colors.textTertiary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(MeayarIcons.search, color: iconColor, size: 20.0),
            ]),
          ),
        ),
      )),
    ));

    return MeayarFormFieldWrapper(
      label: widget.label,
      isMandatory: widget.isMandatory,
      helperText: widget.helperText,
      errorMessage: message,
      isError: invalid,
      enabled: enabled,
      labelledByChild: true,
      child: MeayarTapTarget(child: Container(
        key: _boxKey,
        decoration: BoxDecoration(
          color: enabled ? colors.backgroundSubtle : colors.backgroundDisabled,
          borderRadius: radius,
          border: Border.all(
            color: !enabled
                ? colors.borderSubtle
                : hasError
                    ? colors.borderError
                    : colors.borderDefault,
            width: hasError ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.multiple && selection.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(8.0, 4.0, 8.0, 0.0),
                child: _chips<T>(
                  selection,
                  widget.itemLabel,
                  strings.removeItemLabel,
                  !enabled ? null : (T item) => _remove(field, item),
                ),
              ),
            trigger,
          ],
        ),
      )),
    );
  }

  void _change(FormFieldState<List<T>> field, List<T> items) {
    if (widget.multiple) {
      widget.onSelectionChanged!(items);
    } else {
      widget.onSelected!(items.single);
    }
    // Tell the form only after the caller has rebuilt: a Form that autovalidates
    // runs the validator at once, and it reads the selection from the widget.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (field.mounted) field.didChange(items);
      })
      ..ensureVisualUpdate();
  }

  void _remove(FormFieldState<List<T>> field, T item) {
    // The focused chip is about to disappear.
    if (FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
      _triggerFocus.requestFocus();
    }
    _change(field, [for (final other in widget.selectedItems) if (other != item) other]);
  }

  void _open(FormFieldState<List<T>> field) {
    final navigator = Navigator.of(context, rootNavigator: true);
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final meayar = context.meayar;
    final direction = Directionality.of(context);
    final strings = MeayarLocalizations.of(context);
    final title = widget.label ?? widget.placeholder ?? strings.searchPlaceholder;

    Widget inherit(Widget child) => themes.wrap(
          MeayarTheme(data: meayar, child: Directionality(textDirection: direction, child: child)),
        );
    final isPage = MediaQuery.sizeOf(context).width < 1024;
    final picker = _SearchPicker<T>(
      select: widget,
      strings: strings,
      // On a full page "done" sits in the app bar, clear of the keyboard.
      doneBelow: widget.multiple && !isPage,
      selection: () => mounted ? _selection : const [],
      onChanged: (items) {
        if (mounted) _change(field, items);
      },
    );

    if (isPage) {
      navigator.push(MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => inherit(Scaffold(
          appBar: MeayarTopAppBar(
            title: title,
            backTooltip: strings.backTooltip,
            onNavigationPressed: () => Navigator.pop(context),
            actions: [
              if (widget.multiple)
                MeayarButton(
                  text: strings.doneLabel,
                  variant: MeayarButtonVariant.ghost,
                  onPressed: () => Navigator.pop(context),
                ),
            ],
          ),
          body: SafeArea(child: picker),
        )),
      ));
      return;
    }

    final box = _boxKey.currentContext!.findRenderObject()! as RenderBox;
    final anchor = MatrixUtils.transformRect(
      box.getTransformTo(navigator.overlay!.context.findRenderObject()),
      Offset.zero & box.size,
    );
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: strings.closeLabel,
      barrierColor: Colors.transparent,
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 120),
      pageBuilder: (context, _, _) => inherit(CustomSingleChildLayout(
        // With chips the panel covers the field: it lists them itself, and the
        // field grows under it as items are chosen.
        delegate: _PanelLayout(anchor, direction, coversField: widget.multiple),
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: title,
          child: Material(
            color: meayar.colors.backgroundSurface,
            elevation: 4.0,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: meayar.shapes.medium,
              side: BorderSide(color: meayar.colors.borderDefault),
            ),
            child: picker,
          ),
        ),
      )),
    );
  }
}

Widget _chips<T>(List<T> items, String Function(T) label, String removeLabel, ValueChanged<T>? onRemove) {
  return Wrap(
    spacing: 8.0,
    children: [
      for (final item in items)
        MeayarTag(
          text: label(item),
          size: MeayarTagSize.large,
          trailing: onRemove == null ? null : Icon(MeayarIcons.close, semanticLabel: removeLabel),
          onTap: onRemove == null ? null : () => onRemove(item),
        ),
    ],
  );
}

/// Places the desktop panel downwards from the field, or upwards when there is
/// no room.
class _PanelLayout extends SingleChildLayoutDelegate {
  const _PanelLayout(this.anchor, this.direction, {required this.coversField});

  final Rect anchor;
  final TextDirection direction;
  final bool coversField;

  /// The panel's top edge when it opens downwards, its bottom edge otherwise.
  double get _top => coversField ? anchor.top : anchor.bottom + 4.0;
  double get _bottom => coversField ? anchor.bottom : anchor.top - 4.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final screen = constraints.biggest;
    final room = math.max(screen.height - _top, _bottom) - 8.0;
    return BoxConstraints.tightFor(
      width: math.min(math.max(anchor.width, 360.0), screen.width - 16.0),
      height: math.min(math.max(room, 240.0), math.min(420.0, screen.height - 16.0)),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final y = _top + childSize.height <= size.height - 8.0 ? _top : _bottom - childSize.height;
    final x = direction == TextDirection.rtl ? anchor.right - childSize.width : anchor.left;
    return Offset(
      x.clamp(8.0, size.width - childSize.width - 8.0),
      y.clamp(8.0, size.height - childSize.height - 8.0),
    );
  }

  @override
  bool shouldRelayout(_PanelLayout old) =>
      anchor != old.anchor || direction != old.direction || coversField != old.coversField;
}

enum _Phase { loading, failed, ready, loadingMore, moreFailed }

/// The search box and results, shared by the panel and the full page.
class _SearchPicker<T> extends StatefulWidget {
  const _SearchPicker({
    required this.select,
    required this.strings,
    required this.doneBelow,
    required this.selection,
    required this.onChanged,
  });

  final MeayarSearchSelect<T> select;
  final MeayarLocalizations strings;

  /// Whether the "done" button is drawn under the results.
  final bool doneBelow;

  /// Reads the caller's current selection, so it is never duplicated here.
  final List<T> Function() selection;
  final ValueChanged<List<T>> onChanged;

  @override
  State<_SearchPicker<T>> createState() => _SearchPickerState<T>();
}

class _SearchPickerState<T> extends State<_SearchPicker<T>> {
  final _searchFocus = FocusNode();

  /// Focuses the first row added by "load more", whose button it replaces.
  final _resumeFocus = FocusNode();
  int? _resumeAt;
  bool _moreFocused = false;

  Timer? _debounce;
  String _query = '';

  /// Bumped on every new query; answers for an older one are dropped.
  int _generation = 0;
  _Phase _phase = _Phase.loading;
  List<T> _items = [];
  String? _cursor;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _fetch(null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocus.dispose();
    _resumeFocus.dispose();
    super.dispose();
  }

  void _queryChanged(String text) {
    final query = text.trim();
    if (query == _query) return;
    _query = query;
    _generation++;
    _debounce?.cancel();
    _debounce = Timer(widget.select.debounce, () => _fetch(null));
    setState(() {
      _phase = _Phase.loading;
      _items = [];
      _cursor = null;
      _resumeAt = null;
    });
  }

  Future<void> _fetch(String? cursor) async {
    final generation = _generation;
    try {
      final page = await widget.select.search(_query, cursor);
      if (!mounted || generation != _generation) return;
      // The focused "load more" is about to move below the new rows.
      final resume = cursor != null && page.items.isNotEmpty && _moreFocused;
      if (resume) _moreFocused = false;
      setState(() {
        if (resume) _resumeAt = _items.length;
        _items = [..._items, ...page.items];
        _cursor = page.nextCursor;
        _phase = _Phase.ready;
      });
      if (resume) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _resumeFocus.requestFocus();
        });
      }
    } catch (error, stack) {
      // A bug in the search callback must not hide behind "could not load".
      if (error is Error) {
        FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'meayar_flutter'));
      }
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = error;
        _phase = cursor == null ? _Phase.failed : _Phase.moreFailed;
      });
    }
  }

  void _retry() {
    _searchFocus.requestFocus();
    setState(() => _phase = _Phase.loading);
    _fetch(null);
  }

  void _loadMore() {
    if (_phase == _Phase.loadingMore) return;
    setState(() => _phase = _Phase.loadingMore);
    _fetch(_cursor);
  }

  /// Enter in the search box skips the rest of the debounce.
  void _submit(String _) {
    _searchFocus.requestFocus();
    if (_debounce?.isActive ?? false) {
      _debounce!.cancel();
      _fetch(null);
    }
  }

  void _choose(T item) {
    if (!widget.select.multiple) {
      // Close first: the callback may navigate.
      Navigator.pop(context);
      widget.onChanged([item]);
      return;
    }
    final selected = widget.selection();
    _commit(selected.contains(item)
        ? [for (final other in selected) if (other != item) other]
        : [...selected, item]);
  }

  void _remove(T item) {
    if (FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
      _searchFocus.requestFocus();
    }
    _commit([for (final other in widget.selection()) if (other != item) other]);
  }

  void _commit(List<T> items) {
    widget.onChanged(items);
    setState(() {});
    // The owner may rebuild after this picker in the same frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final select = widget.select;
    final strings = widget.strings;
    final selected = widget.selection();

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            FocusManager.instance.primaryFocus?.nextFocus(),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            FocusManager.instance.primaryFocus?.previousFocus(),
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.pop(context),
      },
      child: FocusTraversalGroup(child: LayoutBuilder(builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (select.multiple && selected.isNotEmpty)
            ConstrainedBox(
              // Gives way to the search box and results when height is short.
              constraints: BoxConstraints(
                maxHeight: math.min(112.0, math.max(0.0, box.maxHeight - 128.0) / 2),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsetsDirectional.fromSTEB(12.0, 4.0, 12.0, 0.0),
                child: _chips<T>(selected, select.itemLabel, strings.removeItemLabel, _remove),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: MeayarTextField(
              focusNode: _searchFocus,
              placeholder: strings.searchPlaceholder,
              leading: const Icon(MeayarIcons.search),
              textInputAction: TextInputAction.search,
              onChanged: _queryChanged,
              onSubmitted: _submit,
            ),
          ),
          Expanded(child: FocusTraversalGroup(child: _results(selected))),
          if (widget.doneBelow)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: MeayarButton(
                text: strings.doneLabel,
                fullWidth: true,
                onPressed: () => Navigator.pop(context),
              ),
            ),
        ],
      ))),
    );
  }

  String get _errorText =>
      widget.select.searchErrorMessage?.call(_error!) ?? widget.strings.searchError;

  Widget _results(List<T> selected) {
    final colors = context.meayar.colors;
    final typography = context.meayar.typography;
    final strings = widget.strings;

    if (_phase == _Phase.loading) {
      return Semantics(
        label: strings.loadingLabel,
        liveRegion: true,
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 14.0),
          children: [
            for (var i = 0; i < 4; i++)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14.0),
                child: MeayarSkeleton(height: 20.0),
              ),
          ],
        ),
      );
    }

    final failed = _phase == _Phase.failed;
    if (failed || (_items.isEmpty && _cursor == null)) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(children: [
          Semantics(
            liveRegion: true,
            child: Text(
              failed ? _errorText : strings.searchNoResults,
              textAlign: TextAlign.center,
              style: typography.textSm.copyWith(color: failed ? colors.textError : colors.textSecondary),
            ),
          ),
          if (failed) ...[
            const SizedBox(height: 12.0),
            MeayarButton(
              text: strings.retryLabel,
              variant: MeayarButtonVariant.outlined,
              leading: const Icon(MeayarIcons.refresh),
              onPressed: _retry,
            ),
          ],
        ]),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: _items.length + (_cursor == null ? 0 : 1),
      itemBuilder: (context, index) => index < _items.length ? _row(index, selected) : _more(),
    );
  }

  Widget _row(int index, List<T> selected) {
    final select = widget.select;
    final colors = context.meayar.colors;
    final typography = context.meayar.typography;
    final item = _items[index];
    final isSelected = selected.contains(item);

    return MergeSemantics(child: Semantics(
      button: select.multiple ? null : true,
      checked: select.multiple ? isSelected : null,
      selected: select.multiple ? null : isSelected,
      child: MeayarFocusRing(inset: true, child: InkWell(
        focusNode: index == _resumeAt ? _resumeFocus : null,
        onTap: () => _choose(item),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: 48.0 + Theme.of(context).visualDensity.baseSizeAdjustment.dy,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
            child: Row(children: [
              if (select.multiple) ...[
                // Only the picture of a checkbox: the whole row is the control.
                SizedBox.square(
                  dimension: 20.0,
                  child: ExcludeSemantics(child: ExcludeFocus(child: IgnorePointer(
                    child: MeayarCheckbox(value: isSelected, onChanged: (_) {}),
                  ))),
                ),
                const SizedBox(width: 10.0),
              ],
              Expanded(
                child: select.itemBuilder?.call(context, item) ??
                    Text(
                      select.itemLabel(item),
                      style: (isSelected ? typography.textSmBold : typography.textSm).copyWith(
                        color: isSelected ? colors.textBrand : colors.textPrimary,
                      ),
                    ),
              ),
              if (!select.multiple && isSelected) ...[
                const SizedBox(width: 8.0),
                Icon(MeayarIcons.check, size: 16.0, color: colors.iconBrand),
              ],
            ]),
          ),
        ),
      )),
    ));
  }

  Widget _more() {
    final strings = widget.strings;
    final failed = _phase == _Phase.moreFailed;
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (failed)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Text(
                _errorText,
                textAlign: TextAlign.center,
                style: context.meayar.typography.textSm.copyWith(color: context.meayar.colors.textError),
              ),
            ),
          ),
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          onFocusChange: (focused) => _moreFocused = focused,
          // Stays enabled while loading so that it keeps the keyboard focus.
          child: MeayarButton(
            text: failed ? strings.retryLabel : strings.loadMoreLabel,
            variant: MeayarButtonVariant.outlined,
            fullWidth: true,
            leading: _phase == _Phase.loadingMore
                ? MeayarSpinner(size: MeayarSpinnerSize.sm, color: context.meayar.colors.textBrand)
                : null,
            onPressed: _loadMore,
          ),
        ),
      ]),
    );
  }
}
