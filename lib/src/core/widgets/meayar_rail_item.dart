import 'package:flutter/widgets.dart';

/// One row of a vertical rail: [marker] at the start, joined to its neighbours
/// by 2px lines, with [child] beside it. Used by the stepper and the timeline.
class MeayarRailItem extends StatelessWidget {
  const MeayarRailItem({
    super.key,
    required this.marker,
    required this.markerSize,
    this.markerTop = 0.0,
    this.lineAbove,
    this.lineBelow,
    required this.child,
  });

  final Widget marker;
  final double markerSize;
  final double markerTop;

  /// Null draws no line, as before the first item and after the last one.
  final Color? lineAbove;
  final Color? lineBelow;
  final Widget child;

  Widget _line(Color color, {required double top, double? bottom, double? height}) =>
      PositionedDirectional(
        start: markerSize / 2 - 1,
        width: 2.0,
        top: top,
        bottom: bottom,
        height: height,
        child: ColoredBox(color: color),
      );

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          if (lineAbove != null && markerTop > 0) _line(lineAbove!, top: 0, height: markerTop),
          if (lineBelow != null) _line(lineBelow!, top: markerTop + markerSize, bottom: 0),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: EdgeInsets.only(top: markerTop), child: marker),
              const SizedBox(width: 12.0),
              Expanded(child: child),
            ],
          ),
        ],
      );
}
