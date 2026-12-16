import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Skeleton shimmer list shown while local SQLite queries load.
/// Avoids a bare spinner alone and disables looping automatically in tests.
class LectureListSkeleton extends StatefulWidget {
  final int itemCount;

  const LectureListSkeleton({super.key, this.itemCount = 3});

  @override
  State<LectureListSkeleton> createState() => _LectureListSkeletonState();
}

class _LectureListSkeletonState extends State<LectureListSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _looping = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shouldRun = AppMotion.shouldLoop(context);
    if (shouldRun && !_looping) {
      _looping = true;
      _controller.repeat(reverse: true);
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final alpha = _looping ? (0.45 + 0.35 * _controller.value) : 0.6;
        final barColor = AppColors.surfaceLow(context).withValues(alpha: alpha);
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          itemCount: widget.itemCount,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, _) {
            return Container(
              padding: const EdgeInsets.all(16),
              decoration: appCardDecoration(context, elevated: false),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _ShimmerBox(width: 96, height: 22, color: barColor),
                      _ShimmerBox(width: 56, height: 14, color: barColor),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _ShimmerBox(width: 210, height: 20, color: barColor),
                  const SizedBox(height: 8),
                  _ShimmerBox(width: 150, height: 14, color: barColor),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _ShimmerBox(width: 72, height: 16, color: barColor),
                      _ShimmerBox(width: 96, height: 24, color: barColor),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _ShimmerBox extends StatelessWidget {
  final double width;
  final double height;
  final Color color;

  const _ShimmerBox({
    required this.width,
    required this.height,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
    );
  }
}
