import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../services/database_helper.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_pressable.dart';
import '../widgets/skeleton_loader.dart';

/// Settings screen: grouped Stitch-style white cards for Gemini API key,
/// real local storage usage, app guide, and clear-all-data action.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _db = DatabaseHelper.instance;
  final _keyController = TextEditingController();

  bool _loading = true;
  bool _keySaved = false;
  bool _obscured = true;
  bool _saving = false;
  int _lectureCount = 0;
  int _totalAudioBytes = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final key = await _db.getGeminiKey();
    final lectures = await _db.getLectures();
    int bytes = 0;
    for (final lecture in lectures) {
      if (lecture.audioPath.isNotEmpty) {
        final f = File(lecture.audioPath);
        if (await f.exists()) {
          bytes += await f.length();
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _keyController.text = key ?? '';
      _keySaved = key != null && key.trim().isNotEmpty;
      _lectureCount = lectures.length;
      _totalAudioBytes = bytes;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _saveKey() async {
    final key = _keyController.text.trim();
    setState(() => _saving = true);
    if (key.isEmpty) {
      await _db.deleteSetting(DatabaseHelper.settingGeminiKey);
    } else {
      await _db.setSetting(DatabaseHelper.settingGeminiKey, key);
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _keySaved = key.isNotEmpty;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          key.isEmpty
              ? 'Gemini API key removed. Summaries are now off.'
              : 'Gemini API key saved on this device.',
        ),
      ),
    );
  }

  void _openGeminiKeySheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.viewInsetsOf(context).bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Gemini API key',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Stored only in this phone\'s local database. Sent only '
                    'to Google\'s Gemini API when you tap "Generate summary".',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _keyController,
                    obscureText: _obscured,
                    decoration: InputDecoration(
                      labelText: 'Gemini API key',
                      hintText: 'AIza…',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadii.md),
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscured
                              ? Icons.visibility_rounded
                              : Icons.visibility_off_rounded,
                        ),
                        onPressed: () {
                          setState(() => _obscured = !_obscured);
                          setSheetState(() {});
                        },
                      ),
                    ),
                    onChanged: (_) => setSheetState(() {}),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.indigo,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.md),
                      ),
                    ),
                    onPressed: _saving
                        ? null
                        : () async {
                            await _saveKey();
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                          },
                    icon: const Icon(Icons.save_rounded, size: 18),
                    label: Text(
                      _saving
                          ? 'Saving…'
                          : _keyController.text.trim().isEmpty
                              ? 'Remove key'
                              : 'Save key',
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openInfoSheet({
    required String title,
    required String body,
  }) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              body,
              style: TextStyle(
                fontSize: 14,
                height: 1.55,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 18),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClearAllData() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        title: const Text('Clear all data?'),
        content: Text(
          'This will permanently delete all $_lectureCount recorded '
          '${_lectureCount == 1 ? 'lecture' : 'lectures'}, transcripts, '
          'summaries, and flashcards from this device.',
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
            child: const Text('Clear data'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      final lectures = await _db.getLectures();
      for (final lecture in lectures) {
        await _db.deleteLecture(lecture);
      }
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All local lecture data cleared.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
        title: Text(
          'Settings',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: AppColors.textPrimary(context),
          ),
        ),
      ),
      body: AnimatedSwitcher(
        duration: AppMotion.duration(context, AppMotion.transition),
        child: _loading
            ? const LectureListSkeleton(
                key: ValueKey('skeleton'),
                itemCount: 3,
              )
            : SingleChildScrollView(
                key: const ValueKey('settings_body'),
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _SectionLabel('GEMINI AI'),
                    const SizedBox(height: 8),
                    Container(
                      decoration:
                          appCardDecoration(context, radius: AppRadii.md),
                      child: Column(
                        children: [
                          _SettingsRow(
                            icon: Icons.key_rounded,
                            title: 'Gemini API key',
                            subtitle: _keySaved
                                ? 'Configured — summaries enabled'
                                : 'Not set — tap to add your own key',
                            onTap: _openGeminiKeySheet,
                          ),
                          Divider(
                            height: 1,
                            indent: 68,
                            color: AppColors.border(context),
                          ),
                          _SettingsRow(
                            icon: Icons.auto_awesome_rounded,
                            title: 'How to get a key',
                            subtitle: 'Google AI Studio free-tier setup',
                            onTap: () => _openInfoSheet(
                              title: 'How to get a Gemini API key',
                              body:
                                  '1. Open Google AI Studio (aistudio.google.com) in a browser.\n'
                                  '2. Sign in with a Google account and tap "Get API key".\n'
                                  '3. Create a key, copy it, and paste it in "Gemini API key".\n\n'
                                  'Free-tier usage limits apply on Google\'s side. '
                                  'LectureLens sends only the lecture transcript — never '
                                  'your audio file — to Gemini.',
                            ),
                          ),
                        ],
                      ),
                    )
                        .animate(target: reduced ? 0 : 1)
                        .fadeIn(duration: 240.ms)
                        .slideY(begin: 0.04, end: 0, duration: 240.ms),

                    const SizedBox(height: 22),
                    const _SectionLabel('STORAGE & DATA'),
                    const SizedBox(height: 8),
                    Container(
                      decoration:
                          appCardDecoration(context, radius: AppRadii.md),
                      child: Column(
                        children: [
                          _SettingsRow(
                            icon: Icons.folder_rounded,
                            title: 'Storage usage',
                            subtitle:
                                '${_formatBytes(_totalAudioBytes)} audio across '
                                '$_lectureCount ${_lectureCount == 1 ? 'lecture' : 'lectures'}',
                            onTap: () => _openInfoSheet(
                              title: 'Local storage',
                              body:
                                  'Lectures, transcripts, notes, and flashcards are '
                                  'stored locally on this device in SQLite.\n\n'
                                  'Recorded lectures: $_lectureCount\n'
                                  'Audio files size: ${_formatBytes(_totalAudioBytes)}',
                            ),
                          ),
                          Divider(
                            height: 1,
                            indent: 68,
                            color: AppColors.border(context),
                          ),
                          _SettingsRow(
                            icon: Icons.info_outline_rounded,
                            title: 'How LectureLens works',
                            subtitle: 'On-device recording • local SQLite',
                            onTap: () => _openInfoSheet(
                              title: 'How LectureLens works',
                              body:
                                  '• Record: audio is saved on this device, and your '
                                  'phone\'s own speech recogniser transcribes the lecture '
                                  'live as you record.\n'
                                  '• Revise: replay the audio, read the transcript, and '
                                  'write your own notes.\n'
                                  '• Summarise: with your Gemini key, generate a summary, '
                                  'key points, and flashcards to study from.\n\n'
                                  'All lectures, transcripts, notes, and flashcards live '
                                  'in a local database on this device.',
                            ),
                          ),
                        ],
                      ),
                    )
                        .animate(target: reduced ? 0 : 1)
                        .fadeIn(delay: 60.ms, duration: 240.ms)
                        .slideY(
                          begin: 0.04,
                          end: 0,
                          delay: 60.ms,
                          duration: 240.ms,
                        ),

                    const SizedBox(height: 22),
                    const _SectionLabel('DANGER ZONE'),
                    const SizedBox(height: 8),
                    Container(
                      decoration:
                          appCardDecoration(context, radius: AppRadii.md),
                      child: _SettingsRow(
                        icon: Icons.delete_outline_rounded,
                        title: 'Clear all data',
                        subtitle: 'Delete all lectures, transcripts & flashcards',
                        destructive: true,
                        onTap: _confirmClearAllData,
                      ),
                    )
                        .animate(target: reduced ? 0 : 1)
                        .fadeIn(delay: 120.ms, duration: 240.ms)
                        .slideY(
                          begin: 0.04,
                          end: 0,
                          delay: 120.ms,
                          duration: 240.ms,
                        ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: AppColors.textSecondary(context),
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool destructive;
  final VoidCallback onTap;

  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.destructive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final badgeBg =
        destructive ? AppColors.recordRedSoft : AppColors.pillBg(context);
    final iconColor = destructive ? AppColors.recordRedDark : AppColors.indigo;

    return AnimatedPressable(
      onTap: onTap,
      pressedScale: 0.99,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: destructive
                          ? AppColors.recordRedDark
                          : AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: destructive
                  ? AppColors.recordRedDark.withValues(alpha: 0.7)
                  : AppColors.textMuted(context),
            ),
          ],
        ),
      ),
    );
  }
}
