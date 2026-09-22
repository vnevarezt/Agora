import 'package:flutter/material.dart';

import 'dimens.dart';
import 'tokens.dart';

/// Text styles that do not fit in the Material TextTheme.
abstract final class AppText {
  static const String family = 'Manrope';
  static const String monoFamily = 'JetBrainsMono';

  // ---- type scale ---------------------------------------------------------
  // Every font size in the app comes from here; a bare number at a call site
  // is drift. Deliberately coarse at seven steps — the free-form scale this
  // replaces had grown to nineteen distinct values between 9.5 and 19 with no
  // rule for choosing among them, which is why equivalent elements on
  // different screens did not match.

  /// Uppercase labels and badges. The floor: nothing renders smaller.
  static const double micro = 10.5;

  /// Secondary and helper text.
  static const double caption = 11.5;

  /// Dense supporting text inside cards and rows.
  static const double small = 12.5;

  /// Default reading size.
  static const double body = 13.5;

  /// Emphasised body: primary names, list item titles.
  static const double bodyLarge = 15;

  /// Section and modal titles.
  static const double title = 16.5;

  /// Screen titles and large counts.
  static const double display = 19;

  /// The same screen title with room to breathe. Every top-level view sets its
  /// heading to [display] on a phone and this on anything wider; it is the one
  /// step that exists only above the mobile breakpoint.
  static const double displayLarge = 21;

  /// The product name set as type, on the cover screen only. It belongs to the
  /// mark rather than to the interface — everything else on that screen is
  /// arranged around it — which is why it sits this far above [displayLarge]
  /// and why nothing else may use it.
  static const double brand = 30;

  /// JetBrains Mono for times, codes and percentages (tabular figures).
  static TextStyle mono({
    double size = small,
    FontWeight weight = FontWeight.w600,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: monoFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// Small uppercase labels (field, slot and picker-group labels).
  /// The text must be passed already uppercased. [labelSentence] is the same
  /// footprint for a label whose text stays in its own case.
  static TextStyle label({double size = micro, Color? color}) {
    return TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.45,
      color: color,
    );
  }

  /// [label]'s size and weight without its +0.45 tracking: that value is
  /// tuned for capital letterforms and reads loose set under text the caller
  /// keeps in its own case — a group name typed by the congregation, say,
  /// rather than fixed uppercase chrome.
  static TextStyle labelSentence({double size = micro, Color? color}) {
    return TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: color);
  }
}

/// Icon sizes, named by the role the icon plays rather than by its number.
///
/// Same reasoning as the type scale above, and the same history: nine sizes
/// were in use, five of them between 15 and 19 — a spread nobody can tell
/// apart at a glance but which leaves equivalent icons misaligned from one
/// screen to the next.
abstract final class AppIcon {
  /// Inside a chip, badge or pill, set against small text.
  static const double inline = 13;

  /// The default: buttons, list rows, toolbars.
  static const double control = 17;

  /// A navigation destination. Its own step because the rail and the bottom
  /// bar had drifted apart (21 on desktop, 24 on mobile) for the same three
  /// destinations; 24 is Material's own value for a bar destination.
  static const double nav = 24;

  /// Carries a section or an empty state on its own.
  static const double feature = 26;

  /// Brand marks and the icon of a full-screen empty state.
  static const double hero = 40;
}

/// Builds the app [ThemeData] from a palette tokens.
ThemeData buildAppTheme(AppTokens t, Brightness brightness) {
  final esClaro = brightness == Brightness.light;

  final scheme = ColorScheme(
    brightness: brightness,
    primary: t.accent,
    onPrimary: t.accentInk,
    secondary: t.accentSoft,
    onSecondary: t.accentStrong,
    error: esClaro ? const Color(0xFFB3261E) : const Color(0xFFF2B8B5),
    onError: esClaro ? Colors.white : const Color(0xFF601410),
    surface: t.surface,
    onSurface: t.text,
    surfaceContainerHighest: t.surface2,
    outline: t.border,
    outlineVariant: t.border2,
  );

  OutlineInputBorder border(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(Dimens.rControl),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: t.bg,
    fontFamily: AppText.family,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    dividerColor: t.border,
    extensions: [t],
    textTheme: TextTheme(
      bodyLarge: TextStyle(
        fontSize: AppText.bodyLarge,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        color: t.text,
      ),
      bodyMedium: TextStyle(
        fontSize: AppText.body,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: t.text,
      ),
      bodySmall: TextStyle(
        fontSize: AppText.caption,
        fontWeight: FontWeight.w600,
        color: t.textDim,
      ),
      titleLarge: TextStyle(
        fontSize: AppText.title,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: t.text,
      ),
      titleMedium: TextStyle(
        fontSize: AppText.bodyLarge,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.15,
        color: t.text,
      ),
      labelLarge: TextStyle(
        fontSize: AppText.body,
        fontWeight: FontWeight.w700,
        color: t.text,
      ),
    ),
    iconTheme: IconThemeData(color: t.textDim, size: 19),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: t.surface2,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Space.s12,
        vertical: Space.s12,
      ),
      hintStyle: TextStyle(
        color: t.textMute,
        fontWeight: FontWeight.w600,
        fontSize: AppText.body,
      ),
      // borderControl, not border: the outline is what identifies the field.
      border: border(t.borderControl),
      enabledBorder: border(t.borderControl),
      focusedBorder: border(t.accent, 1.5),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: t.accent,
      selectionColor: t.accentSoft,
      selectionHandleColor: t.accent,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      // Disabled is resolved, not left to Material: this theme replaces the
      // whole track colour, so without the branch a switch nobody may touch
      // painted the full accent and read as operable. Same expression of
      // "disabled" as AppButton — the resting colour at reduced alpha.
      trackColor: WidgetStateProperty.resolveWith((s) {
        final on = s.contains(WidgetState.selected) ? t.accent : t.border;
        return s.contains(WidgetState.disabled)
            ? on.withValues(alpha: 0.38)
            : on;
      }),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(99),
      thumbColor: WidgetStatePropertyAll(t.border),
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: TextStyle(
        color: t.surface,
        fontSize: AppText.small,
        fontWeight: FontWeight.w600,
      ),
      decoration: BoxDecoration(
        color: t.text,
        borderRadius: BorderRadius.circular(8),
      ),
    ),
    // No snackBarTheme: showAppSnack paints the bar itself, on `surface`
    // rather than on inverted ink. The inverted ground swapped between themes,
    // so no single value for the success or failure mark could clear 3:1
    // against it in both — see lib/ui/widgets/app_snack_bar.dart.
  );
}
