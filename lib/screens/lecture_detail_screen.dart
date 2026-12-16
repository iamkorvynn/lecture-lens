import 'dart:io';

import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../models/lecture.dart';
import '../services/database_helper.dart';
import '../services/gemini_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_pressable.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/waveform_bars.dart';
import 'flashcards_screen.dart';
import 'settings_screen.dart';

/// Lecture detail: header metadata, waveform audio player, segmented Notes /
/// Transcript / Summary card, and stacked-deck Flashcards CTA.
class LectureDetailScreen extends StatefulWidget {
  final int lectureId;

  const LectureDetailScreen({super.key, required this.lectureId});

  @override
  State<LectureDetailScreen> createState() => _LectureDetailScreenState();
}

class _LectureDetailScreenState extends State<LectureDetailScreen> {
  final _db = DatabaseHelper.instance;
  final _notesController = TextEditingController();
  final _player = AudioPlayer();

  Lecture? _lecture;
  List<Flashcard> _flashcards = [];
  bool _loading = true;
  bool _generating = false;
  bool _notesDirty = false;
  int _activeTab = 0; // 0: Notes, 1: Transcript, 2: Summary
  String? _audioError;
  String? _summaryError;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _player.positionStream.listen((pos) {
      if (mounted) setState(() => _position = pos);
    });
    _player.durationStream.listen((dur) {
      if (mounted && dur != null) setState(() => _duration = dur);
    });
    _player.playerStateStream.listen((state) {
      if (mounted) {
        setState(() => _playing = state.playing);
      }
    });
    _load();
  }

  Future<void> _load() async {
    final lecture = await _db.getLecture(widget.lectureId);
    final cards = await _db.getFlashcards(widget.lectureId);
    if (!mounted) return;
    setState(() {
      _lecture = lecture;
      _flashcards = cards;
      _loading = false;
      if (lecture != null) {
        _notesController.text = lecture.notes;
        _notesDirty = false;
      }
    });
    if (lecture != null && lecture.audioPath.isNotEmpty) {
      _initAudio(lecture.audioPath);
    }
  }

  Future<void> _initAudio(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      if (mounted) setState(() => _audioError = 'Audio file not found.');
      return;
    }
    try {
      await _player.setFilePath(path);
    } catch (_) {
      if (mounted) {
        setState(() => _audioError = 'Could not load the audio file.');
      }
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _saveNotes() async {
    final lecture = _lecture;
    if (lecture == null) return;
    final updated = lecture.copyWith(notes: _notesController.text);
    await _db.updateLecture(updated);
    if (!mounted) return;
    setState(() {
      _lecture = updated;
      _notesDirty = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Notes saved')),
    );
  }

  Future<void> _generateSummary() async {
    final lecture = _lecture;
    if (lecture == null || _generating) return;
    final key = await _db.getGeminiKey();
    if (key == null || key.trim().isEmpty) {
      setState(
        () => _summaryError = 'Add your Gemini API key in Settings first.',
      );
      return;
    }
    if (lecture.transcript.trim().isEmpty) {
      setState(
        () => _summaryError =
            'There is no transcript to summarise for this lecture.',
      );
      return;
    }
    setState(() {
      _generating = true;
      _summaryError = null;
    });
    try {
      final result = await GeminiService().generateSummary(
        apiKey: key,
        transcript: lecture.transcript,
        lectureId: lecture.id!,
      );
      final updated = lecture.copyWith(
        summary: result.summary,
        keyPoints: result.keyPoints,
      );
      await _db.updateLecture(updated);
      await _db.replaceFlashcards(lecture.id!, result.flashcards);
      final cards = await _db.getFlashcards(lecture.id!);
      if (!mounted) return;
      setState(() {
        _lecture = updated;
        _flashcards = cards;
        _generating = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Summary ready — ${result.flashcards.length} flashcards created.',
          ),
        ),
      );
    } on GeminiException catch (e) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _summaryError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _summaryError = 'Summary failed: $e';
      });
    }
  }

  Future<void> _togglePlay() async {
    if (_audioError != null) return;
    if (_playing) {
      await _player.pause();
    } else {
      if (_duration != Duration.zero &&
          _position >= _duration - const Duration(milliseconds: 500)) {
        await _player.seek(Duration.zero);
      }
      await _player.play();
    }
  }

  Future<void> _openFlashcards() async {
    final lecture = _lecture;
    if (lecture == null) return;
    await Navigator.of(context).push(
      AppMotion.route(
        FlashcardsScreen(
          lectureId: lecture.id!,
          title: lecture.title,
        ),
      ),
    );
    _load();
  }

  Future<void> _deleteLecture() async {
    final lecture = _lecture;
    if (lecture == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        title: const Text('Delete lecture?'),
        content: Text(
          '"${lecture.title}" and its recording, transcript, summary '
          'and flashcards will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.recordRed,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await _db.deleteLecture(lecture);
      if (!mounted) return;
      Navigator.of(context).pop();
    }
  }

  String _format(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final lecture = _lecture;
    final reduced = AppMotion.reduced(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        backgroundColor: AppColors.card(context),
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AppColors.textPrimary(context),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          AnimatedSwitcher(
            duration: AppMotion.duration(context, AppMotion.micro),
            child: _notesDirty
                ? IconButton(
                    key: const ValueKey('save_notes_btn'),
                    icon: Icon(
                      Icons.save_rounded,
                      color: AppColors.indigo,
                    ),
                    tooltip: 'Save notes',
                    onPressed: _saveNotes,
                  )
                : const SizedBox.shrink(key: ValueKey('no_save_btn')),
          ),
          if (lecture != null)
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert_rounded,
                color: AppColors.textSecondary(context),
              ),
              onSelected: (value) async {
                if (value == 'settings') {
                  await Navigator.of(context).push(
                    AppMotion.route(const SettingsScreen()),
                  );
                  _load();
                } else if (value == 'delete') {
                  _deleteLecture();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'settings',
                  child: Text('Settings'),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Delete lecture',
                    style: TextStyle(color: AppColors.recordRed),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: AppMotion.duration(context, AppMotion.transition),
        child: _loading
            ? const LectureListSkeleton(
                key: ValueKey('skeleton'),
                itemCount: 3,
              )
            : lecture == null
                ? const Center(
                    key: ValueKey('not_found'),
                    child: Text('Lecture not found.'),
                  )
                : SingleChildScrollView(
                    key: const ValueKey('detail_body'),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Header section
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.pillBg(context),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.full),
                              ),
                              child: Text(
                                lecture.hasSummary
                                    ? 'Summary ready'
                                    : 'Recorded lecture',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.pillFg(context),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              lecture.title,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                height: 1.2,
                                color: AppColors.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(
                                  Icons.calendar_today_rounded,
                                  size: 15,
                                  color: AppColors.textMuted(context),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  DateFormat('MMM d, yyyy').format(
                                    lecture.createdAt,
                                  ),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSecondary(context),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: Container(
                                    width: 4,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.border(context),
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 15,
                                  color: AppColors.textMuted(context),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  lecture.durationLabel,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSecondary(context),
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        )
                            .animate(target: reduced ? 0 : 1)
                            .fadeIn(duration: 260.ms)
                            .slideY(begin: 0.04, end: 0, duration: 260.ms),

                        const SizedBox(height: 18),

                        // Audio Player Card with interactive waveform scrubber
                        _AudioPlayerCard(
                          lecture: lecture,
                          playing: _playing,
                          position: _position,
                          duration: _duration,
                          error: _audioError,
                          format: _format,
                          onToggle: _togglePlay,
                          onSeek: (pos) => _player.seek(pos),
                        )
                            .animate(target: reduced ? 0 : 1)
                            .fadeIn(delay: 50.ms, duration: 260.ms)
                            .slideY(
                              begin: 0.04,
                              end: 0,
                              delay: 50.ms,
                              duration: 260.ms,
                            ),

                        const SizedBox(height: 16),

                        // Segmented Notes / Transcript / Summary Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: appCardDecoration(context),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Segmented Tab Control
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceLow(context),
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.md),
                                ),
                                child: Row(
                                  children: [
                                    _SegmentedTab(
                                      label: 'Notes',
                                      selected: _activeTab == 0,
                                      onTap: () =>
                                          setState(() => _activeTab = 0),
                                    ),
                                    _SegmentedTab(
                                      label: 'Transcript',
                                      selected: _activeTab == 1,
                                      onTap: () =>
                                          setState(() => _activeTab = 1),
                                    ),
                                    _SegmentedTab(
                                      label: 'Summary',
                                      selected: _activeTab == 2,
                                      onTap: () =>
                                          setState(() => _activeTab = 2),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              AnimatedSwitcher(
                                duration: AppMotion.duration(
                                  context,
                                  AppMotion.micro,
                                ),
                                child: _activeTab == 0
                                    ? _NotesPanel(
                                        key: const ValueKey('notes'),
                                        controller: _notesController,
                                        onChanged: () {
                                          if (!_notesDirty) {
                                            setState(() => _notesDirty = true);
                                          }
                                        },
                                        onSave: _saveNotes,
                                        dirty: _notesDirty,
                                      )
                                    : _activeTab == 1
                                        ? _TranscriptPanel(
                                            key: const ValueKey('transcript'),
                                            transcript: lecture.transcript,
                                          )
                                        : _SummaryPanel(
                                            key: const ValueKey('summary'),
                                            lecture: lecture,
                                            generating: _generating,
                                            error: _summaryError,
                                            onGenerate: _generateSummary,
                                            onOpenSettings: () async {
                                              await Navigator.of(context).push(
                                                AppMotion.route(
                                                  const SettingsScreen(),
                                                ),
                                              );
                                              _load();
                                            },
                                          ),
                              ),
                            ],
                          ),
                        )
                            .animate(target: reduced ? 0 : 1)
                            .fadeIn(delay: 100.ms, duration: 260.ms)
                            .slideY(
                              begin: 0.04,
                              end: 0,
                              delay: 100.ms,
                              duration: 260.ms,
                            ),

                        const SizedBox(height: 18),

                        // Stacked-Deck Flashcards CTA Card
                        _FlashcardsDeckBanner(
                          count: _flashcards.length,
                          onStudy:
                              _flashcards.isEmpty ? null : _openFlashcards,
                          onGenerateTap: () => setState(() => _activeTab = 2),
                        )
                            .animate(target: reduced ? 0 : 1)
                            .fadeIn(delay: 150.ms, duration: 260.ms)
                            .slideY(
                              begin: 0.04,
                              end: 0,
                              delay: 150.ms,
                              duration: 260.ms,
                            ),
                      ],
                    ),
                  ),
      ),
    );
  }
}

class _AudioPlayerCard extends StatelessWidget {
  final Lecture lecture;
  final bool playing;
  final Duration position;
  final Duration duration;
  final String? error;
  final String Function(Duration) format;
  final VoidCallback onToggle;
  final void Function(Duration) onSeek;

  const _AudioPlayerCard({
    required this.lecture,
    required this.playing,
    required this.position,
    required this.duration,
    required this.error,
    required this.format,
    required this.onToggle,
    required this.onSeek,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveDuration = duration == Duration.zero
        ? Duration(seconds: lecture.durationSeconds)
        : duration;
    final maxMs = effectiveDuration.inMilliseconds.toDouble();
    final currentMs = position.inMilliseconds
        .clamp(0, maxMs > 0 ? maxMs.toInt() : 0)
        .toDouble();
    final progress = maxMs > 0 ? (currentMs / maxMs).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: appCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnimatedPressable(
                onTap: error == null ? onToggle : null,
                pressedScale: 0.92,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: error == null
                        ? AppColors.indigo
                        : AppColors.textMuted(context).withValues(alpha: 0.35),
                  ),
                  child: AnimatedSwitcher(
                    duration: AppMotion.duration(context, AppMotion.micro),
                    child: Icon(
                      playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      key: ValueKey(playing),
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  children: [
                    WaveformBars(
                      heights: const [
                        0.4, 0.65, 0.9, 0.5, 0.78, 1.0, 0.62, 0.42, 0.76, 0.52,
                        0.88, 0.6, 0.4, 0.72, 0.96, 0.55, 0.68, 0.44, 0.74, 0.5,
                        0.64, 0.38, 0.55, 0.75,
                      ],
                      barWidth: 3.5,
                      spacing: 4,
                      maxHeight: 32,
                      progress: progress,
                      animate: playing,
                      onSeekNormalized: error == null && maxMs > 0
                          ? (p) => onSeek(
                                Duration(milliseconds: (maxMs * p).round()),
                              )
                          : null,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          format(position),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary(context),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          format(effectiveDuration),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textMuted(context),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(
              error!,
              style: const TextStyle(
                color: AppColors.recordRedDark,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SegmentedTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentedTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.micro),
          curve: AppMotion.decelerate,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.card(context) : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadii.sm),
            boxShadow: selected && !AppColors.isDark(context)
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? AppColors.indigo
                  : AppColors.textSecondary(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotesPanel extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback onSave;
  final bool dirty;

  const _NotesPanel({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onSave,
    required this.dirty,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.canvas(context),
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: TextField(
            controller: controller,
            onChanged: (_) => onChanged(),
            minLines: 6,
            maxLines: 14,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.5,
              color: AppColors.textPrimary(context),
            ),
            decoration: InputDecoration(
              hintText:
                  'Your own notes — key ideas, questions to ask, things to look up…',
              hintStyle: TextStyle(color: AppColors.textMuted(context)),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: dirty ? onSave : null,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.indigo,
            padding: const EdgeInsets.symmetric(vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
          ),
          icon: Icon(
            dirty ? Icons.save_rounded : Icons.check_rounded,
            size: 18,
          ),
          label: Text(dirty ? 'Save notes' : 'Notes saved'),
        ),
      ],
    );
  }
}

class _TranscriptPanel extends StatelessWidget {
  final String transcript;

  const _TranscriptPanel({super.key, required this.transcript});

  @override
  Widget build(BuildContext context) {
    if (transcript.trim().isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
        child: Column(
          children: [
            Icon(
              Icons.mic_off_rounded,
              size: 36,
              color: AppColors.textMuted(context),
            ),
            const SizedBox(height: 10),
            Text(
              'No transcript was captured for this lecture.\n'
              'Live transcription needs the device speech recogniser '
              'and audible speech during recording. You can still use '
              'the Notes tab.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.5,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
      );
    }

    return SelectableText(
      transcript,
      style: TextStyle(
        fontSize: 14.5,
        height: 1.6,
        color: AppColors.textPrimary(context),
      ),
    );
  }
}

class _SummaryPanel extends StatelessWidget {
  final Lecture lecture;
  final bool generating;
  final String? error;
  final VoidCallback onGenerate;
  final VoidCallback onOpenSettings;

  const _SummaryPanel({
    super.key,
    required this.lecture,
    required this.generating,
    required this.error,
    required this.onGenerate,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: DatabaseHelper.instance.getGeminiKey(),
      builder: (context, snapshot) {
        final hasKey =
            snapshot.hasData && (snapshot.data?.trim().isNotEmpty ?? false);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!lecture.hasSummary) ...[
              if (!hasKey)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.canvas(context),
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(color: AppColors.border(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.key_rounded,
                            size: 18,
                            color: AppColors.indigo,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Add your Gemini API key in Settings to generate a summary',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Summaries are generated with your own Gemini API key, '
                        'stored only on this device. Without a key, LectureLens '
                        'will not invent a summary — your transcript and manual '
                        'notes remain available.',
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: onOpenSettings,
                        icon: const Icon(Icons.settings_rounded, size: 17),
                        label: const Text('Open Settings'),
                      ),
                    ],
                  ),
                )
              else
                FilledButton.icon(
                  onPressed: generating ? null : onGenerate,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.indigo,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                  ),
                  icon: generating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: Text(
                    generating ? 'Generating summary…' : 'Generate summary',
                  ),
                ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: const TextStyle(
                    color: AppColors.recordRedDark,
                    fontSize: 13,
                  ),
                ),
              ],
            ] else ...[
              Row(
                children: [
                  Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(
                      color: AppColors.indigo,
                      borderRadius: BorderRadius.circular(AppRadii.full),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Summary',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                lecture.summary!,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.55,
                  color: AppColors.textSecondary(context),
                ),
              ),
              if (lecture.keyPoints.isNotEmpty) ...[
                const SizedBox(height: 18),
                Divider(color: AppColors.border(context)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 18,
                      decoration: BoxDecoration(
                        color: AppColors.indigo,
                        borderRadius: BorderRadius.circular(AppRadii.full),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Key points',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...lecture.keyPoints.asMap().entries.map(
                  (entry) {
                    final idx = entry.key;
                    final point = entry.value;
                    final reduced = AppMotion.reduced(context);
                    final row = Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.indigo,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              point,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.5,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                    if (reduced) return row;
                    final delayMs = (idx * 45).clamp(0, 270);
                    return row
                        .animate()
                        .fadeIn(
                          delay: Duration(milliseconds: delayMs),
                          duration: 240.ms,
                        )
                        .slideX(
                          begin: 0.04,
                          end: 0,
                          delay: Duration(milliseconds: delayMs),
                          duration: 240.ms,
                        );
                  },
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: generating ? null : onGenerate,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: Text(
                  generating ? 'Regenerating…' : 'Regenerate summary',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: const TextStyle(
                    color: AppColors.recordRedDark,
                    fontSize: 13,
                  ),
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _FlashcardsDeckBanner extends StatelessWidget {
  final int count;
  final VoidCallback? onStudy;
  final VoidCallback onGenerateTap;

  const _FlashcardsDeckBanner({
    required this.count,
    required this.onStudy,
    required this.onGenerateTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Stacked deck card lip behind main card
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          height: 10,
          decoration: BoxDecoration(
            color: AppColors.surfaceLow(context),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadii.md),
            ),
            border: Border(
              top: BorderSide(color: AppColors.border(context)),
              left: BorderSide(color: AppColors.border(context)),
              right: BorderSide(color: AppColors.border(context)),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: appCardDecoration(context),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.pillBg(context),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Icon(
                  Icons.style_rounded,
                  color: AppColors.indigo,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSwitcher(
                      duration: AppMotion.duration(context, AppMotion.micro),
                      child: Text(
                        count == 1 ? '1 flashcard' : '$count flashcards',
                        key: ValueKey(count),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      count > 0
                          ? 'Ready for active recall'
                          : 'Generate a summary to create cards',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedPressable(
                onTap: onStudy ?? onGenerateTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: count > 0
                        ? AppColors.indigo
                        : AppColors.surfaceLow(context),
                    borderRadius: BorderRadius.circular(AppRadii.full),
                  ),
                  child: Text(
                    count > 0 ? 'Study' : 'Summary',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: count > 0
                          ? Colors.white
                          : AppColors.textSecondary(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
