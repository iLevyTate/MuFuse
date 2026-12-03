// What the monitor window shows (015 stage 2b), reduced from the engine's messages
// (src/mufuse/companion/serve.py, monitor.py): the last 8 s of raw signal and pulse, the last two
// minutes of seconds, contact per sensor, the session's events and Look back. Pure Dart.
//
// The ear sensors (TP9, TP10) count in exactly the seconds the engine says they read clean (018):
// each `monitor_second` names them in `counted` and sends their combined shares in `ears`. They are
// measures of their own, never mixed into the forehead's. Since 037 `ears` averages the clean
// seconds of the last 30 s, `ears_coverage` says how much of it that was, and `ears_now` holds the
// ears of that second alone (for Try it's timed blocks).

import 'dart:math' as math;

import 'notes.dart';

const forehead = ['AF7', 'AF8'];
const ears = ['TP9', 'TP10'];
const rawSpan = 8.0; // seconds of raw signal kept
const secondsSpan = 120.0; // seconds of `monitor_second` kept
const bands = ['delta', 'theta', 'alpha', 'beta', 'gamma'];
const countedBands = ['theta', 'alpha', 'beta']; // delta and gamma never get a usual range

/// The forehead sensors are the measure every second; the ears only when the engine counts them.
bool isForehead(String sensor) => forehead.contains(sensor);

/// The words a journal note may be tagged with: the check-in answers, less "own words" (019).
List<String> noteTags(List<String> answers) => [for (final a in answers) if (a != 'own words') a];

/// What the ears' numbers come from (037): "Behind the ears · from 40% of the last 30 s".
String earsCoverageText(double? coverage) {
  if (coverage == null || !coverage.isFinite) return 'Behind the ears';
  return 'Behind the ears · from ${(coverage.clamp(0, 1) * 100).round()}% of the last 30 s';
}

/// The word the engine uses for a value against a usual range (features/usual.py `word`).
String? usualWord(double? value, (double, double)? range) {
  if (value == null || range == null) return null;
  if (value < range.$1) return 'below';
  if (value > range.$2) return 'above';
  return 'within';
}

double? _num(Object? x) => (x as num?)?.toDouble();

/// Alpha above the background slope (039, `alpha_above`, log10) written as times the background's
/// power: 0.3 is "2.0×".
String timesBackground(double v) => '${math.pow(10, v).toStringAsFixed(1)}×';

Map<String, (double, double)>? _usual(Object? raw) {
  if (raw is! Map) return null;
  final out = <String, (double, double)>{};
  raw.forEach((k, v) {
    if (v is List && v.length == 2 && v[0] is num && v[1] is num) {
      out['$k'] = ((v[0] as num).toDouble(), (v[1] as num).toDouble());
    }
  });
  return out;
}

/// How far the usual range has come: qualifying sessions so far, of those needed.
class Progress {
  const Progress([this.sessions = 0, this.needed = 7]);

  factory Progress.of(Object? raw) => raw is Map
      ? Progress((raw['sessions'] as num?)?.toInt() ?? 0, (raw['needed'] as num?)?.toInt() ?? 7)
      : const Progress();

  final int sessions;
  final int needed;

  bool get ready => sessions >= needed;

  /// The session being learnt now (the next one to count), never past the last one needed.
  int get current => math.min(sessions + 1, needed);

  String get learning => 'Learning your usual · session $current of $needed';
}

/// Samples in time order, several channels sharing one clock.
class Trace {
  const Trace([this.t = const [], this.v = const {}]);

  final List<double> t;
  final Map<String, List<double>> v;

  bool get isEmpty => t.isEmpty;

  /// The trace with `samples` added, the last of them at `end`, keeping `keep` seconds.
  Trace add(double end, double hz, Map<String, List<double>> samples, {double keep = rawSpan}) {
    final n = samples.values.fold<int>(0, (a, l) => math.max(a, l.length));
    if (n == 0 || hz <= 0) return this;
    final restart = t.isNotEmpty && end <= t.last; // a clock that went back: a new stream
    final oldT = restart ? const <double>[] : t;
    final times = [...oldT, for (var i = 0; i < n; i++) end - (n - 1 - i) / hz];
    final keys = {...(restart ? const <String>{} : v.keys), ...samples.keys};
    final values = <String, List<double>>{};
    for (final k in keys) {
      final old = restart ? const <double>[] : (v[k] ?? List.filled(oldT.length, double.nan));
      final fresh = samples[k] ?? const <double>[];
      values[k] = [...old, ...fresh, ...List.filled(n - fresh.length, double.nan)];
    }
    var from = 0;
    while (from < times.length && times[from] < end - keep) {
      from++;
    }
    return Trace(times.sublist(from), {for (final e in values.entries) e.key: e.value.sublist(from)});
  }
}

enum SecondQuality { reading, partial, none }

/// The live blood-oxygen second (016 stage d2): Experimental, relative units, changes not levels.
class Oxygen {
  const Oxygen({this.state = 'off', this.settleLeft, this.outer, this.inner});

  factory Oxygen.of(Object? raw) {
    final m = (raw as Map?) ?? const {};
    double? hbo(Object? side) => _num(((side as Map?) ?? const {})['hbo']);
    final state = '${m['state'] ?? 'off'}';
    return Oxygen(
      state: const {'off', 'settling', 'reading'}.contains(state) ? state : 'off',
      settleLeft: _num(m['settle_left_s']),
      outer: hbo(m['outer']),
      inner: hbo(m['inner']),
    );
  }

  final String state; // off, settling or reading
  final double? settleLeft; // seconds of light still to gather for the baseline
  final double? outer; // far detectors' ΔHbO, µM relative
  final double? inner; // near detectors' ΔHbO (mostly scalp)
}

/// One `monitor_second`: the second that ends at `t`.
class Second {
  const Second({
    required this.t,
    this.shares = const {},
    this.perSensor = const {},
    this.contact = const {},
    this.counted = forehead,
    this.bpm,
    this.rmssd,
    this.blinkRate,
    this.blinkTimes = const [],
    this.words = const {},
    this.oxygen = const Oxygen(),
    this.ears,
    this.earsCoverage,
    this.earsNow,
  });

  factory Second.of(Map<String, dynamic> m) {
    Map<String, double?> numbers(Object? raw) =>
        {for (final e in ((raw as Map?) ?? const {}).entries) '${e.key}': _num(e.value)};
    final sensors = (m['sensors'] as Map?) ?? const {};
    final heart = (m['heart'] as Map?) ?? const {};
    final t = _num(m['t']) ?? 0;
    return Second(
      t: t,
      shares: numbers(m['shares']),
      perSensor: {for (final e in sensors.entries) '${e.key}': numbers(e.value)},
      contact: {for (final e in ((m['contact'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
      counted: [for (final s in (m['counted'] as List? ?? forehead)) '$s'],
      bpm: _num(heart['bpm']),
      rmssd: _num(heart['rmssd_ms']),
      blinkRate: _num(m['blinks_per_min']),
      // only the last 10 s are the engine's to say, whatever a message holds
      blinkTimes: [
        for (final b in (m['blinks'] as List? ?? const []))
          if (b is num && b > t - 10 && b <= t) b.toDouble(),
      ],
      words: {for (final e in ((m['words'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
      oxygen: Oxygen.of(m['oxygen']),
      ears: m['ears'] is Map ? numbers(m['ears']) : null,
      earsCoverage: _num(m['ears_coverage']),
      earsNow: m['ears_now'] is Map ? numbers(m['ears_now']) : null,
    );
  }

  final double t;
  final Map<String, double?> shares;
  final Map<String, Map<String, double?>> perSensor; // each counted sensor's theta, alpha and beta
  final Map<String, String> contact;
  final List<String> counted; // the forehead, and an ear sensor in the seconds it reads clean
  final double? bpm;
  final double? rmssd;
  final double? blinkRate; // per minute
  final List<double> blinkTimes; // when the forehead blinks of the last 10 s began (Fit, ux pass Fi2)
  final Map<String, String> words; // the engine's word against the usual range, per series
  final Oxygen oxygen;
  final Map<String, double?>? ears; // the ears' theta, alpha and beta over the clean seconds of 30 s
  final double? earsCoverage; // the share of the last 30 s with a clean ear, 0 to 1 (037)
  final Map<String, double?>? earsNow; // the ears of this second alone; null values when not clean

  bool counts(String sensor) => counted.contains(sensor);

  /// Reading: shares were made and every counted forehead sensor is good. The ears never decide it.
  SecondQuality get quality {
    if (shares['alpha'] == null) return SecondQuality.none;
    final front = counted.where(isForehead);
    final good = front.isNotEmpty && front.every((s) => contact[s] == 'good');
    return good ? SecondQuality.reading : SecondQuality.partial;
  }
}

/// One `features` message (023): every measure of the second that ends at `t`, and the words
/// against the last half hour for those that have them.
class Frame {
  const Frame(this.t, {this.values = const {}, this.words = const {}});

  factory Frame.of(Map<String, dynamic> m) => Frame(
        _num(m['t']) ?? 0,
        values: {for (final e in ((m['values'] as Map?) ?? const {}).entries) '${e.key}': _num(e.value)},
        words: {
          for (final e in ((m['words'] as Map?) ?? const {}).entries)
            if (e.value is String) '${e.key}': e.value as String,
        },
      );

  final double t;
  final Map<String, double?> values; // every series, null where the second had none
  final Map<String, String> words; // "a little higher", against the last half hour
}

class CheckinSeen {
  const CheckinSeen(this.t, {this.source = '', this.answer, this.text});
  final double t;
  final String source;
  final String? answer;
  final String? text;
}

class MarkSeen {
  const MarkSeen(this.t, this.label);
  final double t;
  final String label;
}

class ObservationSeen {
  const ObservationSeen(this.series, this.start, {this.end, this.direction});
  final String series;
  final double start;
  final double? end;
  final String? direction;
}

const mismatch = "doesn't match how I feel";

class Minute {
  const Minute(this.t, this.nGood, this.values);
  final double t; // its start
  final int nGood; // seconds with a forehead reading
  final Map<String, double> values; // median of each series over the minute
}

class SessionRow {
  const SessionRow(this.id, this.started, this.ended);
  final int id;
  final double started;
  final double? ended;
}

/// The rows of a `sessions` reply, oldest first.
List<SessionRow> sessionsOf(Map<String, dynamic> reply) => [
      for (final r in (reply['sessions'] as List? ?? const []))
        if (r is Map && r['id'] is int) SessionRow(r['id'] as int, _num(r['started']) ?? 0, _num(r['ended'])),
    ];

List<CheckinSeen> _checkinsOf(Object? raw) => [
      for (final c in (raw as List? ?? const []))
        if (c is Map)
          CheckinSeen(_num(c['t']) ?? 0, source: '${c['source'] ?? ''}', answer: c['answer'] as String?, text: c['text'] as String?),
    ];

List<MarkSeen> _marksOf(Object? raw) => [
      for (final x in (raw as List? ?? const []))
        if (x is Map) MarkSeen(_num(x['t']) ?? 0, '${x['label'] ?? ''}'),
    ];

List<ObservationSeen> _observationsOf(Object? raw) => [
      for (final o in (raw as List? ?? const []))
        if (o is Map) ObservationSeen('${o['series']}', _num(o['start']) ?? 0, end: _num(o['end']), direction: o['direction'] as String?),
    ];

List<Minute> _minutesOf(Object? raw) => [
      for (final x in (raw as List? ?? const []))
        if (x is Map)
          Minute(_num(x['t']) ?? 0, (x['n_good'] as num?)?.toInt() ?? 0, {
            for (final e in ((x['values'] as Map?) ?? const {}).entries)
              if (e.value is num) '${e.key}': (e.value as num).toDouble(),
          }),
    ];

/// One session for Look back (`lookback` reply; example in tests/data/serve_messages/lookback.json).
class Lookback {
  const Lookback({
    required this.id,
    required this.started,
    this.ended,
    this.checkins = const [],
    this.marks = const [],
    this.observations = const [],
    this.minutes = const [],
    this.leftOut = 0,
    this.usual,
    this.compared = const {},
    this.progress = const Progress(),
  });

  factory Lookback.of(Map<String, dynamic> m) {
    final session = (m['session'] as Map?) ?? const {};
    return Lookback(
      id: (session['id'] as num?)?.toInt() ?? 0,
      started: _num(session['started']) ?? 0,
      ended: _num(session['ended']),
      checkins: _checkinsOf(m['checkins']),
      marks: _marksOf(m['marks']),
      observations: _observationsOf(m['observations']),
      minutes: _minutesOf(m['minutes']),
      leftOut: _num(m['left_out_s']) ?? 0,
      usual: _usual(m['usual']),
      compared: {
        for (final e in ((m['compared'] as Map?) ?? const {}).entries)
          '${e.key}': {for (final c in (e.value as Map).entries) '${c.key}': (c.value as num).toInt()},
      },
      progress: Progress.of(m['progress']),
    );
  }

  final int id;
  final double started;
  final double? ended;
  final List<CheckinSeen> checkins;
  final List<MarkSeen> marks;
  final List<ObservationSeen> observations;
  final List<Minute> minutes;
  final double leftOut; // seconds without a reading
  final Map<String, (double, double)>? usual;
  final Map<String, Map<String, int>> compared;
  final Progress progress;

  /// The end of the session, or of its last minute while it runs.
  double get end => ended ?? (minutes.isEmpty ? started : math.max(started, minutes.last.t + 60));

  List<MarkSeen> get mismatches => [for (final m in marks) if (m.label == mismatch) m];
}

/// A journal note (019): the person's own words, shown exactly as written, never filtered.
class JournalNote {
  const JournalNote(this.t, this.text, {this.tags = const []});
  final double t;
  final String text;
  final List<String> tags;
}

/// One local calendar day across its sessions (`day` reply; example in
/// tests/data/serve_messages/day.json): each minute's medians, the person's notes, check-ins and
/// marks, observations, the usual ranges, and the nearest days before and after that hold anything.
class Day {
  const Day({
    required this.date,
    required this.start,
    required this.end,
    this.sessions = const [],
    this.minutes = const [],
    this.notes = const [],
    this.checkins = const [],
    this.marks = const [],
    this.observations = const [],
    this.usual,
    this.previous,
    this.next,
  });

  factory Day.of(Map<String, dynamic> m) => Day(
        date: '${m['date'] ?? ''}',
        start: _num(m['start']) ?? 0,
        end: _num(m['end']) ?? 0,
        sessions: sessionsOf(m),
        minutes: _minutesOf(m['minutes']),
        notes: [
          for (final n in (m['notes'] as List? ?? const []))
            if (n is Map) JournalNote(_num(n['t']) ?? 0, '${n['text'] ?? ''}', tags: [for (final x in (n['tags'] as List? ?? const [])) '$x']),
        ],
        checkins: _checkinsOf(m['checkins']),
        marks: _marksOf(m['marks']),
        observations: _observationsOf(m['observations']),
        usual: _usual(m['usual']),
        previous: m['previous'] as String?,
        next: m['next'] as String?,
      );

  final String date; // YYYY-MM-DD, local
  final double start; // the day's local midnight, on the engine clock
  final double end;
  final List<SessionRow> sessions;
  final List<Minute> minutes;
  final List<JournalNote> notes;
  final List<CheckinSeen> checkins;
  final List<MarkSeen> marks;
  final List<ObservationSeen> observations;
  final Map<String, (double, double)>? usual;
  final String? previous; // the nearest earlier day that holds anything
  final String? next;

  bool get isEmpty => sessions.isEmpty && minutes.isEmpty && notes.isEmpty && checkins.isEmpty && marks.isEmpty;

  /// Stretches closer than this are one.
  static const join = 120.0;

  /// The stretches of the day that hold something, in order: each sitting with its minutes, and a
  /// minute around a note, check-in or mark made between sittings. The gaps are left out.
  List<(double, double)> get segments {
    final spans = <(double, double)>[
      for (final s in sessions) (s.started, s.ended ?? s.started),
      for (final m in minutes) (m.t, m.t + 60),
      for (final t in [for (final n in notes) n.t, for (final c in checkins) c.t, for (final k in marks) k.t]) (t - 30, t + 30),
    ];
    final clipped = [
      for (final (a, b) in spans)
        if (math.min(b, end) >= math.max(a, start)) (math.max(a, start), math.min(b, end)),
    ]..sort((x, y) => x.$1.compareTo(y.$1));
    final out = <(double, double)>[];
    for (final (a, b) in clipped) {
      if (out.isNotEmpty && a - out.last.$2 <= join) {
        out[out.length - 1] = (out.last.$1, math.max(out.last.$2, b));
      } else {
        out.add((a, b));
      }
    }
    return [for (final (a, b) in out) b > a ? (a, b) : (a, a + 60)];
  }

  /// Seconds of the day inside its stretches.
  double get recorded => segments.fold(0.0, (sum, s) => sum + s.$2 - s.$1);
}

/// The median of each series over the counted minutes (30 or more seconds with a reading) that
/// overlap the `half` seconds either side of `t`.
Map<String, double> around(List<Minute> minutes, double t, {double half = 150}) {
  final near = [for (final m in minutes) if (m.nGood >= 30 && m.t + 60 > t - half && m.t < t + half) m];
  final out = <String, double>{};
  for (final key in {for (final m in near) ...m.values.keys}) {
    final xs = [for (final m in near) if (m.values[key] != null) m.values[key]!]..sort();
    if (xs.isEmpty) continue;
    final mid = xs.length ~/ 2;
    out[key] = xs.length.isOdd ? xs[mid] : (xs[mid - 1] + xs[mid]) / 2;
  }
  return out;
}

/// One pattern of the weeks-long view (`patterns` reply; journal/patterns.py): from random
/// check-ins only, with its n and effect in points, and always a hypothesis (015 decision 30).
class Pattern {
  const Pattern({required this.when, required this.answer, required this.hits, required this.n, required this.effectPts});

  final String when; // "after blink rate higher", "in meetings"
  final String answer;
  final int hits;
  final int n;
  final double effectPts; // share minus the share over all random check-ins, in points

  String get sentence {
    final pts = effectPts.round();
    return 'When you answered “$answer” $when (n = $n): $hits of $n times, '
        '${pts >= 0 ? '+' : ''}$pts points against all your random check-ins.';
  }
}

class Patterns {
  const Patterns({this.rows = const [], this.answered = 0});

  factory Patterns.of(Map<String, dynamic> reply) => Patterns(
        rows: [
          for (final p in (reply['patterns'] is List ? reply['patterns'] as List : const []))
            if (p is Map)
              Pattern(
                when: '${p['when'] ?? ''}',
                answer: '${p['answer'] ?? ''}',
                hits: (p['hits'] as num?)?.toInt() ?? 0,
                n: (p['n'] as num?)?.toInt() ?? 0,
                effectPts: _num(p['effect_pts']) ?? 0,
              ),
        ],
        answered: (reply['random_answered'] as num?)?.toInt() ?? 0,
      );

  final List<Pattern> rows;
  final int answered; // random check-ins answered in the period

  String get empty => 'Patterns appear after a few weeks of random check-ins ($answered answered so far).';
}

/// The chat model (`model` reply): what is installed, what is offered, and a download under way.
class ModelStatus {
  const ModelStatus({
    this.installed,
    this.offerName = '',
    this.offerMb = 0,
    this.licence = '',
    this.own = const [],
    this.fetching = false,
    this.file,
    this.doneMb = 0,
    this.totalMb = 0,
    this.error,
    this.folder,
  });

  factory ModelStatus.of(Map<String, dynamic> m) {
    final offer = (m['offer'] as Map?) ?? const {};
    final moving = m['progress'] as Map?;
    return ModelStatus(
      installed: m['installed'] as String?,
      offerName: '${offer['name'] ?? ''}',
      offerMb: (offer['mb'] as num?)?.toInt() ?? 0,
      licence: '${offer['licence'] ?? ''}',
      own: [for (final o in (m['own'] as List? ?? const [])) '$o'],
      fetching: m['fetching'] == true,
      file: moving?['file'] as String?,
      doneMb: (moving?['done_mb'] as num?)?.toInt() ?? 0,
      totalMb: (moving?['total_mb'] as num?)?.toInt() ?? 0,
      error: m['error'] as String?,
      folder: m['folder'] as String?,
    );
  }

  final String? installed;
  final String offerName;
  final int offerMb;
  final String licence;
  final List<String> own; // every .gguf in the models folder
  final bool fetching;
  final String? file; // the file coming down, while one is
  final int doneMb;
  final int totalMb;
  final String? error;
  final String? folder; // the models folder, for Settings to open

  /// "2.5": the offered model's size in GB, for "about 2.5 GB".
  String get offerGb => gigabytes(offerMb);

  /// The offered model as a person would name it: "Qwen3.5 4B".
  String get offerTitle => modelName(offerName);

  /// How far the download has come, 0 to 1; null when nothing is coming down.
  double? get progress => file == null || totalMb <= 0 ? null : (doneMb / totalMb).clamp(0.0, 1.0);

  String get progressText => '${gigabytes(doneMb)} of ${gigabytes(totalMb)} GB';
}

/// Megabytes as gigabytes with one decimal: 2741 → "2.7".
String gigabytes(int mb) => (mb / 1000).toStringAsFixed(1);

/// A friendly name for a model file (ux pass G4): the quantisation tag and the
/// extension go, an organisation prefix repeated in the name goes, separators become spaces.
/// "Qwen3.5-4B-Q4_K_M.gguf" → "Qwen3.5 4B"; "Qwen_Qwen3-4B-Instruct-2507-Q4_K_M.gguf" →
/// "Qwen3 4B Instruct 2507".
String modelName(String file) {
  var name = file.replaceFirst(RegExp(r'\.gguf$', caseSensitive: false), '');
  name = name.replaceFirst(RegExp(r'[-._](I?Q\d[\w]*|F16|F32|BF16)$', caseSensitive: false), '');
  final org = RegExp(r'^([A-Za-z]+)_(.+)$').firstMatch(name);
  if (org != null && org.group(2)!.toLowerCase().startsWith(org.group(1)!.toLowerCase())) name = org.group(2)!;
  name = name.replaceAll(RegExp(r'[-_]+'), ' ').trim();
  return name.isEmpty ? file : name;
}

/// The headline over Live: a lead, the words that carry the comparison, and the rest.
class Headline {
  const Headline(this.lead, this.emphasis, this.tail, this.more);
  final String lead;
  final String emphasis;
  final String tail;
  final String more; // the line under it
  String get text => '$lead$emphasis$tail';
}

const bandNames = {'delta': 'Delta', 'theta': 'Theta', 'alpha': 'Alpha', 'beta': 'Beta', 'gamma': 'Gamma'};

class MonitorState {
  const MonitorState({
    this.connected = false,
    this.recording = false,
    this.now = 0,
    this.started = 0,
    this.link = '',
    this.sensors = const {},
    this.moving = false,
    this.quiet = false,
    this.battery,
    this.eeg = const Trace(),
    this.ppg = const Trace(),
    this.seconds = const [],
    this.usual,
    this.progress = const Progress(),
    this.checkins = const [],
    this.marks = const [],
    this.observations = const [],
    this.ended = false,
    this.current,
    this.shown,
    this.sessions = const [],
    this.notes = const [],
    this.patterns,
    this.model,
    this.tone = true,
    this.forgetting = false,
    this.answers = const [],
    this.day,
    this.frames = const [],
  });

  final bool connected;
  final bool recording; // the engine is recording this session (sealed, on this machine)
  final double now; // the engine clock at the last status
  final double started; // the session start, on the engine clock
  final String link;
  final Map<String, String> sensors; // contact per sensor from the last status
  final bool moving;
  final bool quiet; // check-ins snoozed or held for focus
  final int? battery; // the headband's battery, percent (042)
  final Trace eeg; // AF7, AF8, TP9, TP10 at 128 Hz, the last 8 s
  final Trace ppg; // the pulse at 32 Hz, the last 8 s ('ppg')
  final List<Second> seconds; // the last 2 minutes
  final Map<String, (double, double)>? usual; // null until the usual range is ready
  final Progress progress;
  final List<CheckinSeen> checkins; // this session's, as they arrive
  final List<MarkSeen> marks;
  final List<ObservationSeen> observations;
  final bool ended;
  final Lookback? current; // this session, for the timeline on Live
  final Lookback? shown; // the session Look back shows
  final List<SessionRow> sessions;
  final List<Note> notes; // the knowledge base, once fetched
  final Patterns? patterns; // the last 60 days, once Look back asked
  final ModelStatus? model; // the chat model, while first run or settings watch it
  final bool tone; // the soft tone with a change prompt (setting `prompt_tone`)
  final bool forgetting; // Delete everything is under way: the engine stops and removes it all
  final List<String> answers; // the check-in answers (`hello`), which tag a journal note
  final Day? day; // the day Look back shows, once asked
  final List<Frame> frames; // every measure, second by second, the last 2 minutes (023)

  static const kept = 500;

  double get elapsed => now > started ? now - started : 0;

  Second? get last => seconds.isEmpty ? null : seconds.last;

  /// A sensor's contact: the last status, else the last second; nothing while the headband
  /// reconnects (041: the last second's "reading" stayed on screen after the link dropped).
  String? contact(String sensor) => link == 'reconnecting' ? null : sensors[sensor] ?? last?.contact[sensor];

  /// Whether `sensor` counts now: the forehead always; an ear in the newest second it read clean.
  bool counts(String sensor) => isForehead(sensor) || (last?.counts(sensor) ?? false);

  /// The ears' mean share of `band` over the last `span` seconds they read clean; null with none.
  double? recentEars(String band, [double span = 10]) {
    final xs = [for (final s in recent(span)) if (s.ears?[band] != null) s.ears![band]!];
    return xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length;
  }

  /// How many of the last `span` seconds had the ears' numbers (from their clean seconds of 30 s).
  int earSeconds([double span = 10]) => recent(span).where((s) => s.ears?['alpha'] != null).length;

  /// The newest second's share of the last 30 s with a clean ear (037); null before the engine says.
  double? get earsCoverage => last?.earsCoverage;

  /// The newest second's value of `series`; null when it had none.
  double? latest(String series) => frames.isEmpty ? null : frames.last.values[series];

  /// The share of the last `span` seconds that a 0/1 mark (`eye_mark`, `moving`) was 1; null when
  /// none of them said.
  double? marked(String series, [double span = 60]) {
    if (frames.isEmpty) return null;
    final end = frames.last.t;
    final xs = [for (final f in frames) if (f.t > end - span) ?f.values[series]];
    return xs.isEmpty ? null : xs.where((x) => x >= .5).length / xs.length;
  }

  /// The newest second's word against the last half hour; "usual" reads as "steady".
  String? halfHour(String series) {
    final w = frames.isEmpty ? null : frames.last.words[series];
    return w == 'usual' ? 'steady' : w;
  }

  /// Whether `sensor`'s own shares came in the newest second: always for a clean forehead, for an
  /// ear only in the seconds it reads clean (018).
  bool sensorClean(String sensor) => latest('${sensor.toLowerCase()}_alpha_share') != null;

  /// The seconds of the last `span` seconds, ending at the newest.
  List<Second> recent([double span = 10]) {
    final l = last;
    if (l == null) return const [];
    return [for (final s in seconds) if (s.t > l.t - span) s];
  }

  /// The mean of `series` over the frames of the last `span` seconds that had it (039: alpha above
  /// the background slope, the compared alpha).
  double? recentValue(String series, [double span = 10]) {
    if (frames.isEmpty) return null;
    final end = frames.last.t;
    final xs = [for (final f in frames) if (f.t > end - span) ?f.values[series]];
    return xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length;
  }

  /// The mean share of `band` over the last `span` seconds that had one.
  double? recentShare(String band, [double span = 10]) {
    final xs = [for (final s in recent(span)) if (s.shares[band] != null) s.shares[band]!];
    return xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length;
  }

  /// How many of the last `span` seconds the engine said `word` for `series`.
  int secondsSaid(String series, String word, [double span = 10]) =>
      recent(span).where((s) => s.words[series] == word).length;

  /// Seconds in a row, up to now, with both forehead sensors good.
  int get goodStreak => _streak((s) => forehead.every((f) => s.contact[f] == 'good'));

  /// Seconds in a row, up to now, with `sensor` good.
  int streak(String sensor) => _streak((s) => s.contact[sensor] == 'good');

  int _streak(bool Function(Second s) good) {
    var n = 0;
    for (final s in seconds.reversed) {
      if (!good(s)) break;
      n++;
    }
    return n;
  }

  /// Ready to start: both forehead sensors read well for 10 seconds in a row.
  bool get fitted => goodStreak >= 10;

  /// Blinks the engine found on the forehead in the last 10 s (Fit's "blink twice").
  int get blinksSeen => last?.blinkTimes.length ?? 0;

  /// Clean minutes of this session so far: its forehead seconds with a reading, by the engine's
  /// minutes. A session counts towards the usual range once it has 10 (features/usual.py).
  int get cleanMinutes => (current?.minutes.fold<int>(0, (a, m) => a + m.nGood) ?? 0) ~/ 60;

  static const _rank = {'none': 0, 'noisy': 1, 'settling': 2, 'good': 3};

  /// The headline on Fit: the forehead sensor to fix first, or that the reading is ready.
  Headline get fitHeadline {
    const more = 'Ready when both forehead sensors read well for 10 seconds in a row.';
    if (fitted) return const Headline('', 'Ready', '. Both forehead sensors are reading.', 'Start when you are ready.');
    final worst = forehead.reduce((a, b) => (_rank[contact(a)] ?? -1) <= (_rank[contact(b)] ?? -1) ? a : b);
    return switch (contact(worst)) {
      null => const Headline('', 'Waiting for a reading', '.', more),
      'none' => Headline('', worst, ' is not touching yet.', more),
      'good' => const Headline('Almost there. ', 'Hold still', ' for a few seconds.', more),
      _ => Headline('Almost there. ', worst, ' is touching but not reading cleanly yet.', more),
    };
  }

  Headline get headline {
    if (seconds.isEmpty) {
      return Headline('', 'Waiting for a reading', '.',
          connected ? 'Put the headband on; Fit shows each sensor.' : "MuFuse's background service isn't running. Reopen MuFuse to start it.");
    }
    final usual = this.usual;
    if (usual == null) {
      return Headline('', progress.learning, '.',
          'Readings are shown as they come; comparisons start once your usual is known.');
    }
    var best = ('', '', 0);
    for (final band in ['alpha', 'theta', 'beta']) {
      for (final word in ['above', 'below']) {
        final n = secondsSaid(band == 'alpha' ? 'alpha_above' : '${band}_share', word); // 039
        if (n > best.$3) best = (band, word, n);
      }
    }
    final more = [
      ?_heart(last?.words['hr_bpm']),
      ?_blinks(last?.words['blinks_per_min']),
      'Where is your attention right now?',
    ].join(' ');
    if (best.$3 < 6) {
      return Headline('Brain rhythms are ', 'within your usual range', ', most of the last 10 seconds.', more);
    }
    final n = recent().length;
    // 039: the forehead's alpha is compared as alpha above the background slope, not its share
    final lead = best.$1 == 'alpha' ? 'Alpha over the background is ' : '${bandNames[best.$1]} share is ';
    return Headline(lead, '${best.$2} your usual range', ', ${best.$3} of the last $n seconds.', more);
  }

  static String? _heart(String? w) => w == null ? null : 'Heart rate ${w == 'within' ? 'within' : w} your usual.';

  static String? _blinks(String? w) => switch (w) {
        'below' => 'Fewer blinks than usual.',
        'above' => 'More blinks than usual.',
        'within' => 'Blinks within your usual.',
        _ => null,
      };

  MonitorState copyWith({
    bool? connected,
    bool? recording,
    double? now,
    double? started,
    String? link,
    Map<String, String>? sensors,
    bool? moving,
    bool? quiet,
    int? battery,
    Trace? eeg,
    Trace? ppg,
    List<Second>? seconds,
    Map<String, (double, double)>? Function()? usual,
    Progress? progress,
    List<CheckinSeen>? checkins,
    List<MarkSeen>? marks,
    List<ObservationSeen>? observations,
    bool? ended,
    Lookback? Function()? current,
    Lookback? Function()? shown,
    List<SessionRow>? sessions,
    List<Note>? notes,
    Patterns? Function()? patterns,
    ModelStatus? Function()? model,
    bool? tone,
    bool? forgetting,
    List<String>? answers,
    Day? Function()? day,
    List<Frame>? frames,
  }) =>
      MonitorState(
        connected: connected ?? this.connected,
        recording: recording ?? this.recording,
        now: now ?? this.now,
        started: started ?? this.started,
        link: link ?? this.link,
        sensors: sensors ?? this.sensors,
        moving: moving ?? this.moving,
        quiet: quiet ?? this.quiet,
        battery: battery ?? this.battery,
        eeg: eeg ?? this.eeg,
        ppg: ppg ?? this.ppg,
        seconds: seconds ?? this.seconds,
        usual: usual != null ? usual() : this.usual,
        progress: progress ?? this.progress,
        checkins: checkins ?? this.checkins,
        marks: marks ?? this.marks,
        observations: observations ?? this.observations,
        ended: ended ?? this.ended,
        current: current != null ? current() : this.current,
        shown: shown != null ? shown() : this.shown,
        sessions: sessions ?? this.sessions,
        notes: notes ?? this.notes,
        patterns: patterns != null ? patterns() : this.patterns,
        model: model != null ? model() : this.model,
        tone: tone ?? this.tone,
        forgetting: forgetting ?? this.forgetting,
        answers: answers ?? this.answers,
        day: day != null ? day() : this.day,
        frames: frames ?? this.frames,
      );

  static List<T> _capped<T>(List<T> all) => all.length > kept ? all.sublist(all.length - kept) : all;

  MonitorState withMark(double t, String label) => copyWith(marks: _capped([...marks, MarkSeen(t, label)]));
}

/// The state after one message. Messages of another version or of an unknown type change nothing.
MonitorState reduceMonitor(MonitorState s, Map<String, dynamic> m) {
  if (m['v'] != 1) return s;
  switch (m['type']) {
    case 'hello':
      return s.copyWith(
        connected: true,
        ended: false,
        recording: m['recording'] != null,
        tone: m['tone'] is bool ? m['tone'] as bool : s.tone,
        answers: m['answers'] is List ? [for (final a in m['answers'] as List) '$a'] : s.answers,
      );
    case 'forgetting':
      return s.copyWith(forgetting: true);
    case 'status':
      final t = _num(m['t']);
      final elapsed = _num(m['elapsed']);
      return s.copyWith(
        connected: true,
        now: t ?? s.now,
        started: t != null && elapsed != null ? t - elapsed : s.started,
        link: (m['link'] as String?) ?? s.link,
        sensors: {for (final e in ((m['sensors'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
        moving: m['moving'] == true,
        quiet: m['snoozed'] == true || m['focus'] == true,
        battery: (m['battery'] as num?)?.round(),
      );
    case 'monitor_raw':
      final t = _num(m['t']);
      if (t == null) return s;
      List<double> nums(Object? raw) => [for (final x in (raw as List? ?? const [])) _num(x) ?? double.nan];
      final eeg = {for (final e in ((m['eeg'] as Map?) ?? const {}).entries) '${e.key}': nums(e.value)};
      return s.copyWith(
        connected: true,
        eeg: s.eeg.add(t, _num(m['hz']) ?? 128, eeg),
        ppg: s.ppg.add(t, _num(m['ppg_hz']) ?? 32, {'ppg': nums(m['ppg'])}),
      );
    case 'monitor_second':
      final second = Second.of(m);
      final all = [
        for (final x in s.seconds)
          if (x.t > second.t - secondsSpan && x.t < second.t) x,
        second,
      ];
      return s.copyWith(
        connected: true,
        seconds: all,
        usual: () => _usual(m['usual']),
        progress: Progress.of(m['progress']),
      );
    case 'features':
      final frame = Frame.of(m);
      return s.copyWith(frames: [
        for (final x in s.frames)
          if (x.t > frame.t - secondsSpan && x.t < frame.t) x,
        frame,
      ]);
    case 'checkin':
      final t = _num(m['t']) ?? s.now;
      return s.copyWith(checkins: MonitorState._capped([...s.checkins, CheckinSeen(t, source: '${m['source'] ?? ''}')]));
    case 'observation':
      final series = '${m['series']}';
      final t = _num(m['t']) ?? s.now;
      if (m['state'] == 'start') {
        final o = ObservationSeen(series, _num(m['since']) ?? t, direction: m['direction'] as String?);
        return s.copyWith(observations: MonitorState._capped([...s.observations, o]));
      }
      return s.copyWith(observations: [
        for (final o in s.observations)
          o.series == series && o.end == null ? ObservationSeen(series, o.start, end: t, direction: o.direction) : o,
      ]);
    case 'session':
      return m['state'] == 'ended' ? s.copyWith(ended: true) : s;
    default:
      return s;
  }
}
