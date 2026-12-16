import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../services/database_helper.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_pressable.dart';
import '../widgets/waveform_bars.dart';
import 'home_screen.dart';

/// First-run onboarding: three pages explaining record → transcript/notes →
/// summary & flashcards. Shown once; the choice is stored in SQLite settings.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  int _page = 0;

  static const _slides = [
    _OnboardingSlideData(
      title: 'Record the lecture',
      body:
          'Tap "Record lecture" and LectureLens captures the audio on your '
          'phone. While you record, your phone\'s own speech recogniser '
          'transcribes the lecture live — no server, no upload.',
    ),
    _OnboardingSlideData(
      title: 'Read it back, add your notes',
      body:
          'After class, replay the audio, read the full transcript, and '
          'write your own notes alongside it. Everything is stored on '
          'this device, in a local database.',
    ),
    _OnboardingSlideData(
      title: 'Summarise with your own Gemini key',
      body:
          'Paste your Gemini API key in Settings and LectureLens turns '
          'the transcript into a short summary, key points, and '
          'flashcards you can flip through. No key, no summary — the app '
          'never fakes one.',
    ),
  ];

  Future<void> _finish() async {
    await DatabaseHelper.instance.setSetting(
      DatabaseHelper.settingOnboardingDone,
      'true',
    );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      AppMotion.route(const HomeScreen()),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _slides.length - 1;
    final reduced = AppMotion.reduced(context);

    return Scaffold(
      backgroundColor: AppColors.card(context),
      body: SafeArea(
        child: Column(
          children: [
            // Top bar: brand mark + Skip
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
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
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _finish,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary(context),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                    child: const Text(
                      'Skip',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

            // Slide PageView
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  final slide = _slides[i];
                  return LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 12,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: (constraints.maxHeight - 24).clamp(
                            0,
                            double.infinity,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _OnboardingIllustration(index: i),
                            const SizedBox(height: 28),
                            Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                height: 1.2,
                                color: AppColors.textPrimary(context),
                              ),
                            )
                                .animate(
                                  key: ValueKey('title_$i'),
                                  target: reduced ? 0 : 1,
                                )
                                .fadeIn(
                                  duration: 280.ms,
                                  curve: AppMotion.decelerate,
                                )
                                .slideY(
                                    begin: 0.08, end: 0, duration: 280.ms),
                            const SizedBox(height: 14),
                            Text(
                              slide.body,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                height: 1.55,
                                color: AppColors.textSecondary(context),
                              ),
                            )
                                .animate(
                                  key: ValueKey('body_$i'),
                                  target: reduced ? 0 : 1,
                                )
                                .fadeIn(
                                  delay: 60.ms,
                                  duration: 280.ms,
                                  curve: AppMotion.decelerate,
                                )
                                .slideY(
                                  begin: 0.08,
                                  end: 0,
                                  delay: 60.ms,
                                  duration: 280.ms,
                                ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Animated 3-dot pill indicator
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_slides.length, (i) {
                final active = i == _page;
                return GestureDetector(
                  onTap: () {
                    _pageController.animateToPage(
                      i,
                      duration: AppMotion.duration(
                        context,
                        AppMotion.transition,
                      ),
                      curve: AppMotion.decelerate,
                    );
                  },
                  child: AnimatedContainer(
                    duration: AppMotion.duration(
                      context,
                      const Duration(milliseconds: 260),
                    ),
                    curve: AppMotion.decelerate,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 28 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadii.full),
                      color: active
                          ? AppColors.indigo
                          : AppColors.border(context),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 24),

            // Full-width Indigo CTA
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: AnimatedPressable(
                onTap: last
                    ? _finish
                    : () {
                        _pageController.nextPage(
                          duration: AppMotion.duration(
                            context,
                            AppMotion.transition,
                          ),
                          curve: AppMotion.decelerate,
                        );
                      },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: AppColors.indigo,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.indigo.withValues(alpha: 0.28),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: AnimatedSwitcher(
                    duration: AppMotion.duration(context, AppMotion.micro),
                    child: Row(
                      key: ValueKey(last),
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          last ? 'Start recording' : 'Next',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          last
                              ? Icons.mic_rounded
                              : Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ],
                    ),
                  ),
                ),
              ).animate(target: reduced ? 0 : 1).fadeIn(duration: 320.ms),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingSlideData {
  final String title;
  final String body;

  const _OnboardingSlideData({required this.title, required this.body});
}

class _OnboardingIllustration extends StatelessWidget {
  final int index;

  const _OnboardingIllustration({required this.index});

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);

    Widget centerMotif;
    switch (index) {
      case 0:
        centerMotif = Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          decoration: appCardDecoration(context, radius: 24),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const WaveformBars(
                heights: [0.38, 0.72, 0.95, 0.56],
                animate: true,
                barWidth: 5,
                spacing: 5,
                maxHeight: 46,
              ),
              const SizedBox(width: 12),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.indigo,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.indigo.withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.mic_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              const WaveformBars(
                heights: [0.56, 0.95, 0.72, 0.38],
                animate: true,
                barWidth: 5,
                spacing: 5,
                maxHeight: 46,
              ),
            ],
          ),
        );
      case 1:
        centerMotif = Container(
          width: 210,
          padding: const EdgeInsets.all(18),
          decoration: appCardDecoration(context, radius: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.indigo,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: WaveformBars(
                      heights: [0.4, 0.8, 0.6, 1.0, 0.5, 0.85, 0.45, 0.7],
                      progress: 0.55,
                      barWidth: 3.5,
                      spacing: 4,
                      maxHeight: 24,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    Icons.edit_note_rounded,
                    size: 18,
                    color: AppColors.indigo,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.pillBg(context),
                        borderRadius: BorderRadius.circular(AppRadii.full),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                height: 8,
                margin: const EdgeInsets.only(right: 36),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLow(context),
                  borderRadius: BorderRadius.circular(AppRadii.full),
                ),
              ),
            ],
          ),
        );
      default:
        centerMotif = SizedBox(
          width: 210,
          height: 132,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                bottom: 0,
                child: Container(
                  width: 176,
                  height: 98,
                  decoration: appCardDecoration(context, radius: 18),
                ),
              ),
              Positioned(
                bottom: 8,
                child: Container(
                  width: 192,
                  height: 104,
                  decoration: appCardDecoration(context, radius: 18),
                ),
              ),
              Positioned(
                bottom: 16,
                child: Container(
                  width: 206,
                  height: 108,
                  padding: const EdgeInsets.all(16),
                  decoration: appCardDecoration(
                    context,
                    radius: 20,
                    borderColor: AppColors.indigoBorder,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.pillBg(context),
                              borderRadius:
                                  BorderRadius.circular(AppRadii.full),
                            ),
                            child: Text(
                              'FLASHCARD',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.pillFg(context),
                              ),
                            ),
                          ),
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 18,
                            color: AppColors.indigo,
                          ),
                        ],
                      ),
                      Container(
                        height: 9,
                        width: 132,
                        decoration: BoxDecoration(
                          color: AppColors.textPrimary(context)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadii.full),
                        ),
                      ),
                      Container(
                        height: 8,
                        width: 92,
                        decoration: BoxDecoration(
                          color: AppColors.pillBg(context),
                          borderRadius: BorderRadius.circular(AppRadii.full),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
    }

    final halo = SizedBox(
      width: 248,
      height: 248,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 224,
            height: 224,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.pillBg(context).withValues(alpha: 0.55),
            ),
          ),
          Container(
            width: 168,
            height: 168,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.pillBg(context),
            ),
          ),
          Positioned(
            top: 22,
            right: 28,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.indigo.withValues(alpha: 0.35),
              ),
            ),
          ),
          Positioned(
            bottom: 26,
            left: 24,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.indigo.withValues(alpha: 0.45),
              ),
            ),
          ),
          centerMotif,
        ],
      ),
    );

    if (reduced) return halo;
    return halo
        .animate(key: ValueKey(index))
        .fadeIn(duration: 320.ms, curve: AppMotion.decelerate)
        .scale(
          begin: const Offset(0.94, 0.94),
          end: const Offset(1.0, 1.0),
          duration: 360.ms,
          curve: AppMotion.springOut,
        );
  }
}
