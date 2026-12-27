// Internal to the calendar, date picker and time picker; not exported.
import 'package:material_ui/material_ui.dart';
import '../../core/icons/meayar_icons.dart';
import '../../core/localization/meayar_localizations.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/utils/form_field_sync.dart';
import '../../core/widgets/meayar_focus_ring.dart';
import '../../core/widgets/meayar_tap_target.dart';
import '../inputs/meayar_text_field.dart';

/// [date] kept within the days [first] to [last]; unchanged when inside them.
DateTime meayarClampDate(DateTime date, DateTime? first, DateTime? last) {
  final day = DateUtils.dateOnly(date);
  if (first != null && day.isBefore(DateUtils.dateOnly(first))) {
    return DateUtils.dateOnly(first);
  }
  if (last != null && day.isAfter(DateUtils.dateOnly(last))) {
    return DateUtils.dateOnly(last);
  }
  return date;
}

/// Typed text with Arabic-Indic and Persian digits as ASCII, without bidi marks.
String meayarAsciiDigits(String text) => text
    .replaceAll(RegExp('[\u061C\u200E\u200F]'), '')
    .replaceAllMapped(RegExp('[٠-٩۰-۹]'), (m) {
      final code = m[0]!.codeUnitAt(0);
      return '${code - (code >= 0x6F0 ? 0x6F0 : 0x660)}';
    })
    .trim();

/// A 36px icon button (48px hit area) inside a 44px field.
class MeayarFieldIconButton extends StatelessWidget {
  const MeayarFieldIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.meayar.colors;
    return MeayarHitSlop(
      maxStart: 6.0,
      maxEnd: 6.0,
      child: MeayarFocusRing(
        borderRadius: BorderRadius.circular(18.0),
        inset: true,
        child: IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 36.0, height: 36.0),
          style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          iconSize: 20.0,
          color: colors.iconSecondary,
          disabledColor: colors.iconDisabled,
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon),
        ),
      ),
    );
  }
}

/// What a typed text stands for: a value (null when empty) or why it is wrong.
typedef MeayarEntry<T> = ({T? value, String? error});

/// A form field whose value is typed as left-to-right text.
///
/// The value stays controlled by the parent. A wrong entry never reaches
/// [onChanged]; its message shows on submit, focus loss or [FormState.validate],
/// which it fails.
class MeayarTypedField<T> extends StatefulWidget {
  const MeayarTypedField({
    super.key,
    required this.value,
    required this.format,
    required this.parse,
    required this.onChanged,
    required this.onCleared,
    required this.invalidMessage,
    required this.leading,
    required this.validator,
    required this.onSaved,
    required this.autovalidateMode,
    required this.label,
    required this.isMandatory,
    required this.placeholder,
    required this.helperText,
    required this.errorMessage,
    required this.isError,
    required this.enabled,
  });

  final T? value;
  final String Function(T value) format;

  /// Reads a non-empty text.
  final MeayarEntry<T> Function(String text) parse;
  final ValueChanged<T> onChanged;

  /// Adds a clear button and lets the text be erased.
  final VoidCallback? onCleared;

  /// Shown when a value that cannot be cleared is erased.
  final String invalidMessage;

  /// Builds the leading slot; `pick` sets a value chosen outside the keyboard.
  final Widget Function(ValueChanged<T> pick) leading;
  final FormFieldValidator<T>? validator;
  final FormFieldSetter<T>? onSaved;
  final AutovalidateMode? autovalidateMode;
  final String? label;
  final bool isMandatory;
  final String placeholder;
  final String? helperText;
  final String? errorMessage;
  final bool isError;
  final bool enabled;

  @override
  State<MeayarTypedField<T>> createState() => _MeayarTypedFieldState<T>();
}

class _MeayarTypedFieldState<T> extends State<MeayarTypedField<T>> {
  late final _controller = TextEditingController(text: _format(widget.value));
  final _focusNode = FocusNode();
  bool _showError = false;

  String _format(T? value) => value == null ? '' : widget.format(value);

  MeayarEntry<T> get _entry {
    final text = _controller.text;
    final value = widget.value;
    if (value != null && text == widget.format(value)) {
      return (value: value, error: null);
    }
    if (text.trim().isEmpty) {
      final erasable = value == null || widget.onCleared != null;
      return (value: null, error: erasable ? null : widget.invalidMessage);
    }
    return widget.parse(text);
  }

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant MeayarTypedField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final valueChanged = widget.value != oldWidget.value;
    final old = oldWidget.value;
    final reformatted = !valueChanged &&
        old != null &&
        _controller.text == oldWidget.format(old) &&
        _controller.text != _format(widget.value);
    if (!valueChanged && !reformatted) return;
    // After the frame: changing the text notifies the enclosing Form.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final entry = _entry;
      // Keep what is being typed when it already stands for the new value.
      if (!reformatted && entry.error == null && entry.value == widget.value) return;
      setState(() {
        _showError = false;
        _controller.text = _format(widget.value);
      });
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted && !_focusNode.hasFocus) setState(_finishEntry);
  }

  /// Tidies a good text and reveals what is wrong with a bad one.
  void _finishEntry() {
    var entry = _entry;
    if (entry.error == null) {
      _controller.text = _format(entry.value);
    } else if (_controller.text.trim().isEmpty) {
      _controller.text = _format(widget.value);
    }
    entry = _entry;
    _showError = entry.error != null;
  }

  void _handleChanged(FormFieldState<T> field) {
    final entry = _entry;
    setState(() => _showError = false);
    if (entry.error != null) return;
    final value = entry.value;
    if (value == null) {
      if (widget.value != null) widget.onCleared?.call();
    } else if (value != widget.value) {
      widget.onChanged(value);
    }
    field.didChange(value);
  }

  void _pick(FormFieldState<T> field, T value) {
    setState(() {
      _showError = false;
      _controller.text = widget.format(value);
    });
    widget.onChanged(value);
    didChangeNextFrame(field, value);
  }

  @override
  Widget build(BuildContext context) {
    return FormField<T>(
      initialValue: widget.value,
      enabled: widget.enabled,
      autovalidateMode: widget.autovalidateMode,
      validator: (_) {
        final entry = _entry;
        return entry.error ?? widget.validator?.call(entry.value);
      },
      onSaved: widget.onSaved == null ? null : (_) => widget.onSaved!(_entry.value),
      onReset: () => setState(() {
        _showError = false;
        _controller.text = _format(widget.value);
      }),
      builder: (field) {
        final typingError = _showError ? _entry.error : null;
        return MeayarTextField(
          controller: _controller,
          focusNode: _focusNode,
          onChanged: (_) => _handleChanged(field),
          onSubmitted: (_) => setState(_finishEntry),
          label: widget.label,
          isMandatory: widget.isMandatory,
          placeholder: widget.placeholder,
          helperText: widget.helperText,
          errorMessage: widget.errorMessage?.isNotEmpty == true
              ? widget.errorMessage
              : typingError ?? field.errorText,
          isError: widget.isError || field.hasError || typingError != null,
          enabled: widget.enabled,
          forceLtrContent: true,
          keyboardType: TextInputType.datetime,
          leading: widget.leading((value) => _pick(field, value)),
          trailing: widget.onCleared == null || !widget.enabled || _controller.text.isEmpty
              ? null
              : MeayarFieldIconButton(
                  icon: MeayarIcons.close,
                  tooltip: MeayarLocalizations.of(context).clearFieldLabel,
                  onPressed: () {
                    setState(() {
                      _showError = false;
                      _controller.clear();
                    });
                    widget.onCleared!();
                    field.didChange(null);
                  },
                ),
        );
      },
    );
  }
}
