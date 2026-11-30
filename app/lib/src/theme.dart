// The strip's look (005d, "quiet horizon"): brand tokens from docs/BRAND.md plus the desk-app
// surfaces. Status colours grade the signal only, never the person.

import 'package:flutter/material.dart';

// Brand tokens (docs/BRAND.md).
const labSlate = Color(0xFF111315);
const benchPaper = Color(0xFFF3F1EC);
const graticule = Color(0xFF2A2F36);
const phosphorAmber = Color(0xFFF59E0B); // the shift cue and the one filled button
const scopeGreen = Color(0xFF22C55E);
const clipRed = Color(0xFFEF4444);
const fairAmber = Color(0xFFEAB308);

// Desk app: a warm dark canvas, surfaces of Bench Paper at low opacity, three ink tones.
const canvas = Color(0xFF181613);
const surface = Color(0x0DF3F1EC); // paper at 5%
const surfaceRaised = Color(0x17F3F1EC); // paper at 9%
const hairline = Color(0x12F3F1EC); // paper at 7%
const ink = Color(0xFFF6F2E9);
const inkSoft = Color(0xFFA39C90);
const inkFaint = Color(0xFF6E685E); // lines and decoration only, never text (015 decision 19)
const dim = inkFaint;
const caption = Color(0xFF979083); // small text and captions: 4.8:1 on cards (015 decision 19)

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
const inkBody = Color(0xFFCDC5B6); // longer reading text on cards

const sans = 'IBM Plex Sans';
const mono = 'IBM Plex Mono';

/// Small capitals in mono for section labels ("NOW, AGAINST YOUR BASELINE").
const label = TextStyle(fontFamily: mono, fontSize: 10.5, letterSpacing: 1.3, color: caption, fontWeight: FontWeight.w500);

ThemeData stripTheme() {
  final base = ThemeData(brightness: Brightness.dark, fontFamily: sans, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    colorScheme: base.colorScheme.copyWith(primary: phosphorAmber, surface: canvas, onSurface: ink),
    textTheme: base.textTheme.apply(fontFamily: sans, bodyColor: ink, displayColor: ink),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: phosphorAmber,
      selectionColor: Color(0x55F59E0B),
    ),
    tooltipTheme: const TooltipThemeData(
      decoration: BoxDecoration(color: Color(0xFF2A2620), borderRadius: BorderRadius.all(Radius.circular(8))),
      textStyle: TextStyle(fontFamily: sans, fontSize: 12, color: ink),
      waitDuration: Duration(milliseconds: 500),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? labSlate : inkSoft),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? phosphorAmber : surfaceRaised),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
  );
}
