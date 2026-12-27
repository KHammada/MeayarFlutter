import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../core/icons/meayar_icons.dart';
import '../../core/theme/meayar_theme.dart';
import '../../core/utils/meayar_numbering.dart';
import '../../core/localization/meayar_localizations.dart';
import '../../core/widgets/meayar_rail_item.dart';

/// State of one [MeayarStep].
enum MeayarStepState {
  done,
  current,

  /// The step where the flow was refused.
  rejected,

  /// Not reached yet.
  pending,

  /// Passed over without being carried out.
  skipped,
}

class MeayarStep {
  const MeayarStep({
    required this.title,
    this.subtitle,
    this.state,
  });

  final String title;
  final String? subtitle;

  /// Overrides the state derived from [MeayarStepper.currentStepIndex]: done
  /// before it, current at it, pending after it.
  final MeayarStepState? state;
}

/// Official MEAYAR Stepper component for multi-step service applications.
///
/// A horizontal stepper shares its width equally between the steps and cuts
/// titles at two lines. Use [Axis.vertical] on phones and for long titles: there
/// each title wraps in full.
class MeayarStepper extends StatelessWidget {
  const MeayarStepper({
    super.key,
    required this.steps,
    required this.currentStepIndex,
    this.numberingSystem = MeayarNumberingSystem.latin,
    this.axis = Axis.horizontal,
    this.subtitleStyle,
  });

  final List<MeayarStep> steps;
  final int currentStepIndex;

  /// Digits of the step numbers.
  final MeayarNumberingSystem numberingSystem;

  final Axis axis;

  /// Merged over the subtitle style: `text2xs` when horizontal, `textSm` when
  /// vertical.
  final TextStyle? subtitleStyle;

  MeayarStepState _stateOf(int index) =>
      steps[index].state ??
      (index < currentStepIndex
          ? MeayarStepState.done
          : index == currentStepIndex
              ? MeayarStepState.current
              : MeayarStepState.pending);

  @override
  Widget build(BuildContext context) {
    final meayar = context.meayar;
    final colors = meayar.colors;
    final typography = meayar.typography;
    final loc = MeayarLocalizations.of(context);
    final vertical = axis == Axis.vertical;

    // The circle grows with the number inside it.
    final circle = math.max(28.0, MediaQuery.textScalerOf(context).scale(12.0) * 1.5 + 4.0);

    final states = List.generate(steps.length, _stateOf);

    // The line between [index - 1] and [index].
    Color lineTo(int index) {
      final before = states[index - 1];
      final passed = (before == MeayarStepState.done || before == MeayarStepState.skipped) &&
          states[index] != MeayarStepState.pending;
      return passed ? colors.backgroundBrand : colors.borderSubtle;
    }

    Widget marker(int index) {
      final (background, foreground, icon) = switch (states[index]) {
        MeayarStepState.done => (colors.textSuccess, colors.textInverse, MeayarIcons.check),
        MeayarStepState.current => (colors.backgroundBrand, colors.textInverse, null),
        MeayarStepState.rejected => (colors.backgroundError, colors.textInverse, MeayarIcons.close),
        MeayarStepState.pending => (colors.backgroundDisabled, colors.textTertiary, null),
        MeayarStepState.skipped => (colors.backgroundDisabled, colors.textTertiary, MeayarIcons.remove),
      };
      return Container(
        width: circle,
        height: circle,
        decoration: BoxDecoration(shape: BoxShape.circle, color: background),
        alignment: Alignment.center,
        child: icon != null
            ? Icon(icon, size: 16.0, color: foreground)
            : Text(
                numberingSystem.format('${index + 1}'),
                style: typography.textXsMedium.copyWith(color: foreground),
              ),
      );
    }

    List<Widget> labels(int index) {
      final state = states[index];
      final strong = state == MeayarStepState.current || state == MeayarStepState.rejected;
      final align = vertical ? TextAlign.start : TextAlign.center;
      final subtitle = steps[index].subtitle;
      return [
        Text(
          steps[index].title,
          textAlign: align,
          style: (vertical ? typography.textSmMedium : typography.textXsMedium).copyWith(
            color: switch (state) {
              MeayarStepState.rejected => colors.textError,
              MeayarStepState.done || MeayarStepState.current => colors.textPrimary,
              MeayarStepState.pending || MeayarStepState.skipped => colors.textTertiary,
            },
            fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
          ),
          maxLines: vertical ? null : 2,
          overflow: vertical ? null : TextOverflow.ellipsis,
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2.0),
          Text(
            subtitle,
            textAlign: align,
            style: (vertical ? typography.textSm : typography.text2xs)
                .copyWith(color: colors.textTertiary)
                .merge(subtitleStyle),
          ),
        ],
      ];
    }

    Widget semantics(int index, Widget child) => MergeSemantics(
          child: Semantics(
            selected: states[index] == MeayarStepState.current,
            value: switch (states[index]) {
              MeayarStepState.done => loc.completedLabel,
              MeayarStepState.current => loc.currentStepLabel,
              MeayarStepState.rejected => loc.rejectedLabel,
              MeayarStepState.skipped => loc.skippedLabel,
              MeayarStepState.pending => null,
            },
            child: child,
          ),
        );

    if (vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(steps.length, (index) {
          final isLast = index == steps.length - 1;
          return semantics(
            index,
            MeayarRailItem(
              marker: marker(index),
              markerSize: circle,
              lineBelow: isLast ? null : lineTo(index + 1),
              child: Padding(
                padding: EdgeInsets.only(top: 4.0, bottom: isLast ? 0.0 : 20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: labels(index),
                ),
              ),
            ),
          );
        }),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(steps.length, (index) {
        Widget line(Color? color) =>
            Expanded(child: Container(height: 2.0, color: color ?? Colors.transparent));

        return Expanded(
          child: semantics(
            index,
            Column(
              children: [
                Row(
                  children: [
                    line(index == 0 ? null : lineTo(index)),
                    marker(index),
                    line(index == steps.length - 1 ? null : lineTo(index + 1)),
                  ],
                ),
                const SizedBox(height: 8.0),
                ...labels(index),
              ],
            ),
          ),
        );
      }),
    );
  }
}
