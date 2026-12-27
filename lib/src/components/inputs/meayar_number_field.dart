import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/icons/meayar_icons.dart';
import '../../core/localization/meayar_localizations.dart';
import '../../core/widgets/meayar_field_button.dart';
import 'meayar_text_field.dart';

/// Number input with step buttons, for scores such as 0 to 10 by halves.
///
/// Arrow up and down step too. Arabic-Indic and Persian digits are accepted and
/// shown as Latin digits. [onChanged], [validator] and [onSaved] get what was
/// entered brought inside [min]..[max] and onto [step] (null when empty). The
/// text shows that number at once above [max], otherwise on leaving the field.
/// A [value] given by the app is shown unchanged.
class MeayarNumberField extends StatefulWidget {
  const MeayarNumberField({
    super.key,
    this.value,
    this.onChanged,
    this.min,
    this.max,
    this.step = 1,
    this.label,
    this.isMandatory = false,
    this.helperText,
    this.errorMessage,
    this.enabled = true,
    this.suffixText,
    this.focusNode,
    this.autofocus = false,
    this.validator,
    this.onSaved,
  })  : assert(step > 0),
        assert(min == null || max == null || min <= max);

  final num? value;
  final ValueChanged<num?>? onChanged;
  final num? min;
  final num? max;

  /// Distance between allowed numbers, counted from [min] (or zero). Its
  /// decimals are how many can be typed: 1 means whole numbers only.
  final num step;

  final String? label;
  final bool isMandatory;
  final String? helperText;
  final String? errorMessage;
  final bool enabled;

  /// Unit shown after the number, such as `ل.س`.
  final String? suffixText;
  final FocusNode? focusNode;
  final bool autofocus;
  final FormFieldValidator<num>? validator;
  final FormFieldSetter<num>? onSaved;

  @override
  State<MeayarNumberField> createState() => _MeayarNumberFieldState();
}

class _MeayarNumberFieldState extends State<MeayarNumberField> {
  late num? _value = widget.value;
  late String _text = _format(_value);
  late final _controller = TextEditingController(text: _text)..addListener(_handleText);
  FormFieldState<num>? _field;

  @override
  void didUpdateWidget(covariant MeayarNumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // An echo of what was just reported must not rewrite half typed text.
    if (widget.value != oldWidget.value && widget.value != _value) {
      _value = widget.value;
      _writeNextFrame();
    }
  }

  /// Writing the text notifies an enclosing Form, which may not happen during a
  /// build or in the middle of its reset.
  void _writeNextFrame() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) _write(_format(_value));
      })
      ..ensureVisualUpdate();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Sets the text without treating it as input.
  void _write(String text) {
    _text = text;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  // Typing and Form.reset; selection changes leave the text equal.
  void _handleText() {
    if (_controller.text == _text) return;
    _text = _controller.text;
    final typed = num.tryParse(_text);
    _report(typed == null ? null : _normalize(typed));
  }

  void _report(num? value) {
    if (value == _value) return;
    _value = value;
    _field?.didChange(value);
    widget.onChanged?.call(value);
  }

  int get _decimals {
    var decimals = 0;
    for (final number in [widget.step, widget.min ?? 0]) {
      while (decimals < 6 && (number * math.pow(10, decimals) % 1).abs() > 1e-9) {
        decimals++;
      }
    }
    return decimals;
  }

  num _normalize(num number) {
    final min = widget.min, max = widget.max;
    if (max != null && number >= max) return max;
    if (min != null && number <= min) return min;
    final base = min ?? 0;
    final snapped = ((number - base) / widget.step).round() * widget.step + base;
    if (max != null && snapped > max) return max;
    final decimals = _decimals;
    return decimals == 0 ? snapped.round() : double.parse(snapped.toStringAsFixed(decimals));
  }

  static String _format(num? value) => value == null
      ? ''
      : value % 1 == 0
          ? value.toInt().toString()
          : value.toString();

  void _stepBy(int direction) {
    final value = _value;
    final base = widget.min ?? 0;
    var target = base;
    if (value != null) {
      // The next step in that direction, also from a value between two steps.
      final steps = (value - base) / widget.step;
      final index = direction > 0 ? (steps + 1e-9).floor() + 1 : (steps - 1e-9).ceil() - 1;
      target = base + index * widget.step;
    }
    final next = _normalize(target);
    _write(_format(next));
    _report(next);
    // Focus stays on the button, so say what the number became.
    SemanticsService.sendAnnouncement(View.of(context), _format(next), Directionality.of(context));
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !widget.enabled) return KeyEventResult.ignored;
    final direction = event.logicalKey == LogicalKeyboardKey.arrowUp
        ? 1
        : event.logicalKey == LogicalKeyboardKey.arrowDown
            ? -1
            : 0;
    if (direction == 0) return KeyEventResult.ignored;
    _stepBy(direction);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MeayarLocalizations.of(context);
    final decimals = _decimals;
    final negative = widget.min == null || widget.min! < 0;

    Widget button(IconData icon, String label, int direction, num? bound) {
      final value = _value;
      final atBound = value != null && bound != null && (value - bound) * direction >= 0;
      return MeayarFieldButton(
        icon: icon,
        label: label,
        onPressed: widget.enabled && !atBound ? () => _stepBy(direction) : null,
      );
    }

    return FormField<num>(
      initialValue: _value,
      enabled: widget.enabled,
      validator: widget.validator == null ? null : (_) => widget.validator!(_value),
      onSaved: widget.onSaved == null ? null : (_) => widget.onSaved!(_value),
      // Reset returns to the app's value, not to what the field first showed.
      onReset: () {
        final value = widget.value;
        WidgetsBinding.instance
          ..addPostFrameCallback((_) {
            if (!mounted) return;
            _write(_format(value));
            _report(value);
          })
          ..ensureVisualUpdate();
      },
      builder: (field) {
        _field = field;
        return Focus(
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          onKeyEvent: _handleKey,
          onFocusChange: (focused) {
            if (!focused) setState(() => _write(_format(_value)));
          },
          // Rebuilds the buttons so they grey out at the bounds.
          child: ValueListenableBuilder(
            valueListenable: _controller,
            builder: (context, _, _) => MeayarTextField(
              controller: _controller,
              focusNode: widget.focusNode,
              autofocus: widget.autofocus,
              label: widget.label,
              isMandatory: widget.isMandatory,
              helperText: widget.helperText,
              errorMessage: widget.errorMessage?.isNotEmpty == true ? widget.errorMessage : field.errorText,
              isError: field.hasError,
              enabled: widget.enabled,
              suffixText: widget.suffixText,
              forceLtrContent: true,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.numberWithOptions(decimal: decimals > 0, signed: negative),
              inputFormatters: [_NumberFormatter(decimals: decimals, negative: negative, max: widget.max)],
              leading: button(MeayarIcons.remove, localizations.decreaseLabel, -1, widget.min),
              trailing: button(MeayarIcons.add, localizations.increaseLabel, 1, widget.max),
            ),
          ),
        );
      },
    );
  }
}

/// Turns typed or pasted text into a plain Latin number and refuses the rest.
class _NumberFormatter extends TextInputFormatter {
  _NumberFormatter({required this.decimals, required this.negative, required this.max});

  final int decimals;
  final bool negative;
  final num? max;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var text = newValue.text
        .replaceAllMapped(
          RegExp('[٠-٩۰-۹]'),
          (m) => String.fromCharCode(0x30 + (m[0]!.codeUnitAt(0) & 0xF)),
        )
        .replaceAll('−', '-')
        // Spaces, direction marks and the Arabic thousands separator.
        .replaceAll(RegExp('[\\s\u200e\u200f\u061c\u066c]'), '');
    // A comma is the decimal point where one is allowed, else it groups thousands.
    // The Arabic decimal mark stays in a whole number so that it is refused.
    text = decimals > 0
        ? text.replaceAll(RegExp('[,،٫]'), '.')
        : text.replaceAll(RegExp('[,،]'), '');

    final fraction = decimals > 0 ? '(\\.[0-9]{0,$decimals})?' : '';
    if (!RegExp('^${negative ? '-?' : ''}[0-9]{0,15}$fraction\$').hasMatch(text)) return oldValue;

    // More digits only move further past a positive maximum.
    final max = this.max;
    final number = num.tryParse(text);
    if (max != null && max >= 0 && number != null && number > max) {
      text = _MeayarNumberFieldState._format(max);
    }
    if (text == newValue.text) return newValue;
    final offset = newValue.selection.end - (newValue.text.length - text.length);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset.clamp(0, text.length)),
    );
  }
}
