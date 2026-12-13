// The monitor window's small parts (base.css in the mockups): cards, captions, tier pills, buttons,
// the tabs and the Overview | Signals switch, status pills, and the headline over each page.

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'logo.dart';
import 'monitor_paint.dart';
import 'monitor_state.dart';
import 'theme.dart';
import 'window_controls.dart';

const capStyle = TextStyle(fontFamily: mono, fontSize: 10.5, letterSpacing: 1.5, color: caption, height: 1.2);
const smallCaption = TextStyle(fontSize: 11.5, color: caption, height: 1.35);
const muted = TextStyle(fontSize: 12.5, color: inkSoft, height: 1.5);

/// The smallest captions may be (ux pass G3): mono and sans.
const minMono = 10.5;
const minSans = 11.0;

/// What a card says while it has nothing to show (ux pass G5): one faint line, never a blank card.
const noEngineText = 'Not connected.'; // the headline says why and what to do (ux 030)
const noSignalText = 'Waiting for a reading from the headband.';

/// The line for a card that needs the engine and the headband's seconds: null once it has them.
String? waitingText(MonitorState s) {
  if (!s.connected) return noEngineText;
  if (s.seconds.isEmpty) return noSignalText;
  return null;
}

/// One faint line in place of a card's content while it waits.
class WaitLine extends StatelessWidget {
  const WaitLine(this.text, {super.key, this.centre = true});
  final String text;
  final bool centre;

  @override
  Widget build(BuildContext context) {
    final line = Text(
      text,
      key: const Key('waiting'),
      maxLines: 2,
      textAlign: centre ? TextAlign.center : TextAlign.start,
      style: const TextStyle(fontSize: 12.5, color: caption, height: 1.4),
    );
    return centre ? Center(child: line) : line;
  }
}

/// A quiet link to another page: "Read more in Learn ›", "See it live ›".
class LinkText extends StatelessWidget {
  const LinkText(this.label, {super.key, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(fontSize: 12.5, color: ink, decoration: TextDecoration.underline, decorationColor: paper(.35)),
            ),
          ),
        ),
      );
}

/// A card: paper fading down, a hairline edge, 18 px corners.
class MCard extends StatelessWidget {
  const MCard({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(18, 16, 18, 16)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [paper(.06), paper(.022)],
          ),
          border: Border.all(color: hairline),
        ),
        child: child,
      );
}

/// A section caption in small mono capitals.
class Cap extends StatelessWidget {
  const Cap(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: capStyle, maxLines: 1, overflow: TextOverflow.ellipsis);
}

/// A card's top line: the caption on the left, something small on the right.
class CardHead extends StatelessWidget {
  const CardHead(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Cap(title)),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ]);
}

enum TierKind { plain, well, experimental, faint }

/// The chip for a note's tier: "Well established" bright, "Experimental" amber, "Personal pattern"
/// neutral, "Mostly not brain" faint.
TierKind tierKind(String tier) => switch (tier) {
      'Well established' => TierKind.well,
      'Experimental' => TierKind.experimental,
      'Mostly not brain' => TierKind.faint,
      _ => TierKind.plain,
    };

/// How sure the reading is: "Well established", "Personal pattern", "Experimental", "Hypothesis".
class Tier extends StatelessWidget {
  const Tier(this.text, {super.key, this.kind = TierKind.plain});
  final String text;
  final TierKind kind;

  @override
  Widget build(BuildContext context) {
    final (edge, fg) = switch (kind) {
      TierKind.plain => (paper(.14), inkSoft),
      TierKind.well => (paper(.3), ink),
      TierKind.experimental => (accent.withValues(alpha: .45), accent),
      TierKind.faint => (paper(.07), caption),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: edge)),
      child: Text(text, maxLines: 1, style: TextStyle(fontSize: minSans, color: fg, height: 1.3)),
    );
  }
}

/// A small text caption on the right of a card head.
Widget note(String text) => Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: minSans, color: caption));

/// A round-ended button: amber and filled for the one main action of a page, an outline
/// otherwise; `strong` draws the outline in ink (a destructive action: easy to find, not to hit);
/// `small` fits beside a caption.
class MButton extends StatelessWidget {
  const MButton(
    this.label, {
    super.key,
    this.onPressed,
    this.filled = false,
    this.ghost = false,
    this.strong = false,
    this.small = false,
    this.autofocus = false,
    this.leading,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final bool ghost;
  final bool strong;
  final bool small;
  final bool autofocus;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final fg = filled ? canvasDeep : (ghost ? inkSoft : ink);
    // a button that can't be pressed now is plainly dimmer, text and edge (ux 030)
    final edge = !enabled ? paper(.07) : (filled ? accent : (strong ? ink.withValues(alpha: .7) : paper(.14)));
    return TextButton(
      onPressed: onPressed,
      autofocus: autofocus,
      style: TextButton.styleFrom(
        foregroundColor: fg,
        disabledForegroundColor: paper(.32),
        backgroundColor: filled ? (enabled ? accent : surfaceRaised) : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: edge)),
        padding: small ? const EdgeInsets.symmetric(horizontal: 10, vertical: 2) : const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        minimumSize: Size(0, small ? 24 : 34),
        tapTargetSize: small ? MaterialTapTargetSize.shrinkWrap : null,
        textStyle: TextStyle(fontFamily: sans, fontSize: small ? 11.5 : 12.5, fontWeight: filled ? FontWeight.w500 : FontWeight.w400),
      ).copyWith(
        // keyboard focus shows as a brighter edge, so the focused choice is plain to see
        side: WidgetStateProperty.resolveWith((s) => BorderSide(color: s.contains(WidgetState.focused) ? ink : edge)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (leading != null) ...[leading!, const SizedBox(width: 8)],
        Text(label, maxLines: 1),
      ]),
    );
  }
}

/// A shape drawn at text size: a diamond, a square, a dot, a bar, a drawn tick, or a note's flag.
enum Glyph { diamond, square, dot, bar, tick, ring, flag }

class GlyphMark extends StatelessWidget {
  const GlyphMark(this.glyph, {super.key, this.colour = ink, this.size = 10, this.hollow = false});
  final Glyph glyph;
  final Color colour;
  final double size;
  final bool hollow;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: GlyphPainter(glyph, colour, hollow: hollow),
      );
}

class GlyphPainter extends CustomPainter {
  GlyphPainter(this.glyph, this.colour, {this.hollow = false});
  final Glyph glyph;
  final Color colour;
  final bool hollow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final p = hollow ? stroke(colour, 1.3) : fill(colour);
    switch (glyph) {
      case Glyph.diamond:
        canvas.drawPath(diamondPath(c, r), p);
      case Glyph.square:
        final rr = RRect.fromRectAndRadius(Rect.fromCircle(center: c, radius: r * .9), const Radius.circular(2));
        canvas.drawRRect(rr, hollow ? p : fill(colour));
      case Glyph.dot:
        canvas.drawCircle(c, r, p);
      case Glyph.bar:
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: r * 2, height: r * .7), Radius.circular(r * .35)),
          p,
        );
      case Glyph.tick:
        drawTick(canvas, c + Offset(0, r * .3), colour, size: r * 2);
      case Glyph.ring:
        canvas.drawCircle(c, r, p);
      case Glyph.flag:
        final x = c.dx - r * .6;
        canvas.drawLine(Offset(x, c.dy + r), Offset(x, c.dy - r), stroke(colour, 1.3));
        canvas.drawPath(
          Path()
            ..moveTo(x, c.dy - r)
            ..lineTo(x + r * 1.5, c.dy - r * .45)
            ..lineTo(x, c.dy + r * .1)
            ..close(),
          fill(colour),
        );
    }
  }

  @override
  bool shouldRepaint(GlyphPainter old) => old.glyph != glyph || old.colour != colour || old.hollow != hollow;
}

/// A sensor's contact as a phone's signal bars (036): `bars` of four filled in `colour`, the
/// sensor's status colour. They grade the signal only, never the person.
class SignalBars extends StatelessWidget {
  const SignalBars(this.bars, {super.key, required this.colour, this.height = 12});
  final int bars; // 0 to 4 (`signalBars`)
  final Color colour;
  final double height;

  static Size sizeFor(double height) => signalBarsSize(height);

  @override
  Widget build(BuildContext context) => CustomPaint(size: sizeFor(height), painter: _SignalBarsPainter(bars, colour, height));
}

class _SignalBarsPainter extends CustomPainter {
  _SignalBarsPainter(this.bars, this.colour, this.height);
  final int bars;
  final Color colour;
  final double height;

  @override
  void paint(Canvas canvas, Size size) => drawSignalBars(canvas, Offset.zero, bars, colour, height: height);

  @override
  bool shouldRepaint(_SignalBarsPainter old) => old.bars != bars || old.colour != colour || old.height != height;
}

/// A pill in the top bar: "Forehead reading", "Recording · private".
class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {super.key, this.dot, this.glow = false, this.compact = false});
  final String text;
  final Color? dot;
  final bool glow;
  final bool compact; // only the dot, the words in a tooltip (narrow windows, ux 030)

  @override
  Widget build(BuildContext context) => compact && dot != null
      ? Tooltip(message: text, child: Padding(padding: const EdgeInsets.all(6), child: _dot()))
      : Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(color: paper(.045), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (dot != null) ...[_dot(), const SizedBox(width: 7)],
          Text(text, maxLines: 1, style: const TextStyle(fontSize: 12, color: inkSoft)),
        ]),
      );

  Widget _dot() => Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: dot,
          shape: BoxShape.circle,
          boxShadow: glow ? [BoxShadow(color: dot!.withValues(alpha: .8), blurRadius: 8)] : null,
        ),
      );
}

enum MonitorTab { live, fit, lookBack, learn }

const tabNames = {
  MonitorTab.live: 'Live',
  MonitorTab.fit: 'Fit',
  MonitorTab.lookBack: 'Look back',
  MonitorTab.learn: 'Learn',
};

/// Tabs shown greyed and not clickable, for a stage still to come; none since 015 stage 3b.
const laterTabs = <MonitorTab>{};

/// A row of round-ended choices in a soft track: the tabs, and the Overview | Signals switch.
class Segments<T> extends StatelessWidget {
  const Segments({
    super.key,
    required this.values,
    required this.label,
    required this.selected,
    required this.onSelect,
    this.disabled = const {},
    this.small = false,
  });

  final List<T> values;
  final String Function(T) label;
  final T selected;
  final ValueChanged<T> onSelect;
  final Set<T> disabled;
  final bool small;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(small ? 3 : 4),
        decoration: BoxDecoration(
          color: paper(small ? .04 : .05),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: hairline),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final v in values) _segment(v),
        ]),
      );

  Widget _segment(T v) {
    final on = v == selected;
    final off = disabled.contains(v);
    final text = Text(
      label(v),
      style: TextStyle(fontSize: small ? 11.5 : 13, color: off ? paper(.28) : (on ? ink : inkSoft), height: 1.2),
    );
    final body = Container(
      key: Key('tab-${label(v)}'),
      padding: EdgeInsets.symmetric(horizontal: small ? 14 : 18, vertical: small ? 4 : 7),
      decoration: BoxDecoration(color: on ? paper(small ? .10 : .11) : null, borderRadius: BorderRadius.circular(99)),
      child: text,
    );
    if (off) return Tooltip(message: 'Not available right now', child: body);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: () => onSelect(v), behavior: HitTestBehavior.opaque, child: body),
    );
  }
}

/// The 64 px bar: logo, tabs in the middle, status on the right.
class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.tab, required this.onTab, this.trailing = const [], this.tabs = true, this.onSettings});
  final MonitorTab tab;
  final ValueChanged<MonitorTab> onTab;
  final List<Widget> trailing;
  final bool tabs; // first run shows the bar without them
  final VoidCallback? onSettings; // the gear, after the status

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 64,
        // no system title bar (029): this bar moves the window and holds its buttons
        child: WindowDrag(
          child: Padding(
          padding: const EdgeInsets.only(left: 32, right: 14),
          child: Row(children: [
            const Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  MuLogo(size: 24),
                  SizedBox(width: 9),
                  Text('MuFuse', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
                ]),
              ),
            ),
            if (tabs)
              Segments<MonitorTab>(
                values: MonitorTab.values,
                label: (t) => tabNames[t]!,
                selected: tab,
                onSelect: onTab,
                disabled: laterTabs,
              ),
            Expanded(
              child: Row(children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        for (final (i, w) in trailing.indexed) ...[if (i > 0) const SizedBox(width: 10), w],
                        if (onSettings != null) ...[
                          const SizedBox(width: 6),
                          IconButton(
                            key: const Key('settings'),
                            onPressed: onSettings,
                            tooltip: 'Settings',
                            icon: const Icon(Icons.settings_outlined, size: 19, color: inkSoft),
                          ),
                        ],
                      ]),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const WindowButtons(),
              ]),
            ),
          ]),
          ),
        ),
      );
}

/// The caption, headline and line under it at the top of a page.
class PageHead extends StatelessWidget {
  const PageHead({super.key, required this.cap, required this.headline, this.trailing, this.beside, this.trailingTop = 40});
  final String cap;
  final Headline headline;
  final Widget? trailing;
  final Widget? beside; // small controls right after the caption (Look back's previous / next)
  final double trailingTop; // how far down the trailing controls sit (two rows of them sit higher)

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 116,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (beside == null)
                Cap(cap)
              else
                SizedBox(
                  height: 24,
                  child: Row(children: [Flexible(child: Cap(cap)), const SizedBox(width: 14), beside!]),
                ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  key: const Key('headline'),
                  TextSpan(children: [
                    TextSpan(text: headline.lead),
                    TextSpan(text: headline.emphasis, style: const TextStyle(color: accent)),
                    TextSpan(text: headline.tail),
                  ]),
                  maxLines: 1,
                  style: const TextStyle(fontSize: 27, letterSpacing: -.3, color: ink, height: 1.25),
                ),
              ),
              const SizedBox(height: 6),
              Text(headline.more, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: inkSoft, height: 1.35)),
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: 16), Padding(padding: EdgeInsets.only(top: trailingTop), child: trailing)],
        ]),
      );
}

/// "Write a note" (019), "Mark this moment" and "Doesn't match how I feel": on every live view
/// (015 decision 18). With the note button they wrap onto two lines, so the headline keeps its size.
class MarkButtons extends StatefulWidget {
  const MarkButtons({super.key, required this.onMark, this.onWrite, this.ready = true});
  final Future<String?> Function(String label) onMark;
  final VoidCallback? onWrite; // opens the note box; no button when null
  final bool ready; // a reading is coming in: until then there is no moment to mark (ux 030)

  @override
  State<MarkButtons> createState() => _MarkButtonsState();
}

class _MarkButtonsState extends State<MarkButtons> {
  String? _taken; // the label the engine just took
  Timer? _back;

  Future<void> _press(String label) async {
    final error = await widget.onMark(label);
    if (!mounted || error != null) return;
    setState(() => _taken = label);
    _back?.cancel();
    _back = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _taken = null);
    });
  }

  @override
  void dispose() {
    _back?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moment = _taken == 'moment';
    final felt = _taken == mismatch;
    final buttons = Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.end, children: [
      if (widget.onWrite != null)
        MButton(
          'Write a note',
          key: const Key('write-note'),
          leading: const GlyphMark(Glyph.flag, size: 9, colour: ink),
          onPressed: widget.onWrite,
        ),
      MButton(
        moment ? 'Marked' : 'Mark this moment',
        leading: GlyphMark(moment ? Glyph.tick : Glyph.diamond, size: 9, colour: ink), // green grades the signal only
        onPressed: widget.ready ? () => _press('moment') : null,
      ),
      MButton(
        felt ? 'Noted' : "Doesn't match how I feel",
        ghost: true,
        leading: felt ? const GlyphMark(Glyph.tick, size: 9, colour: ink) : null,
        onPressed: widget.ready ? () => _press(mismatch) : null,
      ),
    ]);
    return widget.onWrite == null ? buttons : ConstrainedBox(constraints: const BoxConstraints(maxWidth: 330), child: buttons);
  }
}

/// Lays `child` out at least `minHeight` tall, scrolling when the window is shorter than that.
class AtLeast extends StatelessWidget {
  const AtLeast({super.key, required this.minHeight, required this.child});
  final double minHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (box.maxHeight >= minHeight) return child;
        return SingleChildScrollView(child: SizedBox(height: math.max(minHeight, box.maxHeight), child: child));
      });
}

/// A round-ended choice that stays lit once picked: a prediction, an answer.
class Choice extends StatelessWidget {
  const Choice(this.label, {super.key, required this.selected, this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: selected ? accent.withValues(alpha: .12) : paper(.04),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: selected ? accent.withValues(alpha: .55) : paper(.12)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (selected) ...[const GlyphMark(Glyph.tick, colour: accent, size: 9), const SizedBox(width: 8)],
              Text(label, style: TextStyle(fontSize: 13.5, color: selected ? ink : inkSoft)),
            ]),
          ),
        ),
      );
}

/// A thin rounded bar filled to `value` (0 to 1): a download under way.
class ThinBar extends StatelessWidget {
  const ThinBar(this.value, {super.key});
  final double value;

  @override
  Widget build(BuildContext context) => Container(
        height: 6,
        decoration: BoxDecoration(color: paper(.08), borderRadius: BorderRadius.circular(3)),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value.clamp(0.0, 1.0),
          child: Container(decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(3))),
        ),
      );
}

/// Reading text on a card: the body of a note, an experiment's explanation.
const bodyText = TextStyle(fontSize: 13.5, height: 1.6, color: inkBody);

/// The share of a rhythm as a whole percent.
String percent(double? share) => share == null ? '–' : '${(share * 100).round()}%';

/// "within your usual" style words for a series against the usual range.
String usualPhrase(String? word, {String within = 'within usual'}) => switch (word) {
      'above' => 'above usual',
      'below' => 'below usual',
      'within' => within,
      _ => '',
    };
