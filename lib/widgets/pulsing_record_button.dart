import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'animated_pressable.dart';

/// Hero circular red record / stop button with an animated concentric halo ring
/// and Hero transition support between Home and Record screens.
class PulsingRecordButton extends StatefulWidget {
  final VoidCallback? onTap;
  final bool isStopIcon;
  final bool pulsing;
  final double size;
  final String semanticLabel;
  final Object? heroTag;

  const PulsingRecordButton({
    super.key,
    required this.onTap,
    this.isStopIcon = false,
    this.pulsing = true,
    this.size = 76,
    this.semanticLabel = 'Record lecture',
    this.heroTag = 'record-hero-btn',
  });

  @override
  State<PulsingRecordButton> createState() => _PulsingRecordButtonState();
}

class _PulsingRecordButtonState extends State<PulsingRecordButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _looping = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop();
  }

  @override
  void didUpdateWidget(covariant PulsingRecordButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pulsing != widget.pulsing ||
        oldWidget.onTap != widget.onTap) {
      _syncLoop();
    }
  }

  void _syncLoop() {
    final shouldRun = widget.pulsing &&
        widget.onTap != null &&
        AppMotion.shouldLoop(context);
    if (shouldRun && !_looping) {
      _looping = true;
      _controller.repeat();
    } else if (!shouldRun && _looping) {
      _looping = false;
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final haloSize = widget.size + 22;

    Widget button = Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: AnimatedPressable(
        onTap: widget.onTap,
        pressedScale: 0.92,
        child: SizedBox(
          width: haloSize,
          height: haloSize,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (widget.pulsing && enabled)
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final v = _looping ? _controller.value : 0.25;
                    final scale = 0.92 + 0.24 * v;
                    final opacity = _looping ? (1.0 - v) * 0.42 : 0.22;
                    return Transform.scale(
                      scale: scale,
                      child: Container(
                        width: widget.size + 8,
                        height: widget.size + 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.recordRed.withValues(alpha: opacity),
                        ),
                      ),
                    );
                  },
                ),
              AnimatedContainer(
                duration: AppMotion.duration(context, AppMotion.micro),
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: enabled
                      ? AppColors.recordRed
                      : AppColors.textMuted(context).withValues(alpha: 0.35),
                  border: Border.all(
                    color: AppColors.card(context),
                    width: 3,
                  ),
                  boxShadow: enabled
                      ? [
                          BoxShadow(
                            color: AppColors.recordRed.withValues(alpha: 0.32),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ]
                      : null,
                ),
                child: AnimatedSwitcher(
                  duration: AppMotion.duration(context, AppMotion.micro),
                  child: Icon(
                    widget.isStopIcon
                        ? Icons.stop_rounded
                        : Icons.mic_rounded,
                    key: ValueKey(widget.isStopIcon),
                    color: Colors.white,
                    size: widget.size * 0.42,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.heroTag != null) {
      button = Hero(tag: widget.heroTag!, child: button);
    }
    return button;
  }
}
