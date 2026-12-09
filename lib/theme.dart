import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nsl_ui/nsl_ui.dart' as nsl;

import 'data/database.dart';

/// One complete set of colours. [light] is the design handoff's paper palette;
/// [dark] is the "night" variant: the same warm hues on a dark brown ground.
class Palette {
  const Palette({
    required this.brightness,
    required this.bg,
    required this.bgPanel,
    required this.bgBar,
    required this.bgChip,
    required this.hover,
    required this.selected,
    required this.line,
    required this.lineSoft,
    required this.lineInput,
    required this.ink,
    required this.body,
    required this.inkSoft,
    required this.inkFaint,
    required this.accent,
    required this.accentDark,
    required this.accentTint,
    required this.accentLine,
    required this.onAccent,
    required this.saved,
    required this.danger,
    required this.summary,
    required this.snippet,
    required this.chipText,
    required this.border,
    required this.dash,
    required this.edge,
    required this.navIndicator,
    required this.types,
    required this.statuses,
    required this.shadow,
    this.tokens,
  });

  final Brightness brightness;
  final Color bg, bgPanel, bgBar, bgChip, hover, selected, line, lineSoft, lineInput;
  final Color ink, body, inkSoft, inkFaint;
  final Color accent, accentDark, accentTint, accentLine, onAccent, saved, danger;
  final Color summary, snippet, chipText, border, dash, edge, navIndicator;
  final Map<EntryType, Color> types;
  final Map<EntryStatus, (Color bg, Color fg)> statuses;

  /// Drop-shadow colour of floating panels.
  final Color shadow;

  /// The tokens this palette was built from (shape / type scale / density follow the theme through them).
  final nsl.NslTokens? tokens;

  /// Built from the shared UI core's `nsl.lyra.paper` theme (the values are the same as the old hard-coded ones —
  /// checked by test/nsl_ui_theme_test.dart against the original theme.dart).
  factory Palette.fromTokens(nsl.NslTokens t) {
    final c = t.colors;
    Color x(String k) => t.ext('lyra', k)!;
    return Palette(
      brightness: t.brightness,
      tokens: t,
      shadow: c.shadow,
      bg: c.bg,
      bgPanel: c.surface,
      bgBar: c.chrome,
      bgChip: c.surfaceSunken,
      hover: c.hover,
      selected: c.selected,
      line: c.border,
      lineSoft: c.borderSoft,
      lineInput: c.borderStrong,
      ink: c.text,
      body: x('body'),
      inkSoft: c.textMuted,
      inkFaint: c.textFaint,
      accent: c.accent,
      accentDark: x('accentDark'),
      accentTint: c.accentTint,
      accentLine: c.accentBorder,
      onAccent: c.onAccent,
      saved: c.success,
      danger: c.danger,
      summary: x('summary'),
      snippet: x('snippet'),
      chipText: x('chipText'),
      border: x('border'),
      dash: x('dash'),
      edge: x('edge'),
      navIndicator: x('navIndicator'),
      types: {
        EntryType.character: x('typeCharacter'),
        EntryType.place: x('typePlace'),
        EntryType.org: x('typeOrg'),
        EntryType.event: x('typeEvent'),
        EntryType.item: x('typeItem'),
        EntryType.rule: x('typeRule'),
        EntryType.species: x('typeSpecies'),
      },
      statuses: {
        EntryStatus.idea: (x('statusIdeaBg'), x('statusIdeaFg')),
        EntryStatus.draft: (x('statusDraftBg'), x('statusDraftFg')),
        EntryStatus.canon: (x('statusCanonBg'), x('statusCanonFg')),
      },
    );
  }

  static final Palette light = paletteFor(Brightness.light);
  static final Palette dark = paletteFor(Brightness.dark);
}

/// The palette for [brightness] from [theme] (default: the built-in warm-paper theme `nsl.lyra.paper`).
/// Throws [nsl.NslResolveException] when the theme can't be resolved — callers fall back to [Palette.light]/[Palette.dark].
Palette paletteFor(Brightness brightness, {nsl.NslThemeSpec? theme, nsl.NslThemeLookup? lookup}) =>
    Palette.fromTokens(nsl.resolveTokens(theme ?? nsl.kBuiltinLyraPaper, brightness, lookup: lookup ?? nsl.builtinThemeById));

/// Design tokens. They read the palette in force, so a widget must read them
/// while building (not cache them in a `const`) to follow a theme switch.
class C {
  /// The palette in force. Set by [NslApp] from the theme mode.
  static Palette p = Palette.light;
  static bool get isDark => p.brightness == Brightness.dark;

  static Color get bg => p.bg;
  static Color get bgPanel => p.bgPanel;
  static Color get bgBar => p.bgBar;
  static Color get bgChip => p.bgChip;
  static Color get hover => p.hover;
  static Color get selected => p.selected;
  static Color get line => p.line;
  static Color get lineSoft => p.lineSoft;
  static Color get lineInput => p.lineInput;
  static Color get ink => p.ink;
  static Color get body => p.body;
  static Color get inkSoft => p.inkSoft;
  static Color get inkFaint => p.inkFaint;
  static Color get accent => p.accent;
  static Color get accentDark => p.accentDark;
  static Color get accentTint => p.accentTint;
  static Color get accentLine => p.accentLine;
  static Color get saved => p.saved;
  static Color get danger => p.danger;
  static Color get summary => p.summary;
  static Color get snippet => p.snippet;
  static Color get chipText => p.chipText;
  static Color get border => p.border;
  static Color get dash => p.dash;
  static Color get edge => p.edge;
  static Color get navIndicator => p.navIndicator;
}

/// Corner radii. The app's own radii (4, 6, 8, 10, 12, 16 …) scale with the theme's `shape`
/// (default theme = unchanged); a pill (>= 99) stays a pill.
class R {
  static double of(double base) {
    if (base >= 99) return base;
    final t = C.p.tokens;
    return t == null ? base : t.radius(base);
  }

  static BorderRadius c(double base) => BorderRadius.circular(of(base));
}

class TypeMeta {
  const TypeMeta(this.label, this.color, this.glyph);
  final String label;
  final Color color;
  final String glyph;
}

const _typeLabels = <EntryType, (String label, String glyph)>{
  EntryType.character: ('ตัวละคร', 'ค'),
  EntryType.place: ('สถานที่', 'ส'),
  EntryType.org: ('องค์กร', 'อ'),
  EntryType.event: ('เหตุการณ์', 'ห'),
  EntryType.item: ('ไอเทม', 'ไ'),
  EntryType.rule: ('กฎของโลก', 'ก'),
  EntryType.species: ('เผ่าพันธุ์', 'ผ'),
};

/// Type label / colour / glyph, in the palette in force.
Map<EntryType, TypeMeta> get typeMeta => {
      for (final e in _typeLabels.entries) e.key: TypeMeta(e.value.$1, C.p.types[e.key]!, e.value.$2),
    };

class StatusMeta {
  const StatusMeta(this.label, this.bg, this.fg);
  final String label;
  final Color bg;
  final Color fg;
}

const _statusLabels = <EntryStatus, String>{
  EntryStatus.idea: 'ไอเดีย',
  EntryStatus.draft: 'ร่าง',
  EntryStatus.canon: 'canon',
};

/// Status label / badge colours, in the palette in force.
Map<EntryStatus, StatusMeta> get statusMeta => {
      for (final e in _statusLabels.entries)
        e.key: StatusMeta(e.value, C.p.statuses[e.key]!.$1, C.p.statuses[e.key]!.$2),
    };

/// Typography: Noto Serif Thai for content, IBM Plex Sans Thai for UI,
/// IBM Plex Mono for shortcuts. A null colour means the palette's default.
class T {
  /// Sizes in the layouts were drawn for a denser screen; small ones are lifted so hints,
  /// counts and labels stay readable (nothing below 13).
  static double _f(double s) {
    final v = s <= 12 ? 13.0 : s <= 13 ? 14.0 : s <= 15 ? s + 1 : s;
    final t = C.p.tokens;
    return t == null ? v : t.type.fit(v);
  }

  static TextStyle serif(double size, {FontWeight w = FontWeight.w400, Color? color, double? h}) =>
      GoogleFonts.notoSerifThai(fontSize: _f(size), fontWeight: w, color: color ?? C.ink, height: h);

  static TextStyle ui(double size, {FontWeight w = FontWeight.w400, Color? color, double? h}) =>
      GoogleFonts.ibmPlexSansThai(fontSize: _f(size), fontWeight: w, color: color ?? C.ink, height: h);

  static TextStyle mono(double size, {FontWeight w = FontWeight.w400, Color? color}) =>
      GoogleFonts.ibmPlexMono(fontSize: _f(size), fontWeight: w, color: color ?? C.inkFaint);
}

ThemeData buildTheme([Palette? palette]) {
  final p = palette ?? Palette.light;
  final t = p.tokens;
  final touch = defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: p.accent,
      brightness: p.brightness,
      surface: p.bg,
    ).copyWith(primary: p.accent, onPrimary: p.onAccent, onSurface: p.ink, onSurfaceVariant: p.inkSoft),
    scaffoldBackgroundColor: p.bg,
    // 'normal' = leave Flutter's per-platform default (compact on desktop) so the default look is unchanged.
    visualDensity: t == null || t.density == nsl.NslDensity.normal ? null : t.visualDensityFor(touch: touch),
  );
  final text = GoogleFonts.ibmPlexSansThaiTextTheme(base.textTheme).apply(bodyColor: p.ink, displayColor: p.ink);
  return base.copyWith(
    textTheme: t == null ? text : nsl.scaledTextTheme(p.brightness, text, t.fontSizeFactor),
    dividerColor: p.line,
    canvasColor: p.bg,
    dialogTheme: DialogThemeData(
      backgroundColor: p.bg,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: T.ui(19, w: FontWeight.w700, color: p.ink),
      shape: t == null ? RoundedRectangleBorder(borderRadius: R.c(16), side: BorderSide(color: p.line)) : RoundedRectangleBorder(borderRadius: t.borderRadius(28)),
    ),
    popupMenuTheme: PopupMenuThemeData(color: p.bgPanel, surfaceTintColor: Colors.transparent),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.bg, surfaceTintColor: Colors.transparent),
    inputDecorationTheme: const InputDecorationTheme(border: InputBorder.none, isDense: true),
    iconTheme: IconThemeData(color: p.inkSoft, size: 22),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: p.ink, iconSize: 22)),
    // Buttons must look like buttons: text buttons in the accent colour, outlined ones with a
    // border you can see, filled ones solid.
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: p.accent)),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(foregroundColor: p.ink, side: BorderSide(color: p.lineInput, width: 1.3))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: p.accent, foregroundColor: p.onAccent)),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(backgroundColor: p.ink, contentTextStyle: TextStyle(color: p.bg)),
  );
}
