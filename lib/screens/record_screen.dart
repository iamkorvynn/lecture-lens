import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../models/lecture.dart';
import '../services/database_helper.dart';
import '../services/recording_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_pressable.dart';
import '../widgets/pulsing_record_button.dart';
import '../widgets/waveform_bars.dart';

/// Recording screen: editable lecture title, large tabular timer, live
/// animated waveform, live on-device transcript, and hero pulsing stop button.
class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key});

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  final _service = RecordingService();
  final _titleController = TextEditingController();
  final _scrollController = ScrollController();

  bool _starting = true;
  bool _recording = false;
  bool _saving = false;
  bool _showTranscript = true;
  int _elapsed = 0;
  int _titleShakeTick = 0;
  String _liveText = '';
  String? _startError;

  @override
  void initState() {
    super.initState();
    _service.onTranscript = (text) {
      if (!mounted) return;
      setState(() => _liveText = text);
      _scrollToBottom();
    };
    _service.onElapsed = (seconds) {
      if (!mounted) return;
      setState(() => _elapsed = seconds);
    };
    _service.onError = (message) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
      );
    };
    _begin();
  }

  Future<void> _begin() async {
    final ok = await _service.start();
    if (!mounted) return;
    setState(() {
      _starting = false;
      _recording = ok;
      if (!ok) _startError = 'Recording could not start.';
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _scrollController.dispose();
    if (_recording) {
      _service.stop();
    }
    _service.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: AppMotion.duration(context, AppMotion.micro),
        curve: AppMotion.decelerate,
      );
    });
  }

  String _elapsedLabel() {
    final h = _elapsed ~/ 3600;
    final m = (_elapsed % 3600) ~/ 60;
    final s = _elapsed % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _stopAndSave() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _titleShakeTick++);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Give the lecture a title first.')),
      );
      return;
    }
    setState(() => _saving = true);
    final audioPath = await _service.stop();
    final transcript = _service.transcript;
    final lecture = Lecture(
      title: title,
      createdAt: DateTime.now(),
      durationSeconds: _elapsed,
      audioPath: audioPath ?? '',
      transcript: transcript,
    );
    await DatabaseHelper.instance.insertLecture(lecture);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _recording = false;
    });
    Navigator.of(context).pop(true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          transcript.isEmpty
              ? '"$title" saved. No speech was recognised — you can still add notes.'
              : '"$title" saved with transcript.',
        ),
      ),
    );
  }

  Future<bool> _confirmDiscard() async {
    if (!_recording) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        title: const Text('Stop recording?'),
        content: const Text(
          'The recording so far will be discarded if you leave now.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep recording'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.recordRed,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard == true;
  }

  Future<void> _handleClose() async {
    if (!_recording) {
      Navigator.of(context).pop(false);
      return;
    }
    if (await _confirmDiscard()) {
      await _service.stop();
      if (mounted) Navigator.of(context).pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);

    return PopScope(
      canPop: !_recording,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard()) {
          await _service.stop();
          if (context.mounted) Navigator.of(context).pop(false);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.card(context),
        body: SafeArea(
          child: Column(
            children: [
              // Top Bar: close, brand mark, status pill
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        color: AppColors.textSecondary(context),
                      ),
                      tooltip: 'Close',
                      onPressed: _handleClose,
                    ),
                    const Spacer(),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.graphic_eq_rounded,
                          size: 18,
                          color: AppColors.indigo,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'LectureLens',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    AnimatedContainer(
                      duration: AppMotion.duration(context, AppMotion.micro),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _recording
                            ? AppColors.recordRedSoft
                            : AppColors.surfaceLow(context),
                        borderRadius: BorderRadius.circular(AppRadii.full),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _RecordingDot(active: _recording),
                          const SizedBox(width: 6),
                          Text(
                            _starting
                                ? 'Starting'
                                : _recording
                                    ? 'Recording'
                                    : 'Stopped',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _recording
                                  ? AppColors.recordRedDark
                                  : AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Editable Lecture Title Card
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLow(context),
                          borderRadius: BorderRadius.circular(AppRadii.md),
                          border: Border.all(
                            color: _titleShakeTick > 0 &&
                                    _titleController.text.trim().isEmpty
                                ? AppColors.recordRed
                                : AppColors.border(context),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.pillBg(context),
                                    borderRadius:
                                        BorderRadius.circular(AppRadii.full),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.school_rounded,
                                        size: 14,
                                        color: AppColors.pillFg(context),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        'Lecture title',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.pillFg(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.edit_rounded,
                                      size: 13,
                                      color: AppColors.textMuted(context),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Tap to edit',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textMuted(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _titleController,
                              textCapitalization: TextCapitalization.sentences,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary(context),
                              ),
                              decoration: InputDecoration(
                                hintText: 'e.g. Biology — Cell Division',
                                hintStyle: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textMuted(context),
                                ),
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                                border: InputBorder.none,
                              ),
                            ),
                          ],
                        ),
                      )
                          .animate(
                            key: ValueKey('title_card_$_titleShakeTick'),
                            target: (!reduced && _titleShakeTick > 0) ? 1 : 0,
                          )
                          .shakeX(hz: 5, amount: 5, duration: 280.ms),

                      const SizedBox(height: 20),

                      // Centerpiece Timer + Live Waveform
                      Column(
                        children: [
                          AnimatedSwitcher(
                            duration: AppMotion.duration(
                              context,
                              AppMotion.micro,
                            ),
                            child: Text(
                              _starting
                                  ? 'Starting…'
                                  : _recording
                                      ? _elapsedLabel()
                                      : _startError ?? 'Not recording',
                              key: ValueKey('${_starting}_$_recording'),
                              style: TextStyle(
                                fontSize: _recording ? 46 : 26,
                                fontWeight: FontWeight.w700,
                                letterSpacing: _recording ? 1.5 : -0.3,
                                color: AppColors.textPrimary(context),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          WaveformBars(
                            animate: _recording,
                            barWidth: 5,
                            spacing: 5,
                            maxHeight: 68,
                            activeColor: AppColors.indigo,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _recording
                                ? 'Recording • transcribing live on this device'
                                : 'Check microphone permission and try again',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                      )
                          .animate(target: reduced ? 0 : 1)
                          .fadeIn(duration: 300.ms),

                      const SizedBox(height: 18),

                      // Live Transcript Panel (collapsible)
                      Expanded(
                        child: AnimatedSwitcher(
                          duration:
                              AppMotion.duration(context, AppMotion.transition),
                          child: _showTranscript
                              ? Container(
                                  key: const ValueKey('transcript'),
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.canvas(context),
                                    borderRadius:
                                        BorderRadius.circular(AppRadii.md),
                                    border: Border.all(
                                      color: AppColors.border(context),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.notes_rounded,
                                            size: 16,
                                            color: AppColors.indigo,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Live transcript',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary(
                                                context,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          if (_recording)
                                            Text(
                                              'On-device',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.indigo,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Expanded(
                                        child: SingleChildScrollView(
                                          controller: _scrollController,
                                          child: Text(
                                            _liveText.isEmpty
                                                ? 'Start speaking — the transcript will appear here as the lecture goes on.'
                                                : _liveText,
                                            style: TextStyle(
                                              fontSize: 14,
                                              height: 1.5,
                                              color: _liveText.isEmpty
                                                  ? AppColors.textMuted(context)
                                                  : AppColors.textPrimary(
                                                      context,
                                                    ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(key: ValueKey('hidden')),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Bottom Controls: Discard | Pulsing Stop & Save | Toggle Transcript
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _SecondaryControlButton(
                            icon: Icons.delete_outline_rounded,
                            label: 'Discard',
                            onTap: _handleClose,
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PulsingRecordButton(
                                onTap: _recording && !_saving
                                    ? _stopAndSave
                                    : null,
                                isStopIcon: true,
                                pulsing: _recording && !_saving,
                                size: 76,
                                semanticLabel: 'Stop & save lecture',
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _saving ? 'Saving…' : 'Stop & save lecture',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _recording
                                      ? AppColors.textPrimary(context)
                                      : AppColors.textMuted(context),
                                ),
                              ),
                            ],
                          ),
                          _SecondaryControlButton(
                            icon: _showTranscript
                                ? Icons.visibility_off_rounded
                                : Icons.article_rounded,
                            label: _showTranscript ? 'Focus' : 'Transcript',
                            onTap: () => setState(
                              () => _showTranscript = !_showTranscript,
                            ),
                          ),
                        ],
                      )
                          .animate(target: reduced ? 0 : 1)
                          .fadeIn(delay: 80.ms, duration: 280.ms)
                          .slideY(begin: 0.08, end: 0, delay: 80.ms, duration: 280.ms),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordingDot extends StatefulWidget {
  final bool active;

  const _RecordingDot({required this.active});

  @override
  State<_RecordingDot> createState() => _RecordingDotState();
}

class _RecordingDotState extends State<_RecordingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _looping = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _RecordingDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _sync();
    }
  }

  void _sync() {
    final run = widget.active && AppMotion.shouldLoop(context);
    if (run && !_looping) {
      _looping = true;
      _controller.repeat(reverse: true);
    } else if (!run && _looping) {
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
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final opacity = widget.active
            ? (_looping ? 0.45 + 0.55 * _controller.value : 1.0)
            : 1.0;
        return Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.active
                ? AppColors.recordRed.withValues(alpha: opacity)
                : AppColors.textMuted(context),
          ),
        );
      },
    );
  }
}

class _SecondaryControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SecondaryControlButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedPressable(
      onTap: onTap,
      pressedScale: 0.92,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceLow(context),
              border: Border.all(color: AppColors.border(context)),
            ),
            child: Icon(
              icon,
              size: 22,
              color: AppColors.textPrimary(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}
