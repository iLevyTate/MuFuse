// What the strip shows, reduced from the engine's messages (src/mufuse/companion/serve.py).
// Words about the signal come from the engine (`status.line`) and are shown as they are.

import 'a2ui_model.dart';

/// How good the signal is. It grades the signal only, never the person (docs/BRAND.md).
enum Quality { waiting, good, fair, poor }

class CheckinView {
  const CheckinView({required this.id, required this.question, required this.answers, required this.source, this.prompt});

  final int id;
  final String question;
  final List<String> answers;
  final String source;
  final String? prompt; // a shift check-in's change prompt (015 decision 29), shown as sent
}

/// What happened when, on the engine clock: the horizon draws these (005d decision 5).
enum MomentKind { shift, checkin, mark }

class Moment {
  const Moment(this.kind, this.start, {this.end, this.series});

  final MomentKind kind;
  final double start;
  final double? end; // a shift still open has none
  final String? series; // the measure that shifted
}

/// One line of the chat. `text` is shown exactly as it came: never re-worded in Dart.
class ChatLine {
  const ChatLine({
    required this.role,
    required this.text,
    this.source = '',
    this.model,
    this.cloud = false,
    this.t = 0,
    this.tag,
  });

  /// From a `chat` message of the engine.
  factory ChatLine.of(Map<String, dynamic> m) => ChatLine(
        role: (m['role'] as String?) ?? 'assistant',
        text: (m['text'] as String?) ?? '',
        source: (m['source'] as String?) ?? '',
        model: m['model'] as String?,
        cloud: m['cloud'] == true,
        t: (m['t'] as num?)?.toDouble() ?? 0,
      );

  final String role; // 'assistant' from the engine, 'you' for what the wearer typed
  final String text;
  final String source;
  final String? model;
  final bool cloud; // the words came from a cloud model: always shown with a badge
  final double t;
  final String? tag; // an insight's title and tier, shown beside its text
}

/// The frames of z the strip keeps for the Now card's lines (046): two minutes, one a second.
const zTrailKept = 120;

class StripState {
  const StripState({
    this.connected = false,
    this.device,
    this.question = "What's on your mind?",
    this.elapsed = 0,
    this.link = '',
    this.sensors = const {},
    this.line = '',
    this.snoozed = false,
    this.snoozedUntil,
    this.battery,
    this.focus = false,
    this.checkin,
    this.ended = false,
    this.chat = const [],
    this.cards = const {},
    this.cloud = false,
    this.tone = true,
    this.values = const {},
    this.z = const {},
    this.zTrail = const {},
    this.words = const {},
    this.started = 0,
    this.now = 0,
    this.moments = const [],
    this.answers = const [],
  });

  final bool connected;
  final String? device;
  final String question;
  final double elapsed;
  final String link;
  final Map<String, String> sensors;
  final String line;
  final bool snoozed;
  final double? snoozedUntil; // when the snooze ends, engine clock (040)
  final int? battery; // the headband's battery, percent; null before its first reading (042)
  final bool focus;
  final CheckinView? checkin;
  final bool ended;
  final List<ChatLine> chat;
  final Map<String, A2uiSurface> cards; // A2UI cards in the chat, by surface id (034)
  final bool cloud; // whether the cloud model is switched on
  final bool tone; // the soft tone with a change prompt (on by default)
  final Map<String, double?> values; // the last feature frame, in each measure's own unit
  final Map<String, double?> z; // against the wearer's baseline; null while it forms
  final Map<String, List<double?>> zTrail; // 046: each z of the last zTrailKept frames, oldest first
  final Map<String, String?> words; // the engine's word for each z (describe.word)
  final double started; // the session start, on the engine clock
  final double now; // the engine clock at the last status
  final List<Moment> moments;
  final List<String> answers; // the check-in answers (`hello`): a journal note's optional tags

  static const chatKept = 100;
  static const momentsKept = 500;

  /// The measures in a shift that has not ended.
  Set<String> get shifting => {
        for (final m in moments)
          if (m.kind == MomentKind.shift && m.end == null && m.series != null) m.series!,
      };

  StripState withMoment(Moment m) {
    final all = [...moments, m];
    return copyWith(moments: all.length > momentsKept ? all.sublist(all.length - momentsKept) : all);
  }

  StripState withMark(double t) => withMoment(Moment(MomentKind.mark, t));
  static const forehead = ['AF7', 'AF8'];
  static const _rank = {'none': 0, 'noisy': 1, 'settling': 2, 'good': 3};

  Quality get quality {
    if (!connected || sensors.isEmpty) return Quality.waiting;
    if (link.isNotEmpty && link != 'streaming') return Quality.poor;
    final good = forehead.where((s) => sensors[s] == 'good').length;
    if (good == 2) return Quality.good;
    if (good == 1) return Quality.fair;
    final anyOff = forehead.any((s) => (sensors[s] ?? 'none') == 'none');
    return anyOff ? Quality.poor : Quality.fair;
  }

  /// A few words next to the dot: which sensor to fix, or that the signal is good.
  String get qualityText {
    if (!connected) return 'not connected';
    if (link == 'waiting') return 'no headband'; // 045: the engine waits for it to be turned on
    if (link.isNotEmpty && link != 'streaming') return link;
    if (sensors.isEmpty) return 'waiting for signal';
    final out = forehead.where((s) => sensors[s] != 'good').toList()
      ..sort((a, b) => (_rank[sensors[a]] ?? 0).compareTo(_rank[sensors[b]] ?? 0));
    return out.isEmpty ? 'forehead reading' : 'fix ${out.first}';
  }

  String get clock {
    final whole = elapsed < 0 ? 0 : elapsed.floor();
    final h = whole ~/ 3600;
    final m = (whole % 3600) ~/ 60;
    final s = whole % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  StripState copyWith({
    bool? connected,
    String? device,
    String? question,
    double? elapsed,
    String? link,
    Map<String, String>? sensors,
    String? line,
    bool? snoozed,
    double? Function()? snoozedUntil,
    int? Function()? battery,
    bool? focus,
    CheckinView? Function()? checkin,
    bool? ended,
    List<ChatLine>? chat,
    Map<String, A2uiSurface>? cards,
    bool? cloud,
    bool? tone,
    Map<String, double?>? values,
    Map<String, double?>? z,
    Map<String, List<double?>>? zTrail,
    Map<String, String?>? words,
    double? started,
    double? now,
    List<Moment>? moments,
    List<String>? answers,
  }) =>
      StripState(
        connected: connected ?? this.connected,
        device: device ?? this.device,
        question: question ?? this.question,
        elapsed: elapsed ?? this.elapsed,
        link: link ?? this.link,
        sensors: sensors ?? this.sensors,
        line: line ?? this.line,
        snoozed: snoozed ?? this.snoozed,
        snoozedUntil: snoozedUntil != null ? snoozedUntil() : this.snoozedUntil,
        battery: battery != null ? battery() : this.battery,
        focus: focus ?? this.focus,
        checkin: checkin != null ? checkin() : this.checkin,
        ended: ended ?? this.ended,
        chat: chat ?? this.chat,
        cards: cards ?? this.cards,
        cloud: cloud ?? this.cloud,
        tone: tone ?? this.tone,
        values: values ?? this.values,
        z: z ?? this.z,
        zTrail: zTrail ?? this.zTrail,
        words: words ?? this.words,
        started: started ?? this.started,
        now: now ?? this.now,
        moments: moments ?? this.moments,
        answers: answers ?? this.answers,
      );

  /// The state with one more chat line, keeping the newest `chatKept`.
  StripState withLine(ChatLine line) {
    final all = [...chat, line];
    return copyWith(chat: all.length > chatKept ? all.sublist(all.length - chatKept) : all);
  }
}

/// The state after one message. Messages of another version or of an unknown type change nothing.
StripState reduce(StripState s, Map<String, dynamic> m) {
  if (m['v'] != 1) return s;
  switch (m['type']) {
    case 'hello':
      return s.copyWith(
        connected: true,
        ended: false,
        device: m['device'] as String?,
        question: (m['question'] as String?) ?? s.question,
        cloud: m['cloud'] is bool ? m['cloud'] as bool : s.cloud,
        tone: m['tone'] is bool ? m['tone'] as bool : s.tone,
        answers: m['answers'] is List ? [for (final a in m['answers'] as List) '$a'] : s.answers,
      );
    case 'status':
      final sensors = <String, String>{};
      final raw = m['sensors'];
      if (raw is Map) {
        raw.forEach((k, v) => sensors['$k'] = '$v');
      }
      final open = m['open_checkin'];
      final t = (m['t'] as num?)?.toDouble();
      final elapsed = (m['elapsed'] as num?)?.toDouble();
      return s.copyWith(
        connected: true,
        now: t ?? s.now,
        started: t != null && elapsed != null ? t - elapsed : s.started,
        elapsed: elapsed ?? s.elapsed,
        link: (m['link'] as String?) ?? s.link,
        sensors: sensors,
        line: (m['line'] as String?) ?? s.line,
        snoozed: m['snoozed'] == true,
        snoozedUntil: () => (m['snoozed_until'] as num?)?.toDouble(),
        battery: () => (m['battery'] as num?)?.round() ?? s.battery,
        focus: m['focus'] == true,
        // A check-in the engine no longer holds open is gone, whatever message was missed.
        checkin: open == null ? () => null : null,
      );
    case 'checkin':
      return s
          .withMoment(Moment(MomentKind.checkin, (m['t'] as num?)?.toDouble() ?? s.now))
          .copyWith(
            checkin: () => CheckinView(
              id: m['id'] as int,
              question: (m['question'] as String?) ?? s.question,
              answers: [for (final a in (m['answers'] as List? ?? const [])) '$a'],
              source: (m['source'] as String?) ?? '',
              prompt: m['prompt'] as String?,
            ),
          );
    case 'features':
      Map<String, double?> numbers(Object? raw) =>
          {for (final e in ((raw as Map?) ?? const {}).entries) '${e.key}': (e.value as num?)?.toDouble()};
      final z = numbers(m['z']);
      List<double?> kept(List<double?> all) => all.length > zTrailKept ? all.sublist(all.length - zTrailKept) : all;
      return s.copyWith(
        values: numbers(m['values']),
        z: z,
        zTrail: {for (final e in z.entries) e.key: kept([...?s.zTrail[e.key], e.value])},
        words: {for (final e in ((m['words'] as Map?) ?? const {}).entries) '${e.key}': e.value as String?},
      );
    case 'observation':
      final series = m['series'] as String?;
      final t = (m['t'] as num?)?.toDouble() ?? s.now;
      if (m['state'] == 'start') {
        return s.withMoment(Moment(MomentKind.shift, (m['since'] as num?)?.toDouble() ?? t, series: series));
      }
      // An end closes the open shift of the same measure.
      return s.copyWith(moments: [
        for (final x in s.moments)
          x.kind == MomentKind.shift && x.end == null && x.series == series
              ? Moment(MomentKind.shift, x.start, end: t, series: series)
              : x,
      ]);
    case 'insight':
      return s.withLine(ChatLine(
        role: 'assistant',
        text: (m['text'] as String?) ?? '',
        source: 'insight',
        t: (m['t'] as num?)?.toDouble() ?? 0,
        tag: '${m['title'] ?? m['interpreter']} · ${m['tier'] ?? ''}',
      ));
    case 'checkin_closed':
      return s.checkin?.id == m['id'] ? s.copyWith(checkin: () => null) : s;
    case 'chat':
      return s.withLine(ChatLine.of(m));
    case 'a2ui': // a card in the chat (034): a line of its own, gone when the card is deleted
      final message = m['message'];
      if (message is! Map) return s;
      final env = Map<String, dynamic>.from(message);
      final cards = reduceA2ui(s.cards, env);
      final created = env['createSurface'] is Map ? '${(env['createSurface'] as Map)['surfaceId']}' : null;
      var next = s.copyWith(cards: cards);
      if (created != null && cards.containsKey(created)) next = next.withLine(ChatLine(role: 'card', text: created));
      if (env['deleteSurface'] is Map) {
        final gone = '${(env['deleteSurface'] as Map)['surfaceId']}';
        next = next.copyWith(chat: [for (final l in next.chat) if (!(l.role == 'card' && l.text == gone)) l]);
      }
      return next;
    case 'session':
      return m['state'] == 'ended' ? s.copyWith(ended: true, checkin: () => null) : s;
    default:
      return s;
  }
}
