import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../models/lecture.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_pressable.dart';
import '../widgets/skeleton_loader.dart';

/// Flashcard study view: stacked deck visual, 3D tap-to-flip card, swipeable
/// pager, animated progress bar, and Know / Don't know persistence in SQLite.
class FlashcardsScreen extends StatefulWidget {
  final int lectureId;
  final String title;

  const FlashcardsScreen({
    super.key,
    required this.lectureId,
    required this.title,
  });

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> {
  final _db = DatabaseHelper.instance;
  final _pageController = PageController();

  List<Flashcard> _cards = [];
  bool _loading = true;
  bool _flipped = false;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final cards = await _db.getFlashcards(widget.lectureId);
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _loading = false;
      _index = 0;
      _flipped = false;
    });
  }

  Future<void> _mark(bool known) async {
    if (_cards.isEmpty) return;
    final card = _cards[_index];
    await _db.setFlashcardKnown(card.id!, known);
    final updated = await _db.getFlashcards(widget.lectureId);
    if (!mounted) return;
    setState(() {
      _cards = updated;
      _flipped = false;
    });
    if (_index < _cards.length - 1) {
      _pageController.nextPage(
        duration: AppMotion.duration(context, const Duration(milliseconds: 280)),
        curve: AppMotion.decelerate,
      );
    } else {
      final knownTotal = updated.where((c) => c.known).length;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Deck complete — $knownTotal of ${updated.length} cards marked known.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final knownCount = _cards.where((c) => c.known).length;
    final progress = _cards.isEmpty ? 0.0 : (_index + 1) / _cards.length;
    final reduced = AppMotion.reduced(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      body: SafeArea(
        child: Column(
          children: [
            // Top bar with close button, lecture title, and N / Total counter
            Container(
              color: AppColors.card(context),
              child: Column(
                children: [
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
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        Expanded(
                          child: Text(
                            widget.title,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _cards.isEmpty
                              ? '0 / 0'
                              : '${_index + 1} / ${_cards.length}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary(context),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Animated thin Indigo progress bar
                  Container(
                    height: 4,
                    width: double.infinity,
                    color: AppColors.surfaceLow(context),
                    alignment: Alignment.centerLeft,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: progress),
                      duration: AppMotion.duration(
                        context,
                        AppMotion.transition,
                      ),
                      curve: AppMotion.decelerate,
                      builder: (context, value, _) {
                        return FractionallySizedBox(
                          widthFactor: value.clamp(0.0, 1.0),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: AppColors.indigo,
                              borderRadius: BorderRadius.horizontal(
                                right: Radius.circular(AppRadii.full),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: AnimatedSwitcher(
                duration: AppMotion.duration(context, AppMotion.transition),
                child: _loading
                    ? const LectureListSkeleton(
                        key: ValueKey('skeleton'),
                        itemCount: 2,
                      )
                    : _cards.isEmpty
                        ? Center(
                            key: const ValueKey('empty'),
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 68,
                                    height: 68,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.pillBg(context),
                                    ),
                                    child: Icon(
                                      Icons.style_rounded,
                                      size: 32,
                                      color: AppColors.indigo,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'No flashcards for this lecture yet',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary(context),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Generate a summary from the Summary tab and '
                                    'flashcards will appear here.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.5,
                                      color: AppColors.textSecondary(context),
                                    ),
                                  ),
                                ],
                              )
                                  .animate(target: reduced ? 0 : 1)
                                  .fadeIn(duration: 280.ms)
                                  .scale(
                                    begin: const Offset(0.95, 0.95),
                                    end: const Offset(1, 1),
                                    duration: 280.ms,
                                    curve: AppMotion.springOut,
                                  ),
                            ),
                          )
                        : Column(
                            key: const ValueKey('deck'),
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 14, 20, 4),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.pillBg(context),
                                        borderRadius: BorderRadius.circular(
                                          AppRadii.full,
                                        ),
                                      ),
                                      child: AnimatedSwitcher(
                                        duration: AppMotion.duration(
                                          context,
                                          AppMotion.micro,
                                        ),
                                        child: Text(
                                          '$knownCount known',
                                          key: ValueKey(knownCount),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.pillFg(context),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Deck-stack + 3D Flippable Card Pager
                              Expanded(
                                child: PageView.builder(
                                  controller: _pageController,
                                  itemCount: _cards.length,
                                  onPageChanged: (i) {
                                    setState(() {
                                      _index = i;
                                      _flipped = false;
                                    });
                                  },
                                  itemBuilder: (context, i) {
                                    final card = _cards[i];
                                    final activeFlip =
                                        i == _index ? _flipped : false;
                                    final deckCard = Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        20,
                                        12,
                                        20,
                                        24,
                                      ),
                                      child: _DeckStackedFlashcard(
                                        cardNumber: i + 1,
                                        card: card,
                                        flipped: activeFlip,
                                        onTap: () => setState(
                                          () => _flipped = !_flipped,
                                        ),
                                      ),
                                    );
                                    if (reduced) return deckCard;
                                    return deckCard
                                        .animate()
                                        .fadeIn(duration: 240.ms);
                                  },
                                ),
                              ),

                              // Side-by-side Don't know & Know buttons
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  4,
                                  20,
                                  24,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: AnimatedPressable(
                                        onTap: () => _mark(false),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 16,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.card(context),
                                            borderRadius: BorderRadius.circular(
                                              AppRadii.md,
                                            ),
                                            border: Border.all(
                                              color: AppColors.border(context),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.replay_rounded,
                                                size: 19,
                                                color: AppColors.textSecondary(
                                                  context,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                "Don't know",
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.textPrimary(
                                                    context,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: AnimatedPressable(
                                        onTap: () => _mark(true),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 16,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.indigo,
                                            borderRadius: BorderRadius.circular(
                                              AppRadii.md,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: AppColors.indigo
                                                    .withValues(alpha: 0.25),
                                                blurRadius: 12,
                                                offset: const Offset(0, 4),
                                              ),
                                            ],
                                          ),
                                          child: const Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.check_rounded,
                                                size: 19,
                                                color: Colors.white,
                                              ),
                                              SizedBox(width: 8),
                                              Text(
                                                'Know',
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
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

class _DeckStackedFlashcard extends StatefulWidget {
  final int cardNumber;
  final Flashcard card;
  final bool flipped;
  final VoidCallback onTap;

  const _DeckStackedFlashcard({
    required this.cardNumber,
    required this.card,
    required this.flipped,
    required this.onTap,
  });

  @override
  State<_DeckStackedFlashcard> createState() => _DeckStackedFlashcardState();
}

class _DeckStackedFlashcardState extends State<_DeckStackedFlashcard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipController;
  late final Animation<double> _flipAnimation;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: AppMotion.flip,
      value: widget.flipped ? 1.0 : 0.0,
    );
    _flipAnimation = CurvedAnimation(
      parent: _flipController,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant _DeckStackedFlashcard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flipped != widget.flipped) {
      if (AppMotion.reduced(context)) {
        _flipController.value = widget.flipped ? 1.0 : 0.0;
      } else if (widget.flipped) {
        _flipController.forward();
      } else {
        _flipController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Deepest stacked deck layer
        Positioned(
          left: 16,
          right: 16,
          top: 16,
          bottom: -14,
          child: Transform.scale(
            scale: 0.94,
            alignment: Alignment.bottomCenter,
            child: Container(
              decoration: appCardDecoration(
                context,
                radius: AppRadii.xl,
                elevated: false,
              ),
            ),
          ),
        ),
        // Middle stacked deck layer
        Positioned(
          left: 8,
          right: 8,
          top: 8,
          bottom: -7,
          child: Transform.scale(
            scale: 0.97,
            alignment: Alignment.bottomCenter,
            child: Container(
              decoration: appCardDecoration(
                context,
                radius: AppRadii.xl,
                elevated: false,
              ),
            ),
          ),
        ),
        // Active flippable card
        GestureDetector(
          onTap: widget.onTap,
          child: AnimatedBuilder(
            animation: _flipAnimation,
            builder: (context, _) {
              final angle = _flipAnimation.value * math.pi;
              final showBack = angle > math.pi / 2;
              final displayAngle = showBack ? angle - math.pi : angle;

              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(displayAngle),
                child: _FlashcardFace(
                  isAnswer: showBack,
                  cardNumber: widget.cardNumber,
                  text: showBack ? widget.card.answer : widget.card.question,
                  known: widget.card.known,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FlashcardFace extends StatelessWidget {
  final bool isAnswer;
  final int cardNumber;
  final String text;
  final bool known;

  const _FlashcardFace({
    required this.isAnswer,
    required this.cardNumber,
    required this.text,
    required this.known,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: appCardDecoration(
        context,
        radius: AppRadii.xl,
        borderColor: isAnswer ? AppColors.indigoBorder : AppColors.border(context),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: isAnswer
                      ? AppColors.indigo
                      : AppColors.pillBg(context),
                  borderRadius: BorderRadius.circular(AppRadii.full),
                ),
                child: Text(
                  isAnswer ? 'ANSWER' : 'QUESTION',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: isAnswer ? Colors.white : AppColors.pillFg(context),
                  ),
                ),
              ),
              const Spacer(),
              if (known)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: AppColors.success,
                  ),
                ),
              Text(
                'Card $cardNumber',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted(context),
                ),
              ),
            ],
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isAnswer ? 18 : 21,
                    fontWeight: isAnswer ? FontWeight.w500 : FontWeight.w600,
                    height: 1.45,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isAnswer
                    ? Icons.refresh_rounded
                    : Icons.touch_app_rounded,
                size: 16,
                color: AppColors.textMuted(context),
              ),
              const SizedBox(width: 6),
              Text(
                isAnswer ? 'Tap card to show question' : 'Tap card to flip',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
