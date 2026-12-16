import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../models/lecture.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_pressable.dart';
import '../widgets/lecture_card.dart';
import '../widgets/pulsing_record_button.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/waveform_bars.dart';
import 'lecture_detail_screen.dart';
import 'record_screen.dart';
import 'settings_screen.dart';

enum _LectureFilter { all, withSummary, withFlashcards }

/// Lecture list: search, filter, open, delete. Starts empty — lectures only
/// appear once the user records one.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _db = DatabaseHelper.instance;
  final _searchController = TextEditingController();

  List<Lecture> _lectures = [];
  Map<int, int> _flashcardCounts = {};
  bool _loading = true;
  String _query = '';
  _LectureFilter _filter = _LectureFilter.all;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final lectures = await _db.getLectures(query: _query);
    final counts = <int, int>{};
    await Future.wait(
      lectures.where((l) => l.id != null).map((l) async {
        final cards = await _db.getFlashcards(l.id!);
        counts[l.id!] = cards.length;
      }),
    );
    if (!mounted) return;
    setState(() {
      _lectures = lectures;
      _flashcardCounts = counts;
      _loading = false;
    });
  }

  List<Lecture> get _filteredLectures {
    switch (_filter) {
      case _LectureFilter.all:
        return _lectures;
      case _LectureFilter.withSummary:
        return _lectures.where((l) => l.hasSummary).toList();
      case _LectureFilter.withFlashcards:
        return _lectures
            .where((l) => (_flashcardCounts[l.id] ?? 0) > 0)
            .toList();
    }
  }

  Future<void> _openRecord() async {
    final saved = await Navigator.of(context).push<bool>(
      AppMotion.route(const RecordScreen()),
    );
    if (saved == true) _load();
  }

  Future<void> _openLecture(Lecture lecture) async {
    await Navigator.of(context).push(
      AppMotion.route(LectureDetailScreen(lectureId: lecture.id!)),
    );
    _load();
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      AppMotion.route(const SettingsScreen()),
    );
    _load();
  }

  Future<void> _delete(Lecture lecture) async {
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lecture deleted')),
        );
      }
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filteredLectures;
    final reduced = AppMotion.reduced(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                // Top AppBar matching Stitch design
                Container(
                  color: AppColors.card(context),
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.pillBg(context),
                          borderRadius: BorderRadius.circular(AppRadii.md),
                        ),
                        child: Icon(
                          Icons.graphic_eq_rounded,
                          color: AppColors.indigo,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'LectureLens',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: Icon(
                          Icons.settings_rounded,
                          color: AppColors.textSecondary(context),
                        ),
                        tooltip: 'Settings',
                        onPressed: _openSettings,
                      ),
                    ],
                  ),
                ),

                // Search bar + filter chips
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                  child: Column(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.card(context),
                          borderRadius: BorderRadius.circular(AppRadii.md),
                          border: Border.all(
                            color: AppColors.border(context),
                          ),
                        ),
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Search lectures…',
                            hintStyle: TextStyle(
                              fontSize: 14,
                              color: AppColors.textMuted(context),
                            ),
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              size: 20,
                              color: AppColors.textMuted(context),
                            ),
                            suffixIcon: _query.isEmpty
                                ? null
                                : IconButton(
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: AppColors.textMuted(context),
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _query = '');
                                      _load();
                                    },
                                  ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                          ),
                          onChanged: (value) {
                            setState(() => _query = value);
                            _load();
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 34,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            _FilterChipPill(
                              label: 'All Lectures',
                              selected: _filter == _LectureFilter.all,
                              onTap: () => setState(
                                () => _filter = _LectureFilter.all,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterChipPill(
                              label: 'With Summary',
                              selected: _filter == _LectureFilter.withSummary,
                              onTap: () => setState(
                                () => _filter = _LectureFilter.withSummary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterChipPill(
                              label: 'With Flashcards',
                              selected:
                                  _filter == _LectureFilter.withFlashcards,
                              onTap: () => setState(
                                () => _filter = _LectureFilter.withFlashcards,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Main lecture list / empty / skeleton
                Expanded(
                  child: AnimatedSwitcher(
                    duration: AppMotion.duration(
                      context,
                      AppMotion.transition,
                    ),
                    switchInCurve: AppMotion.decelerate,
                    child: _loading
                        ? const LectureListSkeleton(key: ValueKey('skeleton'))
                        : visible.isEmpty
                            ? (_lectures.isEmpty && _query.isEmpty)
                                ? _EmptyState(
                                    key: const ValueKey('empty'),
                                    onRecord: _openRecord,
                                  )
                                : _FilteredEmptyState(
                                    key: const ValueKey('filtered_empty'),
                                    onClear: () {
                                      _searchController.clear();
                                      setState(() {
                                        _query = '';
                                        _filter = _LectureFilter.all;
                                      });
                                      _load();
                                    },
                                  )
                            : RefreshIndicator(
                                key: const ValueKey('list'),
                                color: AppColors.indigo,
                                onRefresh: _load,
                                child: ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    8,
                                    16,
                                    132,
                                  ),
                                  itemCount: visible.length + 1,
                                  itemBuilder: (context, index) {
                                    if (index == 0) {
                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 10),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              'Recent Lectures',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textPrimary(
                                                  context,
                                                ),
                                                letterSpacing: -0.2,
                                              ),
                                            ),
                                            AnimatedSwitcher(
                                              duration: AppMotion.duration(
                                                context,
                                                AppMotion.micro,
                                              ),
                                              child: Text(
                                                key: ValueKey(visible.length),
                                                visible.length == 1
                                                    ? '1 recording'
                                                    : '${visible.length} recordings',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w500,
                                                  color:
                                                      AppColors.textSecondary(
                                                    context,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }

                                    final cardIndex = index - 1;
                                    final lecture = visible[cardIndex];
                                    final card = Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 12),
                                      child: LectureCard(
                                        lecture: lecture,
                                        flashcardCount:
                                            _flashcardCounts[lecture.id] ?? 0,
                                        onTap: () => _openLecture(lecture),
                                        onDelete: () => _delete(lecture),
                                      ),
                                    );

                                    if (reduced) return card;
                                    final delayMs =
                                        (cardIndex * 50).clamp(0, 300);
                                    return card
                                        .animate(key: ValueKey(lecture.id))
                                        .fadeIn(
                                          delay:
                                              Duration(milliseconds: delayMs),
                                          duration: 280.ms,
                                          curve: AppMotion.decelerate,
                                        )
                                        .slideY(
                                          begin: 0.06,
                                          end: 0,
                                          delay:
                                              Duration(milliseconds: delayMs),
                                          duration: 280.ms,
                                          curve: AppMotion.decelerate,
                                        );
                                  },
                                ),
                              ),
                  ),
                ),
              ],
            ),

            // Docked bottom-center hero red record button
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  20,
                  16,
                  MediaQuery.paddingOf(context).bottom + 14,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.canvas(context).withValues(alpha: 0.0),
                      AppColors.canvas(context).withValues(alpha: 0.92),
                      AppColors.canvas(context),
                    ],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PulsingRecordButton(
                      onTap: _openRecord,
                      size: 74,
                      semanticLabel: 'Record lecture',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Record lecture',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedPressable(
      onTap: onTap,
      pressedScale: 0.95,
      child: AnimatedContainer(
        duration: AppMotion.duration(context, AppMotion.micro),
        curve: AppMotion.decelerate,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.indigo : AppColors.card(context),
          borderRadius: BorderRadius.circular(AppRadii.full),
          border: Border.all(
            color: selected ? AppColors.indigo : AppColors.border(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? Colors.white : AppColors.textSecondary(context),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onRecord;

  const _EmptyState({super.key, required this.onRecord});

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);

    final content = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 16, 32, 130),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.pillBg(context),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.mic_rounded,
                      size: 38,
                      color: AppColors.indigo,
                    ),
                    const SizedBox(height: 6),
                    const WaveformBars(
                      heights: [0.4, 0.9, 0.6, 1.0, 0.5],
                      animate: true,
                      barWidth: 3,
                      spacing: 3,
                      maxHeight: 16,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No lectures yet',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap the red record button to capture your first class. '
              'LectureLens records audio and transcribes it live on your '
              'device, so you can read, revise, and quiz yourself afterwards.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.5,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 24),
            AnimatedPressable(
              onTap: onRecord,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: AppColors.indigo,
                  borderRadius: BorderRadius.circular(AppRadii.full),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.indigo.withValues(alpha: 0.24),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.mic_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Record your first lecture',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (reduced) return content;
    return content
        .animate()
        .fadeIn(duration: 320.ms, curve: AppMotion.decelerate)
        .slideY(begin: 0.04, end: 0, duration: 320.ms);
  }
}

class _FilteredEmptyState extends StatelessWidget {
  final VoidCallback onClear;

  const _FilteredEmptyState({super.key, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 16, 32, 130),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surfaceLow(context),
              ),
              child: Icon(
                Icons.search_rounded,
                size: 26,
                color: AppColors.textMuted(context),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'No matching lectures',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Try adjusting your search or active filter.',
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: onClear,
              child: const Text('Clear filters'),
            ),
          ],
        ),
      ),
    );
  }
}
