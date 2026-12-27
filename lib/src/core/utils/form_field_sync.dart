import 'package:material_ui/material_ui.dart';

/// Reports [value] to [field] after the caller has rebuilt.
///
/// Controlled fields validate what the widget holds, and a Form that
/// autovalidates runs the validator inside `didChange`, before the caller's new
/// selection has arrived.
void didChangeNextFrame<T>(FormFieldState<T> field, T? value) {
  WidgetsBinding.instance
    ..addPostFrameCallback((_) {
      if (field.mounted) field.didChange(value);
    })
    ..ensureVisualUpdate();
}
