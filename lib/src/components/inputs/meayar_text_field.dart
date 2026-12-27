import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/icons/meayar_icons.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/utils/content_direction.dart';
import '../../core/widgets/meayar_field_button.dart';
import '../../core/widgets/meayar_tap_target.dart';
import 'meayar_form_field_wrapper.dart';
import '../../core/localization/meayar_localizations.dart';

/// Official MEAYAR Input / Text Field widget.
/// Conforms to Syrian design guidelines:
/// - Label with optional mandatory (*) indicator
/// - Semantic helper and error texts
/// - Direction-aware typing with [forceLtrContent] for phone numbers, IBANs, URLs, etc.
/// - Leading and trailing icon slots
/// - Optional length counter, unit [suffixText] and clear button (search)
///
/// Left-to-right content ([forceLtrContent], or [keyboardType]
/// [TextInputType.emailAddress]) also orders the icons left to right: in a
/// right-to-left layout [leading] sits on the left beside the text and
/// [trailing] on the right. Label, helper and error keep the app direction.
class MeayarTextField extends StatefulWidget {
  const MeayarTextField({
    super.key,
    this.controller,
    this.initialValue,
    this.onChanged,
    this.label,
    this.isMandatory = false,
    this.placeholder,
    this.helperText,
    this.errorMessage,
    this.isError = false,
    this.enabled = true,
    this.readOnly = false,
    this.forceLtrContent = false,
    this.obscureText = false,
    this.leading,
    this.trailing,
    this.keyboardType,
    this.textInputAction,
    this.focusNode,
    this.onSubmitted,
    this.maxLines = 1,
    this.minLines,
    this.borderRadius,
    this.validator,
    this.onSaved,
    this.inputFormatters,
    this.maxLength,
    this.autofillHints,
    this.autofocus = false,
    this.suffixText,
    this.showClearButton = false,
    this.textAlign = TextAlign.start,
  });

  final TextEditingController? controller;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final String? label;
  final bool isMandatory;
  final String? placeholder;
  final String? helperText;
  final String? errorMessage;
  final bool isError;
  final bool enabled;
  final bool readOnly;
  final bool forceLtrContent;
  final bool obscureText;
  final Widget? leading;
  final Widget? trailing;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final FocusNode? focusNode;
  final ValueChanged<String>? onSubmitted;
  final int? maxLines;
  final int? minLines;
  final BorderRadius? borderRadius;

  /// Validates the current text inside an enclosing [Form]. The returned
  /// message is shown under the field unless [errorMessage] is set.
  final FormFieldValidator<String>? validator;

  /// Receives the current text on [FormState.save].
  final FormFieldSetter<String>? onSaved;

  final List<TextInputFormatter>? inputFormatters;

  /// Stops typing at this many characters and shows a counter under the field.
  /// A letter with its harakat counts as one character.
  final int? maxLength;

  final Iterable<String>? autofillHints;
  final bool autofocus;

  /// Unit shown after the value, such as `ل.س`. It stays visible while the
  /// field is empty.
  final String? suffixText;

  /// Shows a button that empties the field while it has text, calling
  /// [onChanged] with an empty string. For search boxes.
  final bool showClearButton;

  final TextAlign textAlign;

  @override
  State<MeayarTextField> createState() => _MeayarTextFieldState();
}

class _MeayarTextFieldState extends State<MeayarTextField> {
  FocusNode? _internalFocusNode;
  FocusNode get _effectiveFocusNode => widget.focusNode ?? (_internalFocusNode ??= FocusNode());
  bool _isFocused = false;
  TextEditingController? _internalController;
  TextEditingController get _effectiveController =>
      widget.controller ?? (_internalController ??= TextEditingController(text: widget.initialValue));

  @override
  void initState() {
    super.initState();
    _effectiveFocusNode.addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant MeayarTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller == null && oldWidget.controller != null) {
      _internalController?.dispose();
      _internalController = TextEditingController.fromValue(oldWidget.controller!.value);
    }
    if (widget.focusNode != oldWidget.focusNode) {
      (oldWidget.focusNode ?? _internalFocusNode)?.removeListener(_handleFocusChange);
      _effectiveFocusNode.addListener(_handleFocusChange);
    }
  }

  @override
  void dispose() {
    _effectiveFocusNode.removeListener(_handleFocusChange);
    _internalFocusNode?.dispose();
    _internalController?.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted) {
      setState(() {
        _isFocused = _effectiveFocusNode.hasFocus;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      enabled: widget.enabled,
      validator: widget.validator == null ? null : (_) => widget.validator!(_effectiveController.text),
      onSaved: widget.onSaved == null ? null : (_) => widget.onSaved!(_effectiveController.text),
      builder: _buildField,
    );
  }

  Widget _buildField(FormFieldState<String> field) {
    final context = field.context;
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;

    final errorMessage = widget.errorMessage?.isNotEmpty == true ? widget.errorMessage : field.errorText;
    final isError = widget.isError || field.hasError;
    final hasError = isError || (errorMessage != null && errorMessage.isNotEmpty);

    Color borderColor;
    double borderWidth;

    if (!widget.enabled) {
      borderColor = colors.borderSubtle;
      borderWidth = 1.0;
    } else if (hasError) {
      borderColor = colors.borderError;
      borderWidth = 1.5;
    } else if (_isFocused) {
      borderColor = colors.borderFocus;
      borderWidth = 1.5;
    } else {
      borderColor = colors.borderDefault;
      borderWidth = 1.0;
    }

    final effectiveRadius = widget.borderRadius ?? meayar.shapes.small;

    final ltrContent = widget.forceLtrContent || widget.keyboardType == TextInputType.emailAddress;
    final direction = ltrContent ? TextDirection.ltr : Directionality.of(context);
    final controller = _effectiveController;
    final localizations = MeayarLocalizations.of(context);

    final suffix = widget.suffixText;
    // An Arabic unit reads after the number, which is its left even when the
    // number itself is typed left to right.
    final suffixFirst = suffix != null && ltrContent && contentDirection(suffix) == TextDirection.rtl;
    // Padded on the side away from the input, which has its own padding.
    final padSuffixLeft = suffixFirst || direction == TextDirection.rtl;
    final suffixWidget = suffix == null
        ? null
        : Padding(
            padding: EdgeInsets.only(left: padSuffixLeft ? 12.0 : 0.0, right: padSuffixLeft ? 0.0 : 12.0),
            // Announced with the field's name instead.
            child: ExcludeSemantics(
              child: Text(
                suffix,
                textDirection: contentDirection(suffix),
                style: typography.textSm.copyWith(
                  color: widget.enabled ? colors.textSecondary : colors.textDisabled,
                ),
              ),
            ),
          );

    final semanticLabel = [
      if (widget.label != null) widget.label!,
      if (widget.label != null && widget.isMandatory) '(${localizations.requiredLabel})',
      ?suffix,
    ].join(' ');

    Widget slot(Widget child, {required bool isLeading}) {
      // A field button reaches the edge: it brings its own space around the icon.
      final side = child is MeayarFieldButton ? 0.0 : 12.0;
      return Padding(
        padding: EdgeInsetsDirectional.only(start: isLeading ? side : 0.0, end: isLeading ? 0.0 : side)
            .resolve(direction),
        child: IconTheme(
          data: IconThemeData(
            color: widget.enabled ? colors.iconSecondary : colors.iconDisabled,
            size: 20.0,
          ),
          child: child,
        ),
      );
    }

    return MeayarFormFieldWrapper(
      label: widget.label,
      isMandatory: widget.isMandatory,
      helperText: widget.helperText,
      errorMessage: errorMessage,
      isError: isError,
      enabled: widget.enabled,
      labelledByChild: true,
      counter: widget.maxLength == null
          ? null
          : ValueListenableBuilder(
              valueListenable: controller,
              builder: (context, value, _) {
                final length = value.text.characters.length;
                return Semantics(
                  container: true,
                  label: localizations.countOf(length, widget.maxLength!),
                  child: ExcludeSemantics(
                    child: Text(
                      '$length/${widget.maxLength}',
                      textDirection: TextDirection.ltr,
                      style: typography.textXs.copyWith(
                        color: widget.enabled ? colors.textSecondary : colors.textDisabled,
                      ),
                    ),
                  ),
                );
              },
            ),
      child: MeayarTapTarget(border: 1.5, child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: widget.enabled ? colors.backgroundSubtle : colors.backgroundDisabled,
          borderRadius: effectiveRadius,
          border: Border.all(color: borderColor, width: borderWidth),
        ),
        child: Row(
          textDirection: direction,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (widget.leading != null) slot(widget.leading!, isLeading: true),
            if (suffixFirst) suffixWidget!,
            Expanded(
              child: Directionality(
                textDirection: direction,
                child: MergeSemantics(child: Semantics(
                  label: semanticLabel.isEmpty ? null : semanticLabel,
                  child: TextFormField(
                  controller: controller,
                  focusNode: _effectiveFocusNode,
                  autofocus: widget.autofocus,
                  autofillHints: widget.enabled ? widget.autofillHints : null,
                  inputFormatters: widget.inputFormatters,
                  maxLength: widget.maxLength,
                  // The counter is drawn under the box instead.
                  buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                  textAlign: widget.textAlign,
                  onChanged: (value) {
                    field.didChange(value);
                    widget.onChanged?.call(value);
                  },
                  onFieldSubmitted: widget.onSubmitted,
                  enabled: widget.enabled,
                  readOnly: widget.readOnly,
                  obscureText: widget.obscureText,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  maxLines: widget.obscureText ? 1 : widget.maxLines,
                  minLines: widget.minLines,
                  style: typography.textSm.copyWith(
                    color: widget.enabled ? colors.textPrimary : colors.textDisabled,
                  ),
                  cursorColor: colors.borderFocus,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: widget.placeholder,
                    hintStyle: typography.textSm.copyWith(
                      color: widget.enabled ? colors.textTertiary : colors.textDisabled,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 12.0),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    fillColor: Colors.transparent,
                    filled: true,
                  ),
                ))),
              ),
            ),
            if (!suffixFirst && suffixWidget != null) suffixWidget,
            if (widget.showClearButton && widget.enabled && !widget.readOnly)
              ValueListenableBuilder(
                valueListenable: controller,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : slot(
                        MeayarFieldButton(
                          icon: MeayarIcons.close,
                          label: localizations.clearLabel,
                          onPressed: () {
                            controller.clear();
                            field.didChange('');
                            widget.onChanged?.call('');
                            _effectiveFocusNode.requestFocus();
                          },
                        ),
                        isLeading: false,
                      ),
              ),
            if (widget.trailing != null) slot(widget.trailing!, isLeading: false),
          ],
        ),
      )),
    );
  }
}
