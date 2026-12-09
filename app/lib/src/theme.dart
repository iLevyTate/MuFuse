// The strip's look (005d, "quiet horizon"): brand tokens from docs/BRAND.md plus the desk-app
// surfaces. Status colours grade the signal only, never the person.

import 'package:material_ui/material_ui.dart';

// Brand tokens (docs/BRAND.md).
const labSlate = Color(0xFF111315);
const benchPaper = Color(0xFFF3F1EC);
const graticule = Color(0xFF2A2F36);
const signalCobalt = Color(0xFF5B8DEF); // the brand accent (017; it replaced phosphor amber)
const scopeGreen = Color(0xFF22C55E);
const clipRed = Color(0xFFEF4444);
const fairAmber = Color(0xFFEAB308);

// The accent: the shift cue, a mark, "Experimental" and the one filled button. Everything colourful
// that is not data or signal quality goes through these four.
const accent = signalCobalt;
const onAccent = Color(0xFF081022); // text on a filled accent button
const accentText = Color(0xFF86A9F2); // the accent as small text (the chat's "MUFUSE")
const accentWash = Color(0x295B8DEF); // the accent at 16%, behind a chosen chip
const accentSelection = Color(0x555B8DEF); // the accent at 33%: selected text

// Desk app: a dark canvas, surfaces of a light "paper" at low opacity, three ink tones.
const paperBase = Color(0xFFEEF2F6); // surfaces and lines are this at low opacity
const canvas = labSlate;
const canvasDeep = Color(0xFF14171A); // the window's middle tone; dot centres drawn on the canvas
const windowGlow = Color(0xFF1C2127); // the window background's top
const canvasEdge = Color(0xFF0D0F11); // the window background's bottom
const scrim = Color(0x8C07090B); // behind a dialog
const chipFill = Color(0xFF1B1F24); // a chart's pill label
const sheet = Color(0xFF1B1E23); // a dialog
const sheetRaised = Color(0xFF181B1F); // a panel inside settings
const tooltipFill = Color(0xFF262B32);
const inkReading = Color(0xFFDDE1E7); // chat answers
const inkChip = Color(0xFFD4D9E0); // answer chips
const surface = Color(0x0DEEF2F6); // paper at 5%
const surfaceRaised = Color(0x17EEF2F6); // paper at 9%
const hairline = Color(0x12EEF2F6); // paper at 7%
const ink = Color(0xFFF1F3F6);
const inkSoft = Color(0xFF9AA3AE);
const inkFaint = Color(0xFF5D6570); // lines and decoration only, never text (015 decision 19)
const dim = inkFaint;
const caption = Color(0xFF8E97A3); // small text and captions: 4.8:1 on cards (015 decision 19)

// The monitor window (015): one colour per rhythm, used for lines and bars, never for the person.
const deltaColour = Color(0xFF8C9BC4);
const thetaColour = Color(0xFF9C8CF2);
const alphaColour = Color(0xFFF3D9A4);
const betaColour = Color(0xFF5CC8BE);
const gammaColour = Color(0xFFD4A5C4);
const bandColours = {
  'delta': deltaColour,
  'theta': thetaColour,
  'alpha': alphaColour,
  'beta': betaColour,
  'gamma': gammaColour,
};
const inkBody = Color(0xFFC9CED6); // longer reading text on cards

const sans = 'IBM Plex Sans';
const mono = 'IBM Plex Mono';

/// Small capitals in mono for section labels ("NOW, AGAINST YOUR BASELINE").
const label = TextStyle(fontFamily: mono, fontSize: 10.5, letterSpacing: 1.3, color: caption, fontWeight: FontWeight.w500);

ThemeData stripTheme() {
  final base = ThemeData(brightness: Brightness.dark, fontFamily: sans, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    colorScheme: base.colorScheme.copyWith(primary: accent, surface: canvas, onSurface: ink),
    textTheme: base.textTheme.apply(fontFamily: sans, bodyColor: ink, displayColor: ink),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: accent,
      selectionColor: accentSelection,
    ),
    tooltipTheme: const TooltipThemeData(
      decoration: BoxDecoration(color: tooltipFill, borderRadius: BorderRadius.all(Radius.circular(8))),
      textStyle: TextStyle(fontFamily: sans, fontSize: 12, color: ink),
      waitDuration: Duration(milliseconds: 500),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? labSlate : inkSoft),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? accent : surfaceRaised),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
  );
}

// The brain map's one colour scale (022; 036: cobalt, near-white, orange, the owner's choice after
// a real sitting): lower than your usual, your usual, higher. Never the status colours (they grade
// signal quality only) and never good or bad. An area with no clean reading is a dim grey.
const mapLower = signalCobalt;
const mapUsual = Color(0xFFEEF2F6);
const mapHigher = Color(0xFFFF8A3D);
const mapNoReading = Color(0xFF4A515B);

/// The map colour for `score`: 0 is the middle of your usual, ±1 its edges, beyond is outside it.
Color mapColour(double score) {
  final t = (score / 2.5).clamp(-1.0, 1.0);
  return t < 0 ? Color.lerp(mapUsual, mapLower, -t)! : Color.lerp(mapUsual, mapHigher, t)!;
}
