// Try it (015 decision 22; mockups/try-it.png, tryit.html): small experiments on your own signal,
// each in four steps, Predict → Do → See → What else?, with no points and no streaks. Timed runs go
// by the engine's clock (`status`), take each `monitor_second` as it comes (try_it_logic.dart),
// and ask the engine to ring its tone as each block ends. "No difference is a real result too."

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'monitor_charts.dart';
import 'monitor_paint.dart';
import 'monitor_parts.dart';
import 'monitor_state.dart';
import 'notes.dart';
import 'theme.dart';
import 'try_it_logic.dart';

enum Experiment { tour, eyes, heart, breathing, oxygen, beforeAfter }

enum TryStep { predict, doIt, see, whatElse }

const stepNames = {TryStep.predict: 'Predict', TryStep.doIt: 'Do', TryStep.see: 'See', TryStep.whatElse: 'What else?'};

class ExperimentInfo {
  const ExperimentInfo(
    this.title,
    this.meta, {
    this.ready = true,
    this.experimental = false,
    this.tier = 'well established',
  });
  final String title;
  final String meta;
  final bool ready; // startable in this version
  final bool experimental;
  final String tier;
}

const later = 'coming in a later update';

// each with how long it takes (ux pass T3)
const experiments = {
  Experiment.tour: ExperimentInfo('Eyes, jaw and movement', '1 min · what is not your brain'),
  Experiment.eyes: ExperimentInfo('Eyes closed vs open', '2 min · the best-known rhythm'),
  Experiment.heart: ExperimentInfo('Count your heartbeat', '1 min · guess, then see'),
  Experiment.breathing: ExperimentInfo('Slow breathing', '5 min · $later', ready: false),
  Experiment.oxygen: ExperimentInfo('Blood oxygen blocks', '6 min · $later', ready: false, experimental: true),
  Experiment.beforeAfter: ExperimentInfo('Before and after', '2 × 2 min · $later', ready: false),
};

/// Said before the guess: at the forehead the eyes-closed rise is often small or absent (016's
/// rhythm check on public Muse data: about 1.1 times, rising in 18 of 63 sessions).
const eyesSmall = 'At the forehead this change is often small, or none; both are common answers.';

const _eyesGuesses = {'rise': 'it will rise', 'fall': 'it will fall', 'same': 'no change'};
const _tourGuesses = {'blink': 'blinking', 'clench': 'clenching the jaw', 'turn': 'turning the head'};
const _heartGuesses = {'yes': 'yes', 'sometimes': 'sometimes', 'no': 'not really'};

const _tourDo = {
  'blink': ('Blink', ' a few times, firmly.'),
  'clench': ('Clench your jaw', ', then let go.'),
  'turn': ('Turn your head', ' slowly, left and right.'),
};
const _tourSaw = {
  'blink': 'a blink is a tall spike on both sides',
  'clench': 'a clenched jaw is a burst of fast fuzz',
  'turn': 'turning the head shifts the whole line',
};

class TryItPage extends StatefulWidget {
  const TryItPage({
    super.key,
    required this.state,
    this.connected = true,
    this.onChime,
    this.initial = Experiment.eyes,
    this.done = const {},
    this.onDone,
  });
  final MonitorState state;
  final bool connected;
  final Future<String?> Function()? onChime;
  final Experiment initial;
  final Set<Experiment> done; // done today, kept by the window across tabs
  final ValueChanged<Experiment>? onDone;

  @override
  State<TryItPage> createState() => _TryItPageState();
}

class _TryItPageState extends State<TryItPage> {
  late Experiment _shown = widget.initial;
  TryStep _step = TryStep.predict;
  String? _guess;
  TimedRun? _run;
  int? _block; // the block running when last seen, so its end rings once
  bool _chime = true;
  int? _counted; // the beats the person counted
  final _count = TextEditingController();
  final _done = <Experiment>{};
  int? _lastGap;

  double get _now => widget.state.now;

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(TryItPage old) {
    super.didUpdateWidget(old);
    final run = _run;
    if (run == null) return;
    run.take(widget.state.seconds);
    if (_step != TryStep.doIt) return;
    final block = run.at(_now);
    if (block != _block) {
      if (_block != null && _chime) unawaited(widget.onChime?.call());
      _block = block;
    }
    if (run.over(_now) && _shown != Experiment.heart) _step = TryStep.see; // the heart asks for the count first
  }

  void _pick(Experiment e) {
    if (!experiments[e]!.ready || e == _shown) return;
    setState(() {
      _shown = e;
      _reset();
    });
  }

  void _reset() {
    _step = TryStep.predict;
    _guess = null;
    _run = null;
    _block = null;
    _counted = null;
    _count.clear();
  }

  bool get _canStart => widget.connected && _now > 0;

  void _start() {
    setState(() {
      _run = switch (_shown) {
        Experiment.tour => tourRun(_now),
        Experiment.heart => heartRun(_now),
        _ => eyesRun(_now),
      };
      _block = 0;
      _step = TryStep.doIt;
    });
  }

  void _submitCount() {
    final n = int.tryParse(_count.text.trim());
    if (n == null) return;
    setState(() {
      _counted = n;
      _step = TryStep.see;
      final seen = beatsSeen(_run!);
      if (seen != null) _lastGap = (n - seen).abs();
    });
  }

  void _finish() {
    widget.onDone?.call(_shown);
    setState(() {
      _done.add(_shown);
      _reset();
    });
  }

  bool _isDone(Experiment e) => _done.contains(e) || widget.done.contains(e);

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: (w * .235).clamp(236.0, 300.0), child: _list()),
        const SizedBox(width: 24),
        Expanded(child: _main()),
        const SizedBox(width: 24),
        SizedBox(width: (w * .24).clamp(240.0, 308.0), child: _side()),
      ],
    );
  }

  // The list -----------------------------------------------------------------------------------

  Widget _list() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Cap('See what your signal does'),
      const SizedBox(height: 10),
      Expanded(child: ListView(children: [for (final e in Experiment.values) _tile(e)])),
    ],
  );

  Widget _tile(Experiment e) {
    final info = experiments[e]!;
    final on = e == _shown;
    var meta = info.meta;
    if (e == Experiment.heart && _lastGap != null)
      meta = '$meta · last gap: $_lastGap ${_lastGap == 1 ? 'beat' : 'beats'}';
    final body = Container(
      key: Key('experiment-${e.name}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: on
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [alphaColour.withValues(alpha: .10), paper(.03)],
              )
            : null,
        color: on ? null : paper(.03),
        border: Border.all(color: on ? alphaColour.withValues(alpha: .35) : hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                info.title,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: info.ready ? ink : caption),
              ),
              if (info.experimental) const Tier('Experimental', kind: TierKind.experimental),
            ],
          ),
          const SizedBox(height: 3),
          Text(meta, maxLines: 2, style: const TextStyle(fontSize: 11.5, color: caption, height: 1.35)),
          if (_isDone(e)) ...[
            const SizedBox(height: 4),
            Row(
              key: Key('done-today-${e.name}'),
              children: const [
                GlyphMark(Glyph.tick, colour: scopeGreen, size: 9),
                SizedBox(width: 6),
                Text('done today', style: TextStyle(fontSize: 11.5, color: inkSoft)),
              ],
            ),
          ],
        ],
      ),
    );
    if (!info.ready) return body;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: () => _pick(e), behavior: HitTestBehavior.opaque, child: body),
    );
  }

  // The main column ----------------------------------------------------------------------------

  Widget _main() {
    final info = experiments[_shown]!;
    final (lead, emphasis, tail) = _headline();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Cap('${info.title} · ${info.tier}'),
        const SizedBox(height: 8),
        SizedBox(
          height: 36,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              key: const Key('try-headline'),
              TextSpan(
                children: [
                  TextSpan(text: lead),
                  TextSpan(
                    text: emphasis,
                    style: const TextStyle(color: alphaColour),
                  ),
                  TextSpan(text: tail),
                ],
              ),
              maxLines: 1,
              style: const TextStyle(fontSize: 27, letterSpacing: -.3, color: ink, height: 1.25),
            ),
          ),
        ),
        const SizedBox(height: 12),
        StepBar(step: _step),
        const SizedBox(height: 14),
        Expanded(child: _body()),
      ],
    );
  }

  (String, String, String) _headline() {
    final run = _run;
    switch ((_shown, _step)) {
      case (Experiment.eyes, TryStep.predict):
        return ('When you close your eyes, ', 'alpha share', ' will…');
      case (Experiment.eyes, TryStep.doIt):
        final b = run?.at(_now);
        if (b == null) return ('', 'Starting', '…');
        final round = 'Round ${b ~/ 2 + 1} of ${run!.blocks.length ~/ 2}. ';
        return run.blocks[b].kind == 'closed'
            ? (round, 'Close your eyes', ' and rest.')
            : (round, 'Eyes open', ', look at the screen.');
      case (Experiment.eyes, TryStep.see):
        return ('What ', 'alpha share', ' did, round by round.');
      case (Experiment.tour, TryStep.predict):
        return ('Which will show most on the ', 'forehead signal', '?');
      case (Experiment.tour, TryStep.doIt):
        final b = run?.at(_now);
        if (b == null) return ('', 'Starting', '…');
        final (what, how) = _tourDo[run!.blocks[b].kind]!;
        return ('${b + 1} of 3. ', what, how);
      case (Experiment.tour, TryStep.see):
        return ('What each one did to the ', 'signal', '.');
      case (Experiment.heart, TryStep.predict):
        return ('Can you feel your ', 'heartbeat', ' without touching your pulse?');
      case (Experiment.heart, TryStep.doIt):
        return run != null && run.over(_now)
            ? ('How many beats did you ', 'count', '?')
            : ('Sit still and ', 'count the beats', ' you feel.');
      case (Experiment.heart, TryStep.see):
        final seen = beatsSeen(run!);
        return seen == null
            ? ('You counted $_counted. ', 'No heart reading', ' in those 30 seconds.')
            : ('You counted $_counted. The headband saw ', '$seen', '.');
      case (_, TryStep.whatElse):
        return ('What else could ', 'explain it', '?');
      default:
        return ('', '', '');
    }
  }

  Widget _body() => switch ((_shown, _step)) {
    (_, TryStep.predict) => _predict(),
    (Experiment.eyes, TryStep.doIt) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _ringCard()),
        const SizedBox(height: 14),
        SizedBox(height: 200, child: _roundsCard()),
      ],
    ),
    (Experiment.eyes, TryStep.see) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _roundsCard()),
        const SizedBox(height: 14),
        _next('What else could explain it ›'),
      ],
    ),
    (Experiment.tour, TryStep.doIt) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 3, child: _traceCard()),
        const SizedBox(height: 14),
        Expanded(flex: 2, child: _ringCard()),
      ],
    ),
    (Experiment.tour, TryStep.see) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _tourCard()),
        const SizedBox(height: 14),
        _next('What else could explain it ›'),
      ],
    ),
    (Experiment.heart, TryStep.doIt) => _run != null && _run!.over(_now) ? _countCard() : _ringCard(),
    (Experiment.heart, TryStep.see) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _heartCard()),
        const SizedBox(height: 14),
        _next('What else could explain it ›'),
      ],
    ),
    (_, TryStep.whatElse) => _whatElse(),
    _ => const SizedBox.shrink(),
  };

  Widget _next(String label) => Align(
    alignment: Alignment.centerRight,
    child: MButton(label, filled: true, onPressed: () => setState(() => _step = TryStep.whatElse)),
  );

  Widget _predict() {
    final (question, guesses) = switch (_shown) {
      Experiment.tour => ('Pick one, then do each for 10 seconds while you watch the line.', _tourGuesses),
      Experiment.heart => ('Then sit still for 30 seconds and count the beats you feel.', _heartGuesses),
      _ => ('Three rounds: 20 seconds with your eyes open, then 20 seconds closed.', _eyesGuesses),
    };
    return MCard(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Cap('Your prediction'),
          const SizedBox(height: 14),
          if (_shown == Experiment.eyes) ...[
            const Text(
              eyesSmall,
              key: Key('eyes-small'),
              style: TextStyle(fontSize: 13.5, height: 1.5, color: ink),
            ),
            const SizedBox(height: 14),
          ],
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final e in guesses.entries)
                Choice(
                  e.value,
                  key: Key('guess-${e.key}'),
                  selected: _guess == e.key,
                  onTap: () => setState(() => _guess = e.key),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(question, style: bodyText),
          const SizedBox(height: 6),
          const Text('Whatever happens is a result. You can stop at any time.', style: smallCaption),
          const Spacer(),
          Row(
            children: [
              MButton(
                'Start',
                key: const Key('try-start'),
                filled: true,
                onPressed: _guess != null && _canStart ? _start : null,
              ),
              const SizedBox(width: 12),
              if (!_canStart)
                const Flexible(child: Text('Needs the engine running and the headband on.', style: smallCaption)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _ringCard() {
    final run = _run!;
    final b = run.at(_now);
    final block = b == null ? null : run.blocks[b];
    final left = run.left(_now).ceil();
    final length = block == null ? 1.0 : block.end - block.start;
    final label = switch (block?.kind) {
      'closed' => 'seconds, eyes closed',
      'open' => 'seconds, eyes open',
      'count' => 'seconds, counting',
      null => 'starting',
      _ => 'seconds',
    };
    return MCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: CustomPaint(
              key: const Key('ring'),
              size: Size.infinite,
              painter: RingPainter(
                fraction: block == null ? 0 : (_now - block.start) / length,
                big: block == null ? '' : '$left',
                label: label,
                colour: block?.kind == 'open' ? inkSoft : alphaColour,
              ),
            ),
          ),
          Text(
            _shown == Experiment.heart
                ? "Don't touch your pulse. The chime marks the end."
                : "You don't need to watch. The chime marks the end of each block.",
            textAlign: TextAlign.center,
            style: smallCaption,
          ),
          const SizedBox(height: 6),
          Center(child: MButton('Stop', ghost: true, onPressed: () => setState(_reset))),
        ],
      ),
    );
  }

  Widget _roundsCard() {
    final run = _run!;
    final guess = _eyesGuesses[_guess];
    return MCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHead(
            'Alpha share · each round',
            trailing: guess == null
                ? null
                : Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'you guessed: '),
                        TextSpan(
                          text: guess,
                          style: const TextStyle(color: ink),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    style: const TextStyle(fontSize: 11.5, color: caption),
                  ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: CustomPaint(
              key: const Key('rounds'),
              size: Size.infinite,
              painter: RoundsPainter(run: run, now: _now, running: _step == TryStep.doIt),
            ),
          ),
          if (_step != TryStep.doIt) ...[
            const SizedBox(height: 12),
            Text(
              eyesSummary(roundsOf(run)),
              key: const Key('eyes-summary'),
              style: const TextStyle(fontSize: 15, color: ink),
            ),
            const SizedBox(height: 4),
            if (eyesCommon(roundsOf(run)) != null) ...[
              Text(
                eyesCommon(roundsOf(run))!,
                key: const Key('eyes-common'),
                style: const TextStyle(fontSize: 13, height: 1.45, color: inkBody),
              ),
              const SizedBox(height: 4),
            ],
            const Text(
              'Each bar is the mean of its block’s seconds; a block with fewer than 10 has no reading.',
              style: smallCaption,
            ),
          ],
        ],
      ),
    );
  }

  Widget _traceCard() => MCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardHead('Forehead signal · last 5 s', trailing: note('AF7 and AF8, as they come')),
        const SizedBox(height: 6),
        Expanded(
          child: CustomPaint(
            key: const Key('tour-trace'),
            size: Size.infinite,
            painter: TracePainter(trace: widget.state.eeg, channels: forehead, span: 5, microvolts: 120),
          ),
        ),
      ],
    ),
  );

  Widget _tourCard() {
    final run = _run!;
    return MCard(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Cap('Seconds left out of the readings'),
            const SizedBox(height: 10),
            for (final (i, b) in run.blocks.indexed)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: i == 0
                    ? null
                    : const BoxDecoration(
                        border: Border(top: BorderSide(color: hairline)),
                      ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 150,
                      child: Text(
                        _tourDo[b.kind]!.$1,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                      ),
                    ),
                    Expanded(
                      child: Text(_tourSaw[b.kind]!, style: const TextStyle(fontSize: 12.5, color: inkSoft)),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      run.count(i) == 0 ? 'no reading' : '${leftOut(run, i)} of ${run.count(i)} s left out',
                      key: Key('left-out-${b.kind}'),
                      style: const TextStyle(fontFamily: mono, fontSize: 12, color: ink),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Text(
              'You guessed ${_tourGuesses[_guess] ?? '–'} would show most. Seconds that are mostly movement or '
              'poor contact are left out of every reading and shown hatched on Live.',
              style: bodyText,
            ),
          ],
        ),
      ),
    );
  }

  Widget _countCard() => MCard(
    padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Cap('Your count'),
        const SizedBox(height: 14),
        Row(
          children: [
            SizedBox(
              width: 120,
              child: TextField(
                key: const Key('heart-count'),
                controller: _count,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                style: const TextStyle(fontSize: 28, color: ink),
                decoration: InputDecoration(
                  hintText: '0',
                  hintStyle: const TextStyle(color: caption),
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: paper(.2))),
                  focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: alphaColour)),
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submitCount(),
              ),
            ),
            const SizedBox(width: 12),
            const Text('beats you felt', style: TextStyle(color: inkSoft)),
          ],
        ),
        const Spacer(),
        MButton(
          'See',
          key: const Key('heart-see'),
          filled: true,
          onPressed: int.tryParse(_count.text.trim()) == null ? null : _submitCount,
        ),
      ],
    ),
  );

  Widget _heartCard() {
    final seen = beatsSeen(_run!);
    Widget number(String caption, String value, {Key? key}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Cap(caption),
        const SizedBox(height: 6),
        Text(value, key: key, style: const TextStyle(fontSize: 40, letterSpacing: -1, height: 1.1)),
      ],
    );
    return MCard(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 48,
            runSpacing: 16,
            children: [
              number('You counted', '$_counted', key: const Key('heart-counted')),
              number('The headband saw', seen == null ? '–' : '$seen', key: const Key('heart-seen')),
              number('Gap', seen == null ? '–' : '${(_counted! - seen).abs()}', key: const Key('heart-gap')),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            seen == null
                ? 'The light sensor gave no heart reading for long enough. Snug the band and try again.'
                : 'The headband counts from its mean heart rate over the 30 seconds, seen in the light on your '
                      'forehead. The gap is something to notice, not a mark.',
            style: bodyText,
          ),
        ],
      ),
    );
  }

  Widget _whatElse() {
    final (String text, Note? n) = switch (_shown) {
      Experiment.tour => ('', noteById(widget.state.notes, 'not-your-brain')),
      Experiment.heart => ('', noteById(widget.state.notes, 'heartbeat-counting')),
      _ => (
        'Feeling drowsy also raises alpha. Opening your eyes makes a spike, which is left out. '
            'Some people show only a small rise.',
        null,
      ),
    };
    return MCard(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (n != null) ...[
                    Row(
                      children: [
                        Flexible(child: Cap(n.title)),
                        const SizedBox(width: 10),
                        Tier(n.tier, kind: tierKind(n.tier)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final p in n.paragraphs) ...[Text(p, style: bodyText), const SizedBox(height: 10)],
                    if (n.movesIt.isNotEmpty)
                      Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(
                              text: 'What else moves it: ',
                              style: TextStyle(color: ink),
                            ),
                            TextSpan(text: n.movesIt),
                          ],
                        ),
                        style: const TextStyle(fontSize: 13, height: 1.55, color: inkSoft),
                      ),
                  ] else if (text.isNotEmpty)
                    Text(text, style: bodyText)
                  else
                    const Text('Reading the notes…', style: muted),
                  const SizedBox(height: 14),
                  const Text(
                    'No difference is a real result too.',
                    key: Key('no-difference'),
                    style: TextStyle(fontSize: 14, color: ink),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              MButton('Again', ghost: true, onPressed: () => setState(_reset)),
              const SizedBox(width: 10),
              MButton('Done', key: const Key('try-done'), filled: true, onPressed: _finish),
            ],
          ),
        ],
      ),
    );
  }

  // The side column ----------------------------------------------------------------------------

  Widget _side() {
    final why = switch (_shown) {
      Experiment.tour =>
        'Most of what a forehead sensor picks up is not the brain. Seeing each one on your own '
            'signal shows why some seconds are left out.',
      Experiment.heart =>
        'Noticing your own body is a skill that can be practised. The headband sees each beat in '
            'the light on your forehead, so you can check your count against it.',
      _ =>
        'First seen by Hans Berger in 1929, at the back of the head. The forehead sees only its edge, '
            'so the change may be small; trying it teaches you what “alpha” on the Live tab means.',
    };
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Cap('Chime'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'A soft chime marks the end of each block',
                        style: TextStyle(fontSize: 13, height: 1.4),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Switch(
                      key: const Key('chime-switch'),
                      value: _chime,
                      onChanged: (on) => setState(() => _chime = on),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('So you can keep your eyes closed.', style: smallCaption),
              ],
            ),
          ),
          // "What else could explain it" waits for step 4, where it is the main card (ux pass T2)
          const SizedBox(height: 14),
          MCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Cap('Why this one'),
                const SizedBox(height: 8),
                Text(why, style: const TextStyle(fontSize: 12.5, height: 1.6, color: inkBody)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 1 · Predict, 2 · Do, 3 · See, 4 · What else?: done steps ticked, the current one lit.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.step});
  final TryStep step;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (i, s) in TryStep.values.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: Container(
            key: Key('step-${s.name}'),
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: s == step ? paper(.11) : paper(.04),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${i + 1} · ${stepNames[s]}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: s == step ? ink : caption,
                    fontWeight: s == step ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
                if (s.index < step.index) ...[
                  const SizedBox(width: 6),
                  const GlyphMark(Glyph.tick, colour: caption, size: 9),
                ],
              ],
            ),
          ),
        ),
      ],
    ],
  );
}

/// The ring timer (the mockup's breathing ring): how far through the block, and the seconds left.
class RingPainter extends CustomPainter {
  RingPainter({required this.fraction, required this.big, required this.label, this.colour = alphaColour});
  final double fraction; // 0 to 1 through the block
  final String big;
  final String label;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = math.max(20.0, math.min(96.0, size.shortestSide / 2 - 14));
    canvas.drawCircle(
      c,
      r * .96,
      fill(colour.withValues(alpha: .14))..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawCircle(c, r, stroke(paper(.08), 6));
    final f = fraction.clamp(0.0, 1.0);
    if (f > 0) {
      final arc = Path()..addArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * f);
      glowLine(canvas, arc, stroke(colour, 6), blur: 4);
    }
    final bigSize = math.min(44.0, r * .5);
    drawText(
      canvas,
      big,
      c + Offset(0, bigSize * .3),
      TextStyle(fontFamily: sans, fontSize: bigSize, color: ink, height: 1),
      anchor: Anchor.middle,
    );
    drawText(canvas, label, c + Offset(0, bigSize * .3 + 22), chartSans(12), anchor: Anchor.middle);
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.fraction != fraction || old.big != big || old.label != label || old.colour != colour;
}

/// Alpha share in each block, open and closed side by side per round: a bar with its value, a
/// dashed box while it is to come ("now" while it runs), "no reading" with too few seconds. The
/// bars fill the chart's height: the largest share plus a fifth on top (ux pass T1).
class RoundsPainter extends CustomPainter {
  RoundsPainter({required this.run, required this.now, this.running = true});
  final TimedRun run;
  final double now;
  final bool running;

  /// The share at the chart's top: the largest finished block's plus 20%, at least 10%.
  double get top {
    var most = 0.0;
    for (var i = 0; i < run.blocks.length; i++) {
      final v = run.mean(i);
      if (v != null && (!running || now >= run.blocks[i].end)) most = math.max(most, v);
    }
    return math.max(.1, most * 1.2);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rounds = run.blocks.length ~/ 2;
    final base = size.height - 32;
    final maxH = math.max(10.0, base - 20); // room for the value over the tallest bar
    final top = this.top;
    canvas.drawLine(Offset(0, base), Offset(size.width, base), stroke(paper(.1), 1));
    final slot = size.width / rounds;
    final bw = math.min(56.0, slot / 2 - 12);
    final current = running ? run.at(now) : null;
    for (var k = 0; k < rounds; k++) {
      final mid = slot * (k + .5);
      drawText(canvas, 'round ${k + 1}', Offset(mid, base + 29), chartMono(10.5), anchor: Anchor.middle);
      for (var j = 0; j < 2; j++) {
        final i = 2 * k + j;
        final x = mid + (j == 0 ? -bw - 4 : 4);
        final colour = j == 0 ? inkSoft : alphaColour;
        drawText(
          canvas,
          j == 0 ? 'open' : 'closed',
          Offset(x + bw / 2, base + 14),
          chartMono(10.5),
          anchor: Anchor.middle,
        );
        final value = run.mean(i);
        final finished = !running || now >= run.blocks[i].end;
        if (value != null && finished) {
          final h = (value / top).clamp(0.02, 1.0) * maxH;
          final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, base - h, bw, h), const Radius.circular(8));
          canvas.drawRRect(r, fill(colour.withValues(alpha: j == 0 ? .45 : .9)));
          drawText(
            canvas,
            percent(value),
            Offset(x + bw / 2, base - h - 7),
            chartMono(11, colour),
            anchor: Anchor.middle,
          );
        } else {
          final boxH = math.min(maxH * .66, 160.0);
          final box = RRect.fromRectAndRadius(Rect.fromLTWH(x, base - boxH, bw, boxH), const Radius.circular(8));
          _dashedRRect(canvas, box);
          final cy = base - boxH / 2;
          if (finished) {
            drawText(canvas, 'no', Offset(x + bw / 2, cy - 2), chartMono(10.5), anchor: Anchor.middle);
            drawText(canvas, 'reading', Offset(x + bw / 2, cy + 11), chartMono(10.5), anchor: Anchor.middle);
          } else if (i == current) {
            drawText(canvas, 'now', Offset(x + bw / 2, cy + 3), chartMono(10.5), anchor: Anchor.middle);
          }
        }
      }
    }
  }

  void _dashedRRect(Canvas canvas, RRect r) {
    final p = stroke(paper(.14), 1, round: false);
    final rect = r.outerRect;
    dashedLine(canvas, rect.topLeft + const Offset(8, 0), rect.topRight - const Offset(8, 0), p, dash: 3, gap: 4);
    dashedLine(canvas, rect.bottomLeft + const Offset(8, 0), rect.bottomRight - const Offset(8, 0), p, dash: 3, gap: 4);
    dashedLine(canvas, rect.topLeft + const Offset(0, 8), rect.bottomLeft - const Offset(0, 8), p, dash: 3, gap: 4);
    dashedLine(canvas, rect.topRight + const Offset(0, 8), rect.bottomRight - const Offset(0, 8), p, dash: 3, gap: 4);
  }

  @override
  bool shouldRepaint(RoundsPainter old) => true; // the run fills in as seconds arrive
}
