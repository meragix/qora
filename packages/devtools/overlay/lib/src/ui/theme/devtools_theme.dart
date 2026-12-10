import 'package:flutter/widgets.dart';

/// Color tokens of the overlay. Widgets use these semantic names only; raw
/// colors live in this file (a test enforces it).
@immutable
class DevtoolsColorTokens {
  /// Creates a token set.
  const DevtoolsColorTokens({
    required this.background,
    required this.panel,
    required this.panelSecondary,
    required this.surfaceRaised,
    required this.surfaceStrong,
    required this.rowHover,
    required this.rowSelected,
    required this.border,
    required this.divider,
    required this.accent,
    required this.onAccent,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textDisabled,
    required this.inputBackground,
    required this.inputBorder,
    required this.statusFetching,
    required this.statusPaused,
    required this.statusError,
    required this.statusStale,
    required this.statusFresh,
    required this.statusInactive,
    required this.danger,
    required this.warning,
    required this.success,
    required this.info,
    required this.jsonString,
    required this.jsonNumber,
    required this.jsonBool,
    required this.jsonNull,
    required this.jsonKey,
    required this.jsonPunctuation,
    required this.shadow,
    required this.scrim,
  });

  /// Behind the panel content (headers, toolbars).
  final Color background;

  /// The panel surface.
  final Color panel;

  /// Tab bars and secondary headers.
  final Color panelSecondary;

  /// Chips, code blocks, buttons at rest.
  final Color surfaceRaised;

  /// Pressed or highlighted surfaces.
  final Color surfaceStrong;

  /// A hovered row.
  final Color rowHover;

  /// The selected row.
  final Color rowSelected;

  /// Borders of boxes and fields.
  final Color border;

  /// Separators between rows and panes.
  final Color divider;

  /// Brand accent: the launcher, focus, selection.
  final Color accent;

  /// Text and icons on [accent] or on a status color.
  final Color onAccent;

  /// Main text.
  final Color textPrimary;

  /// Labels.
  final Color textSecondary;

  /// Metadata.
  final Color textMuted;

  /// Least important text: timestamps, hints.
  final Color textDisabled;

  /// Text field background.
  final Color inputBackground;

  /// Text field border.
  final Color inputBorder;

  /// A fetch runs.
  final Color statusFetching;

  /// A fetch waits for the network.
  final Color statusPaused;

  /// The last fetch failed.
  final Color statusError;

  /// Observed, stale data.
  final Color statusStale;

  /// Observed, fresh data.
  final Color statusFresh;

  /// Not observed.
  final Color statusInactive;

  /// Destructive actions and errors outside query status.
  final Color danger;

  /// Warnings: blocked calls, debug actions.
  final Color warning;

  /// Success outside query status.
  final Color success;

  /// Neutral information: queued calls, mutation keys.
  final Color info;

  /// JSON strings.
  final Color jsonString;

  /// JSON numbers.
  final Color jsonNumber;

  /// JSON booleans.
  final Color jsonBool;

  /// JSON null.
  final Color jsonNull;

  /// JSON keys.
  final Color jsonKey;

  /// JSON brackets, commas and chevrons.
  final Color jsonPunctuation;

  /// Panel and launcher shadow.
  final Color shadow;

  /// Dims content behind a sheet or dialog.
  final Color scrim;

  /// The dark theme (Tailwind zinc).
  static const dark = DevtoolsColorTokens(
    background: Color(0xFF09090B),
    panel: Color(0xFF18181B),
    panelSecondary: Color(0xFF27272A),
    surfaceRaised: Color(0xFF27272A),
    surfaceStrong: Color(0xFF3F3F46),
    rowHover: Color(0xFF27272A),
    rowSelected: Color(0xFF27272A),
    border: Color(0xFF3F3F46),
    divider: Color(0xFF3F3F46),
    accent: Color(0xFFC084FC),
    onAccent: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFE4E4E7),
    textSecondary: Color(0xFFD4D4D8),
    textMuted: Color(0xFFA1A1AA),
    textDisabled: Color(0xFF71717A),
    inputBackground: Color(0xFF18181B),
    inputBorder: Color(0xFF3F3F46),
    statusFetching: Color(0xFF60A5FA),
    statusPaused: Color(0xFFC084FC),
    statusError: Color(0xFFF87171),
    statusStale: Color(0xFFFACC15),
    statusFresh: Color(0xFF4ADE80),
    statusInactive: Color(0xFFA1A1AA),
    danger: Color(0xFFF87171),
    warning: Color(0xFFFB923C),
    success: Color(0xFF34D399),
    info: Color(0xFF22D3EE),
    jsonString: Color(0xFF4ADE80),
    jsonNumber: Color(0xFF60A5FA),
    jsonBool: Color(0xFFFB923C),
    jsonNull: Color(0xFFC084FC),
    jsonKey: Color(0xFF22D3EE),
    jsonPunctuation: Color(0xFF71717A),
    shadow: Color(0x66000000),
    scrim: Color(0x4D000000),
  );

  /// The light theme (Tailwind zinc, 600 and 700 tones for contrast on
  /// white).
  static const light = DevtoolsColorTokens(
    background: Color(0xFFF4F4F5),
    panel: Color(0xFFFFFFFF),
    panelSecondary: Color(0xFFF4F4F5),
    surfaceRaised: Color(0xFFF4F4F5),
    surfaceStrong: Color(0xFFE4E4E7),
    rowHover: Color(0xFFF4F4F5),
    rowSelected: Color(0xFFE4E4E7),
    border: Color(0xFFD4D4D8),
    divider: Color(0xFFE4E4E7),
    accent: Color(0xFF9333EA),
    onAccent: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF18181B),
    textSecondary: Color(0xFF3F3F46),
    textMuted: Color(0xFF52525B),
    textDisabled: Color(0xFF71717A),
    inputBackground: Color(0xFFFFFFFF),
    inputBorder: Color(0xFFD4D4D8),
    statusFetching: Color(0xFF2563EB),
    statusPaused: Color(0xFF9333EA),
    statusError: Color(0xFFDC2626),
    statusStale: Color(0xFFB45309),
    statusFresh: Color(0xFF16A34A),
    statusInactive: Color(0xFF71717A),
    danger: Color(0xFFDC2626),
    warning: Color(0xFFC2410C),
    success: Color(0xFF059669),
    info: Color(0xFF0E7490),
    jsonString: Color(0xFF15803D),
    jsonNumber: Color(0xFF1D4ED8),
    jsonBool: Color(0xFFC2410C),
    jsonNull: Color(0xFF7E22CE),
    jsonKey: Color(0xFF0E7490),
    jsonPunctuation: Color(0xFF71717A),
    shadow: Color(0x29000000),
    scrim: Color(0x33000000),
  );
}

/// Text styles of the overlay, colored from a [DevtoolsColorTokens].
@immutable
class DevtoolsTextTheme {
  /// Builds the styles for [colors].
  DevtoolsTextTheme(DevtoolsColorTokens colors)
      : body =
            TextStyle(fontSize: DevtoolsFontSize.md, color: colors.textPrimary),
        bodyMuted =
            TextStyle(fontSize: DevtoolsFontSize.md, color: colors.textMuted),
        small = TextStyle(
            fontSize: DevtoolsFontSize.sm, color: colors.textDisabled),
        smallMuted =
            TextStyle(fontSize: DevtoolsFontSize.sm, color: colors.textMuted),
        sectionTitle = TextStyle(
          fontSize: DevtoolsFontSize.lg,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
        tab = TextStyle(
          fontSize: DevtoolsFontSize.xs,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
          color: colors.textSecondary,
        ),
        queryKey = TextStyle(
          fontSize: DevtoolsFontSize.md,
          fontFamily: 'monospace',
          fontWeight: FontWeight.w500,
          color: colors.textPrimary,
        ),
        queryMeta = TextStyle(
            fontSize: DevtoolsFontSize.sm, color: colors.textDisabled),
        status = const TextStyle(
          fontSize: DevtoolsFontSize.sm,
          fontWeight: FontWeight.w500,
        ),
        code = TextStyle(
          fontSize: DevtoolsFontSize.sm,
          fontFamily: 'monospace',
          color: colors.textPrimary,
        );

  /// Body text.
  final TextStyle body;

  /// Secondary body text.
  final TextStyle bodyMuted;

  /// Small, least important text.
  final TextStyle small;

  /// Small metadata.
  final TextStyle smallMuted;

  /// Section headings.
  final TextStyle sectionTitle;

  /// Tab and section labels.
  final TextStyle tab;

  /// Query keys.
  final TextStyle queryKey;

  /// Query row metadata.
  final TextStyle queryMeta;

  /// Status labels; the caller sets the status color.
  final TextStyle status;

  /// Monospace values: data, ids, timestamps.
  final TextStyle code;
}

/// Font sizes of the overlay.
abstract final class DevtoolsFontSize {
  /// Extra small.
  static const double xs = 11;

  /// Small.
  static const double sm = 12;

  /// Medium, the body size.
  static const double md = 13;

  /// Large, for headings.
  static const double lg = 14;
}

/// Colors and text styles of one overlay theme.
@immutable
class DevtoolsThemeData {
  /// Builds a theme from [colors].
  DevtoolsThemeData(this.colors)
      : text = DevtoolsTextTheme(colors),
        brightness = identical(colors, DevtoolsColorTokens.light)
            ? Brightness.light
            : Brightness.dark;

  /// The dark theme.
  static final dark = DevtoolsThemeData(DevtoolsColorTokens.dark);

  /// The light theme.
  static final light = DevtoolsThemeData(DevtoolsColorTokens.light);

  /// The theme for [brightness].
  static DevtoolsThemeData of(Brightness brightness) =>
      brightness == Brightness.light ? light : dark;

  /// Color tokens.
  final DevtoolsColorTokens colors;

  /// Text styles.
  final DevtoolsTextTheme text;

  /// Whether this is the light or the dark theme.
  final Brightness brightness;
}

/// Which theme the overlay uses.
enum ThemePreference {
  /// Light when the device is in light mode, dark otherwise.
  system,

  /// Always light.
  light,

  /// Always dark.
  dark,
}

/// Provides the overlay theme to the panel and the launcher.
class DevtoolsTheme extends InheritedWidget {
  /// Provides [data] to [child].
  const DevtoolsTheme({super.key, required this.data, required super.child});

  /// The theme [preference] asks for; [ThemePreference.system] follows the
  /// platform brightness.
  static Widget resolve({
    ThemePreference preference = ThemePreference.system,
    required Widget child,
  }) =>
      Builder(
        builder: (context) => DevtoolsTheme(
          data: DevtoolsThemeData.of(switch (preference) {
            ThemePreference.light => Brightness.light,
            ThemePreference.dark => Brightness.dark,
            ThemePreference.system =>
              MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.dark,
          }),
          child: child,
        ),
      );

  /// The theme.
  final DevtoolsThemeData data;

  /// The nearest theme, or the dark theme when none is above [context].
  static DevtoolsThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DevtoolsTheme>()?.data ??
      DevtoolsThemeData.dark;

  @override
  bool updateShouldNotify(DevtoolsTheme oldWidget) => data != oldWidget.data;
}
