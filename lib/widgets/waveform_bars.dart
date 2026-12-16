import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Signature LectureLens vertical pill waveform motif.
/// Supports static compact previews (lecture cards), live pulsing animation
/// (onboarding / recording), and interactive scrubbing (lecture detail).
class WaveformBars extends StatefulWidget {
  final List<double> heights;
  final bool animate;
  final double barWidth;
  final double spacing;
  final double maxHeight;
  final Color? activeColor;
  final Color? inactiveColor;

  /// Optional normalized progress [0..1] for scrubbable playback mode.
  final double? progress;
  final ValueChanged<double>? onSeekNormalized;

  const WaveformBars({
    super.key,
    this.heights = const [
      0.35, 0.55, 0.85, 0.45, 0.72, 1.0, 0.65, 0.4, 0.78, 0.52,
      0.88, 0.60, 0.42, 0.75, 0.95, 0.50, 0.68, 0.44, 0.58, 0.36,
    ],
    this.animate = false,
    this.barWidth = 4,
    this.spacing = 4,
    this.maxHeight = 56,
    this.activeColor,
    this.inactiveColor,
    this.progress,
    this.onSeekNormalized,
  });

  /// Compact 5-bar motif for lecture cards.
  const WaveformBars.compact({
    super.key,
    this.animate = false,
    this.activeColor,
  })  : heights = const [0.45, 0.95, 0.65, 0.85, 0.38],
        barWidth = 2.5,
        spacing = 2.5,
        maxHeight = 14,
        inactiveColor = null,
        progress = null,
        onSeekNormalized = null;

  @override
  State<WaveformBars> createState() => _WaveformBarsState();
}

class _WaveformBarsState extends State<WaveformBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _looping = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop();
  }

  @override
  void didUpdateWidget(covariant WaveformBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) {
      _syncLoop();
    }
  }

  void _syncLoop() {
    final shouldRun = widget.animate && AppMotion.shouldLoop(context);
    if (shouldRun && !_looping) {
      _looping = true;
      _controller.repeat();
    } else if (!shouldRun && _looping) {
      _looping = false;
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTouch(Offset localPos, double width) {
    final cb = widget.onSeekNormalized;
    if (cb == null || width <= 0) return;
    cb((localPos.dx / width).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.activeColor ?? AppColors.indigo;
    final inactive = widget.inactiveColor ??
        AppColors.border(context).withValues(alpha: 0.9);
    final count = widget.heights.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final barsWidget = AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value * 2 * math.pi;
            return Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: List.generate(count, (i) {
                final base = widget.heights[i].clamp(0.15, 1.0);
                final waveFactor = _looping
                    ? 0.55 + 0.45 * math.sin(t + i * 0.55).abs()
                    : 1.0;
                final barH = (widget.maxHeight * base * waveFactor)
                    .clamp(4.0, widget.maxHeight);

                final isPlayed = widget.progress == null
                    ? (base > 0.42 || widget.animate)
                    : (i / math.max(1, count - 1)) <= widget.progress!;

                return Padding(
                  padding: EdgeInsets.only(
                    right: i == count - 1 ? 0 : widget.spacing,
                  ),
                  child: AnimatedContainer(
                    duration: AppMotion.duration(
                      context,
                      const Duration(milliseconds: 140),
                    ),
                    width: widget.barWidth,
                    height: barH,
                    decoration: BoxDecoration(
                      color: isPlayed ? active : inactive,
                      borderRadius: BorderRadius.circular(AppRadii.full),
                    ),
                  ),
                );
              }),
            );
          },
        );

        if (widget.onSeekNormalized == null) {
          return barsWidget;
        }

        final totalWidth =
            count * widget.barWidth + math.max(0, count - 1) * widget.spacing;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _handleTouch(d.localPosition, totalWidth),
          onHorizontalDragUpdate: (d) =>
              _handleTouch(d.localPosition, totalWidth),
          child: SizedBox(
            height: widget.maxHeight,
            child: Center(child: barsWidget),
          ),
        );
      },
    );
  }
}
