import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/lecture.dart';
import '../theme/app_theme.dart';
import 'animated_pressable.dart';
import 'waveform_bars.dart';

/// Clean white Stitch-styled lecture card with status pill, date, title,
/// duration + waveform motif, and summary/flashcard badge.
class LectureCard extends StatelessWidget {
  final Lecture lecture;
  final int flashcardCount;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const LectureCard({
    super.key,
    required this.lecture,
    required this.flashcardCount,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat('MMM d').format(lecture.createdAt);
    final hasTranscript = lecture.transcript.trim().isNotEmpty;
    final badgeLabel = lecture.hasSummary
        ? 'Summary ready'
        : hasTranscript
            ? 'Transcript'
            : 'Audio note';

    return AnimatedPressable(
      onTap: onTap,
      pressedScale: 0.985,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: appCardDecoration(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.pillBg(context),
                    borderRadius: BorderRadius.circular(AppRadii.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (lecture.hasSummary) ...[
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 12,
                          color: AppColors.pillFg(context),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        badgeLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.pillFg(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.calendar_today_rounded,
                  size: 14,
                  color: AppColors.textMuted(context),
                ),
                const SizedBox(width: 4),
                Text(
                  dateLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary(context),
                  ),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 30,
                  height: 30,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    iconSize: 18,
                    tooltip: 'Delete',
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.textMuted(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              lecture.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                height: 1.3,
                color: AppColors.textPrimary(context),
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              lecture.transcriptPreview,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              height: 1,
              color: AppColors.border(context).withValues(alpha: 0.6),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 15,
                  color: AppColors.indigo,
                ),
                const SizedBox(width: 5),
                Text(
                  lecture.durationLabel,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary(context),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 10),
                const WaveformBars.compact(),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: flashcardCount > 0
                        ? AppColors.pillBg(context)
                        : AppColors.surfaceLow(context),
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.style_rounded,
                        size: 14,
                        color: flashcardCount > 0
                            ? AppColors.indigoDeep
                            : AppColors.textMuted(context),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        flashcardCount == 1
                            ? '1 flashcard'
                            : '$flashcardCount flashcards',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: flashcardCount > 0
                              ? AppColors.indigoDeep
                              : AppColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
