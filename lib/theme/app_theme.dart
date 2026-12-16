import 'package:material_ui/material_ui.dart';

/// Design tokens and motion helpers derived from the LectureLens Stitch
/// "Indigo Study" design system (Material 3, #3D5AFE primary, calm surfaces).
abstract final class AppColors {
  // Brand & Primary
  static const indigo = Color(0xFF3D5AFE);
  static const indigoDeep = Color(0xFF183CE6);
  static const indigoSoft = Color(0xFFEEF1FF);
  static const indigoContainer = Color(0xFFDEE0FF);
  static const indigoBorder = Color(0xFFBBC3FF);

  // Record Accent
  static const recordRed = Color(0xFFE53935);
  static const recordRedSoft = Color(0xFFFFDAD6);
  static const recordRedDark = Color(0xFFBA1A1A);

  // Semantic
  static const success = Color(0xFF16A34A);
  static const successSoft = Color(0xFFDCFCE7);
  static const warning = Color(0xFFD97706);
  static const warningSoft = Color(0xFFFEF3C7);

  // Light Surfaces & Neutrals
  static const canvasLight = Color(0xFFF8F9FC);
  static const surfaceLowLight = Color(0xFFF3F3F4);
  static const cardLight = Color(0xFFFFFFFF);
  static const textPrimaryLight = Color(0xFF1A1C1C);
  static const textSecondaryLight = Color(0xFF444656);
  static const textMutedLight = Color(0xFF757688);
  static const borderLight = Color(0xFFE2E4EE);

  // Dark Surfaces & Neutrals
  static const canvasDark = Color(0xFF101218);
  static const surfaceLowDark = Color(0xFF1A1D26);
  static const cardDark = Color(0xFF1E222E);
  static const textPrimaryDark = Color(0xFFF1F2F6);
  static const textSecondaryDark = Color(0xFFB8BCCB);
  static const textMutedDark = Color(0xFF8B90A3);
  static const borderDark = Color(0xFF2D3242);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color canvas(BuildContext context) =>
      isDark(context) ? canvasDark : canvasLight;

  static Color surfaceLow(BuildContext context) =>
      isDark(context) ? surfaceLowDark : surfaceLowLight;

  static Color card(BuildContext context) =>
      isDark(context) ? cardDark : cardLight;

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? textPrimaryDark : textPrimaryLight;

  static Color textSecondary(BuildContext context) =>
      isDark(context) ? textSecondaryDark : textSecondaryLight;

  static Color textMuted(BuildContext context) =>
      isDark(context) ? textMutedDark : textMutedLight;

  static Color border(BuildContext context) =>
      isDark(context) ? borderDark : borderLight;

  static Color pillBg(BuildContext context) =>
      isDark(context) ? indigo.withValues(alpha: 0.22) : indigoSoft;

  static Color pillFg(BuildContext context) =>
      isDark(context) ? const Color(0xFFBBC3FF) : indigo;
}

/// Shared spacing, radii, and card decorations matching Stitch tokens.
abstract final class AppRadii {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const full = 999.0;
}

/// Consistent motion timings, spring curves, reduced-motion checks, and
/// test-safe infinite-loop gating so `pumpAndSettle` never hangs.
abstract final class AppMotion {
  static const micro = Duration(milliseconds: 180);
  static const transition = Duration(milliseconds: 340);
  static const flip = Duration(milliseconds: 420);
  static const staggerStep = Duration(milliseconds: 55);

  static const Curve springOut = Curves.easeOutBack;
  static const Curve decelerate = Curves.easeOutCubic;

  /// Optional override for tests that explicitly pump animation frames.
  static bool? overrideLoopsForTest;

  static bool get _isInWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('TestWidgets');

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static bool shouldLoop(BuildContext context) {
    if (reduced(context)) return false;
    if (overrideLoopsForTest != null) return overrideLoopsForTest!;
    return !_isInWidgetTest;
  }

  static Duration duration(BuildContext context, Duration base) =>
      reduced(context) ? Duration.zero : base;

  /// Smooth shared fade + slight slide transition between screens.
  static PageRoute<T> route<T>(Widget page) {
    return PageRouteBuilder<T>(
      transitionDuration: transition,
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (reduced(context)) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: decelerate,
          reverseCurve: Curves.easeInCubic,
        );
        final offset = Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(curved);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(position: offset, child: child),
        );
      },
    );
  }
}

/// Reusable card decoration matching Stitch's crisp hairline + subtle shadow.
BoxDecoration appCardDecoration(
  BuildContext context, {
  double radius = AppRadii.lg,
  Color? color,
  Color? borderColor,
  bool elevated = true,
}) {
  final isDark = AppColors.isDark(context);
  return BoxDecoration(
    color: color ?? AppColors.card(context),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: borderColor ?? AppColors.border(context),
      width: 1,
    ),
    boxShadow: elevated && !isDark
        ? [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.04),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ]
        : null,
  );
}
