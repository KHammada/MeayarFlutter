import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart' show Bidi;
import 'package:material_ui/material_ui.dart';
import '../../core/icons/meayar_icons.dart';
import '../../core/localization/meayar_localizations.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/utils/content_direction.dart';
import '../../core/widgets/meayar_tap_target.dart';
import '../indicators/meayar_indicators.dart';
import '../inputs/meayar_form_field_wrapper.dart';
import '../../core/widgets/meayar_focus_ring.dart';

class MeayarFileItem {
  const MeayarFileItem({
    required this.id,
    required this.name,
    required this.sizeString,
    this.progress = 1.0,
    this.isError = false,
    this.errorMessage,
    this.thumbnail,
  });

  final String id;
  final String name;
  final String sizeString;
  final double progress;
  final bool isError;
  final String? errorMessage;

  /// Preview shown instead of the document icon, for image files.
  final ImageProvider? thumbnail;
}

/// Official MEAYAR Attached File Row showing success, in-progress, or error states.
class MeayarAttachedFileRow extends StatelessWidget {
  const MeayarAttachedFileRow({
    super.key,
    required this.file,
    required this.onRemove,
    this.fallbackErrorMessage,
    this.enabled = true,
  });

  final MeayarFileItem file;
  final VoidCallback onRemove;

  /// Defaults to [MeayarLocalizations.fileUploadFailed].
  final String? fallbackErrorMessage;

  /// When false the remove button is disabled.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;
    final effectiveFailedText =
        fallbackErrorMessage ?? MeayarLocalizations.of(context).fileUploadFailed;

    final icon = Icon(
      MeayarIcons.document,
      color: file.isError ? colors.textError : colors.iconBrand,
      size: 20.0,
    );
    // Decode near the drawn size: camera photos are far larger than the box.
    final decodeSize = (72.0 * MediaQuery.devicePixelRatioOf(context)).round();

    return MeayarHitHost(child: Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: colors.backgroundSurface,
        borderRadius: const BorderRadius.all(Radius.circular(8.0)),
        border: Border.all(
          color: file.isError ? colors.borderError : colors.borderSubtle,
          width: 1.0,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 36.0,
                height: 36.0,
                decoration: BoxDecoration(
                  color: file.isError ? colors.backgroundErrorSubtle : colors.backgroundBrandSubtle,
                  borderRadius: const BorderRadius.all(Radius.circular(6.0)),
                ),
                alignment: Alignment.center,
                clipBehavior: file.thumbnail == null ? Clip.none : Clip.antiAlias,
                child: file.thumbnail == null
                    ? icon
                    : Image(
                        image: ResizeImage(
                          file.thumbnail!,
                          width: decodeSize,
                          height: decodeSize,
                          policy: ResizeImagePolicy.fit,
                        ),
                        width: 36.0,
                        height: 36.0,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => icon,
                      ),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // An Arabic name reads right to left; any other keeps its
                    // own order, or `2024.pdf` turns into `pdf.2024` in RTL.
                    Text(
                      file.name,
                      textDirection: Bidi.hasAnyRtl(file.name) ? TextDirection.rtl : TextDirection.ltr,
                      textAlign: Directionality.of(context) == TextDirection.rtl
                          ? TextAlign.right
                          : TextAlign.left,
                      style: typography.textSmMedium.copyWith(color: colors.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      file.isError
                          ? isolateLtr(file.errorMessage ?? effectiveFailedText)
                          : file.sizeString,
                      textDirection: file.isError ? null : contentDirection(file.sizeString),
                      style: typography.textXs.copyWith(
                        color: file.isError ? colors.textError : colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              MeayarHitSlop(maxStart: 48.0, maxEnd: 48.0, child: MeayarTapTarget(child: Semantics(button: true, enabled: enabled, label: MeayarLocalizations.of(context).removeFileLabel, child: MeayarFocusRing(child: IconButton(
                icon: Icon(MeayarIcons.close, size: 16.0, color: enabled ? colors.iconSecondary : colors.iconDisabled),
                onPressed: enabled ? onRemove : null,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28.0, minHeight: 28.0),
              ))))),
            ],
          ),
          if (file.progress < 1.0 && !file.isError) ...[
            const SizedBox(height: 8.0),
            MeayarProgressBar(value: file.progress, height: 4.0),
          ],
        ],
      ),
    ));
  }
}

/// Official MEAYAR File Upload & Attachment Dropzone widget.
class MeayarFileUpload extends StatefulWidget {
  const MeayarFileUpload({
    super.key,
    required this.onSelectFiles,
    this.label,
    this.isMandatory = false,
    this.dropzoneTitle,
    this.hintText,
    this.fallbackErrorMessage,
    this.files = const [],
    this.onRemoveFile,
    this.enabled = true,
    this.actions = const [],
    this.validator,
    this.onSaved,
  });

  final VoidCallback onSelectFiles;
  final String? label;
  final bool isMandatory;

  /// Texts left null come from [MeayarLocalizations].
  final String? dropzoneTitle;
  final String? hintText;
  final String? fallbackErrorMessage;
  final List<MeayarFileItem> files;
  final ValueChanged<MeayarFileItem>? onRemoveFile;

  /// When false, picking, removing and [actions] ignore taps and the keyboard,
  /// and a surrounding [Form] does not validate the field.
  final bool enabled;

  /// Extra controls under the dropzone, such as a camera button.
  final List<Widget> actions;

  /// Validates [files] as part of a surrounding [Form]; the returned message is
  /// shown under the field.
  final FormFieldValidator<List<MeayarFileItem>>? validator;

  /// Receives [files] when the surrounding [Form] is saved.
  final FormFieldSetter<List<MeayarFileItem>>? onSaved;

  @override
  State<MeayarFileUpload> createState() => _MeayarFileUploadState();
}

class _MeayarFileUploadState extends State<MeayarFileUpload> {
  final _field = GlobalKey<FormFieldState<List<MeayarFileItem>>>();
  late List<Object> _snapshot;

  @override
  void initState() {
    super.initState();
    _snapshot = _take();
  }

  // A copy, because callers may mutate the same list in place.
  List<Object> _take() => [
        for (final file in widget.files) (file.id, file.isError, file.progress >= 1.0),
      ];

  @override
  void didUpdateWidget(MeayarFileUpload oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _take();
    if (listEquals(next, _snapshot)) return;
    _snapshot = next;
    // A field with no form role must not make the Form autovalidate.
    if (widget.validator == null && widget.onSaved == null) return;
    // Deferred: didChange rebuilds the surrounding Form, which is illegal now.
    WidgetsBinding.instance.addPostFrameCallback((_) => _field.currentState?.didChange(widget.files));
  }

  @override
  Widget build(BuildContext context) {
    return FormField<List<MeayarFileItem>>(
      key: _field,
      enabled: widget.enabled,
      initialValue: widget.files,
      // FormState.validate ignores FormField.enabled, so a disabled field drops it.
      validator: widget.validator == null || !widget.enabled ? null : (_) => widget.validator!(widget.files),
      onSaved: widget.onSaved == null ? null : (_) => widget.onSaved!(widget.files),
      builder: _buildField,
    );
  }

  Widget _buildField(FormFieldState<List<MeayarFileItem>> field) {
    final context = field.context;
    final enabled = widget.enabled;
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;
    final loc = MeayarLocalizations.of(context);
    final effectiveTitle = widget.dropzoneTitle ?? loc.fileUploadDropzoneTitle;
    final effectiveHint = widget.hintText ?? loc.fileUploadDefaultHint;

    final uploadContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Dropzone / Select Trigger
        Semantics(button: true, enabled: enabled, child: MeayarFocusRing(borderRadius: meayar.shapes.medium, child: InkWell(
          onTap: enabled ? widget.onSelectFiles : null,
          borderRadius: meayar.shapes.medium,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 16.0),
            decoration: BoxDecoration(
              color: colors.backgroundSubtle,
              borderRadius: meayar.shapes.medium,
              border: Border.all(
                color: !enabled
                    ? colors.borderSubtle
                    : field.hasError
                        ? colors.borderError
                        : colors.borderDefault,
                width: 1.5,
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 48.0,
                  height: 48.0,
                  decoration: BoxDecoration(
                    color: colors.backgroundBrandSubtle,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(MeayarIcons.upload, color: enabled ? colors.iconBrand : colors.iconDisabled, size: 24.0),
                ),
                const SizedBox(height: 12.0),
                Text(
                  isolateLtr(effectiveTitle),
                  style: typography.textSmMedium.copyWith(color: enabled ? colors.textPrimary : colors.textDisabled),
                ),
                const SizedBox(height: 4.0),
                Text(
                  isolateLtr(effectiveHint),
                  style: typography.textXs.copyWith(color: enabled ? colors.textTertiary : colors.textDisabled),
                ),
              ],
            ),
          ),
        ))),

        if (widget.actions.isNotEmpty) ...[
          const SizedBox(height: 8.0),
          IgnorePointer(
            ignoring: !enabled,
            child: ExcludeFocus(
              excluding: !enabled,
              child: Opacity(
                opacity: enabled ? 1.0 : 0.5,
                child: Wrap(spacing: 8.0, runSpacing: 8.0, children: widget.actions),
              ),
            ),
          ),
        ],

        // Attached Files List
        if (widget.files.isNotEmpty) ...[
          const SizedBox(height: 12.0),
          Column(
            children: widget.files.map((file) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: MeayarAttachedFileRow(
                  file: file,
                  fallbackErrorMessage: widget.fallbackErrorMessage,
                  enabled: enabled,
                  onRemove: () => widget.onRemoveFile?.call(file),
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );

    return MeayarFormFieldWrapper(
      label: widget.label,
      isMandatory: widget.isMandatory,
      enabled: enabled,
      errorMessage: enabled ? field.errorText : null,
      child: uploadContent,
    );
  }
}
