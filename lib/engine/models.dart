import 'dart:math';

/// Data model for a tournament. Everything here is plain data + JSON; the
/// logic lives in the other engine files so it can be unit-tested headless.

final _rng = Random();

String newId() {
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  return List.generate(10, (_) => chars[_rng.nextInt(chars.length)]).join();
}

/// [elimination]: a single-elimination bracket from the first round (no Swiss
/// stage); the bracket machinery is the same one the top cut uses.
enum TFormat { swiss, roundRobin, elimination }

/// Tiebreakers after match points, in the order the host picked.
/// omw / oomw = opponents' (opponents') match-win %, gwp = own game-win %,
/// ogw = opponents' game-win %.
const allTiebreakers = ['omw', 'oomw', 'gwp', 'ogw'];
const defaultTiebreakers = ['omw', 'oomw'];

/// What a late entry gets for the rounds they missed.
enum LateAs { none, loss, win }

enum Stage { swiss, top }

/// How a match ended. [doubleLoss] is no longer offered in the UI (time-outs
/// are reported as a 0-0 draw) but stays so old saved results still load.
enum Outcome { p1, p2, draw, doubleLoss }

class Player {
  final String id;
  String name;
  bool dropped;

  /// Firebase user id when the player joined with an account; null = guest
  /// added by name by the host.
  final String? uid;

  /// Fixed random number used as the last tiebreaker ("decided randomly").
  final int tieRand;

  /// Late entry: Swiss rounds that were already under way when the player was
  /// added (they weren't paired in them), and how those rounds count.
  int missed;
  LateAs missedAs;

  /// The host called this player: 'deck' (deck check) or 'judge' (see the
  /// judge after the match). Null = not called.
  String? call;

  Player({
    required this.id,
    required this.name,
    this.dropped = false,
    this.uid,
    int? tieRand,
    this.missed = 0,
    this.missedAs = LateAs.none,
    this.call,
  }) : tieRand = tieRand ?? _rng.nextInt(1 << 30);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'dropped': dropped,
    'tieRand': tieRand,
    if (uid != null) 'uid': uid,
    if (missed > 0) 'missed': missed,
    if (missedAs != LateAs.none) 'missedAs': missedAs.name,
    if (call != null) 'call': call,
  };

  factory Player.fromJson(Map<String, dynamic> j) => Player(
    id: j['id'] as String,
    name: j['name'] as String,
    dropped: j['dropped'] as bool? ?? false,
    uid: j['uid'] as String?,
    tieRand: j['tieRand'] as int?,
    missed: j['missed'] as int? ?? 0,
    missedAs: LateAs.values.asNameMap()[j['missedAs']] ?? LateAs.none,
    call: j['call'] as String?,
  );
}

class MatchResult {
  /// The same result with the two players' sides swapped.
  MatchResult get flipped => MatchResult(
    switch (outcome) {
      Outcome.p1 => Outcome.p2,
      Outcome.p2 => Outcome.p1,
      final o => o,
    },
    g2,
    g1,
  );

  final Outcome outcome;

  /// Game wins (best-of-3). For best-of-1 these are 1-0 / 0-1 / 0-0.
  final int g1;
  final int g2;

  const MatchResult(this.outcome, [this.g1 = 0, this.g2 = 0]);

  Map<String, dynamic> toJson() => {'o': outcome.index, 'g1': g1, 'g2': g2};

  factory MatchResult.fromJson(Map<String, dynamic> j) =>
      MatchResult(Outcome.values[j['o'] as int], j['g1'] as int? ?? 0, j['g2'] as int? ?? 0);
}

class Match {
  final String id;
  int table;
  String p1;
  String? p2; // null = bye
  MatchResult? result;

  /// Top cut only: the match for 3rd place.
  final bool thirdPlace;

  /// Where the result came from (online): `host`, `dispute` (host decided),
  /// `c:UID` (that player reported, the opponent confirmed), `g:UID`
  /// (that player reported against a guest). Null for local events.
  String? by;

  Match({String? id, required this.table, required this.p1, this.p2, this.result, this.thirdPlace = false, this.by})
    : id = id ?? newId();

  bool get isBye => p2 == null;
  bool get done => isBye || result != null;

  String? get winner {
    if (isBye) return p1;
    switch (result?.outcome) {
      case Outcome.p1:
        return p1;
      case Outcome.p2:
        return p2;
      default:
        return null;
    }
  }

  String? get loser {
    if (isBye) return null;
    switch (result?.outcome) {
      case Outcome.p1:
        return p2;
      case Outcome.p2:
        return p1;
      default:
        return null;
    }
  }

  bool involves(String pid) => p1 == pid || p2 == pid;

  Map<String, dynamic> toJson() => {
    'id': id,
    'table': table,
    'p1': p1,
    'p2': p2,
    if (result != null) 'r': result!.toJson(),
    if (thirdPlace) 'third': true,
    if (by != null) 'by': by,
  };

  factory Match.fromJson(Map<String, dynamic> j) => Match(
    id: j['id'] as String,
    table: j['table'] as int,
    p1: j['p1'] as String,
    p2: j['p2'] as String?,
    result: j['r'] == null ? null : MatchResult.fromJson(j['r'] as Map<String, dynamic>),
    thirdPlace: j['third'] as bool? ?? false,
    by: j['by'] as String?,
  );
}

class Round {
  final int number; // 1-based within its stage
  final Stage stage;
  final List<Match> matches;

  /// Online tournaments: false while the host is still reviewing the pairing
  /// (a draft players can't see). Local tournaments always publish at once.
  bool published;

  /// When the round went out to the players (epoch ms); shown to the host only.
  int? sentMs;

  Round({required this.number, required this.stage, required this.matches, this.published = true, this.sentMs});

  bool get complete => matches.every((m) => m.done);
  int get pending => matches.where((m) => !m.done).length;
  bool get anyResult => matches.any((m) => !m.isBye && m.result != null);

  Map<String, dynamic> toJson() => {
    'n': number,
    's': stage.index,
    'm': matches.map((m) => m.toJson()).toList(),
    if (!published) 'pub': false,
    if (sentMs != null) 'at': sentMs,
  };

  factory Round.fromJson(Map<String, dynamic> j) => Round(
    number: j['n'] as int,
    stage: Stage.values[j['s'] as int],
    matches: (j['m'] as List).map((e) => Match.fromJson(e as Map<String, dynamic>)).toList(),
    published: j['pub'] as bool? ?? true,
    sentMs: (j['at'] as num?)?.toInt(),
  );
}

/// Settings for the prize table.
class PrizeConfig {
  /// Language-neutral unit codes. Shown localized in the UI.
  static const packs = 'packs';
  static const ils = 'ILS';

  String unit; // [packs] or [ils]
  double entryFee;
  double extra; // sponsor / store-added amount
  double houseCut; // percent kept by the organiser
  double step; // rounding step; 1 for packs
  bool splitTies; // average shares inside top-cut groups (3-4, 5-8, ...)
  List<double> percents; // per place, index 0 = 1st

  /// Players on the same points (outside the top cut) pool the prizes of the
  /// places they hold and share them equally; a unit that can't be split goes
  /// by the tiebreakers. Off = the tiebreakers alone decide (the old way).
  bool byPoints;

  /// Hand-set final amounts by player id (the host's adjustments). They win
  /// over the calculated amount; a player outside the table can be added.
  Map<String, double> manual;

  bool get isMoney => unit == ils;

  /// Default: prizes in booster packs, each player puts in one pack.
  PrizeConfig({
    this.unit = packs,
    this.entryFee = 1,
    this.extra = 0,
    this.houseCut = 0,
    this.step = 1,
    this.splitTies = true,
    List<double>? percents,
    this.byPoints = false,
    Map<String, double>? manual,
  }) : percents = percents ?? [50, 30, 20],
       manual = manual ?? {};

  /// Older saves stored the unit as display text: "₪" for money, or the
  /// Hebrew "חבילות" / "בוסטרים" for packs. A missing unit was money.
  static String unitFromJson(Object? raw) {
    if (raw == null || raw == ils || raw == '₪') return ils;
    return packs;
  }

  Map<String, dynamic> toJson() => {
    'unit': unit,
    'fee': entryFee,
    'extra': extra,
    'cut': houseCut,
    'step': step,
    'split': splitTies,
    'pct': percents,
    if (byPoints) 'byPts': true,
    if (manual.isNotEmpty) 'adj': manual,
  };

  factory PrizeConfig.fromJson(Map<String, dynamic> j) => PrizeConfig(
    unit: unitFromJson(j['unit']),
    entryFee: (j['fee'] as num?)?.toDouble() ?? 0,
    extra: (j['extra'] as num?)?.toDouble() ?? 0,
    houseCut: (j['cut'] as num?)?.toDouble() ?? 0,
    step: (j['step'] as num?)?.toDouble() ?? 1,
    splitTies: j['split'] as bool? ?? true,
    percents: (j['pct'] as List?)?.map((e) => (e as num).toDouble()).toList(),
    byPoints: j['byPts'] as bool? ?? false,
    manual: (j['adj'] as Map?)?.map((k, v) => MapEntry(k as String, (v as num).toDouble())),
  );
}

class Tournament {
  final String id;
  String name;
  final DateTime created;
  TFormat format;
  int swissRounds; // for round robin this is derived from the schedule
  int topCut; // 0 = none, otherwise 2/4/8/16/32/64
  int swissBestOf;
  int topBestOf;
  bool thirdPlace;
  double omwFloor; // e.g. 0.33; 0 to disable

  /// Match points (Bandai: win 3, draw 1) and the tiebreakers after them.
  int winPoints;
  int drawPoints;
  List<String> tiebreakers;

  /// Online: players in the event may show the join QR to friends (off = only
  /// the host shows the code).
  bool playersShareQr;
  int roundMinutes;
  int overtimeMinutes; // counted down after the round clock hits zero
  final List<Player> players;
  final List<Round> rounds;
  bool finished;
  PrizeConfig prizes;

  /// Round robin: the full schedule, fixed when the event starts.
  List<List<List<String?>>>? rrSchedule;

  /// Round timer: when running, the wall-clock end. When paused, the
  /// remaining milliseconds.
  int? timerEndMs;
  int? timerPausedMs;

  /// Online: the 6-character code players type to join, and who may join
  /// ('open' | 'approval' | 'closedOnStart').
  String? joinCode;
  String joinMode;

  /// Swiss rounds follow the head count (recommended table) until the start,
  /// so a tournament opened before anyone joined still gets the right number.
  /// Off once the host picks a number by hand.
  bool autoRounds;

  /// Online: the host sent the final standings and prizes to the players.
  bool resultsPublished;

  /// Online, host side: the last join/drop status applied per player uid, so
  /// an entry is applied once even across app restarts (and manual fixes stick).
  final Map<String, String> entrySeen;

  Tournament({
    String? id,
    required this.name,
    DateTime? created,
    this.format = TFormat.swiss,
    this.swissRounds = 3,
    this.topCut = 0,
    this.swissBestOf = 3,
    this.topBestOf = 3,
    this.thirdPlace = false,
    this.omwFloor = 0.33,
    this.winPoints = 3,
    this.drawPoints = 1,
    List<String>? tiebreakers,
    this.playersShareQr = true,
    this.roundMinutes = 45,
    this.overtimeMinutes = 5,
    List<Player>? players,
    List<Round>? rounds,
    this.finished = false,
    PrizeConfig? prizes,
    this.rrSchedule,
    this.timerEndMs,
    this.timerPausedMs,
    this.joinCode,
    this.joinMode = 'open',
    this.autoRounds = false,
    this.resultsPublished = false,
    Map<String, String>? entrySeen,
  }) : id = id ?? newId(),
       created = created ?? DateTime.now(),
       players = players ?? [],
       rounds = rounds ?? [],
       prizes = prizes ?? PrizeConfig(),
       tiebreakers = tiebreakers ?? [...defaultTiebreakers],
       entrySeen = entrySeen ?? {};

  Player? player(String? id) {
    if (id == null) return null;
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  String nameOf(String? id) => id == null ? 'BYE' : (player(id)?.name ?? '?');

  List<Round> get swissRoundsList => rounds.where((r) => r.stage == Stage.swiss).toList();
  List<Round> get topRoundsList => rounds.where((r) => r.stage == Stage.top).toList();
  Round? get currentRound => rounds.isEmpty ? null : rounds.last;
  bool get started => rounds.isNotEmpty;
  List<Player> get activePlayers => players.where((p) => !p.dropped).toList();

  int get plannedSwissRounds => switch (format) {
    TFormat.roundRobin => rrSchedule?.length ?? rrRoundCount(players.length),
    TFormat.elimination => 0,
    TFormat.swiss => swissRounds,
  };

  bool get swissDone =>
      swissRoundsList.length >= plannedSwissRounds && (swissRoundsList.isEmpty || swissRoundsList.last.complete);

  /// Players can still be added: before the start, or (Swiss only) as late
  /// entries while at least one more Swiss round will be paired. After that a
  /// newcomer would never play but could still change the top cut.
  bool get acceptsNewPlayers {
    if (finished || topRoundsList.any((r) => r.published)) return false;
    // Round robin: the schedule is fixed when the event starts (even as a draft).
    if (format != TFormat.swiss) return !started;
    if (!underway) return true;
    return format == TFormat.swiss && swissRoundsList.where((r) => r.published).length < plannedSwissRounds;
  }

  /// At least one round has been sent to the players (a draft doesn't count).
  bool get underway => rounds.any((r) => r.published);

  /// Adds a player; after the start they are a late entry and the Swiss rounds
  /// already sent out are recorded as missed (a draft gets re-paired with them).
  void addPlayer(Player p) {
    p.missed = swissRoundsList.where((r) => r.published).length;
    players.add(p);
  }

  /// The earliest round with a missing result (a result of an older round can
  /// be cleared after later rounds were paired). Null when all are reported.
  Round? get firstIncompleteRound {
    for (final r in rounds) {
      if (!r.complete) return r;
    }
    return null;
  }

  int bestOfFor(Stage s) => s == Stage.swiss ? swissBestOf : topBestOf;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'created': created.millisecondsSinceEpoch,
    'format': format.index,
    'swissRounds': swissRounds,
    'topCut': topCut,
    'swissBo': swissBestOf,
    'topBo': topBestOf,
    'third': thirdPlace,
    'omwFloor': omwFloor,
    if (winPoints != 3) 'winPts': winPoints,
    if (drawPoints != 1) 'drawPts': drawPoints,
    if (tiebreakers.join(',') != defaultTiebreakers.join(',')) 'tb': tiebreakers,
    if (!playersShareQr) 'shareQr': false,
    'minutes': roundMinutes,
    'ot': overtimeMinutes,
    'players': players.map((p) => p.toJson()).toList(),
    'rounds': rounds.map((r) => r.toJson()).toList(),
    'finished': finished,
    'prizes': prizes.toJson(),
    if (rrSchedule != null) 'rr': rrSchedule,
    if (timerEndMs != null) 'tEnd': timerEndMs,
    if (timerPausedMs != null) 'tPaused': timerPausedMs,
    if (joinCode != null) 'code': joinCode,
    if (joinMode != 'open') 'join': joinMode,
    if (autoRounds) 'autoR': true,
    if (resultsPublished) 'resPub': true,
    if (entrySeen.isNotEmpty) 'seen': entrySeen,
  };

  factory Tournament.fromJson(Map<String, dynamic> j) => Tournament(
    id: j['id'] as String,
    name: j['name'] as String,
    created: DateTime.fromMillisecondsSinceEpoch(j['created'] as int),
    format: TFormat.values[(j['format'] as int? ?? 0).clamp(0, TFormat.values.length - 1)],
    swissRounds: j['swissRounds'] as int? ?? 3,
    topCut: j['topCut'] as int? ?? 0,
    swissBestOf: j['swissBo'] as int? ?? 1,
    topBestOf: j['topBo'] as int? ?? 3,
    thirdPlace: j['third'] as bool? ?? false,
    omwFloor: (j['omwFloor'] as num?)?.toDouble() ?? 0.33,
    winPoints: j['winPts'] as int? ?? 3,
    drawPoints: j['drawPts'] as int? ?? 1,
    tiebreakers: (j['tb'] as List?)?.map((e) => e as String).where(allTiebreakers.contains).toList(),
    playersShareQr: j['shareQr'] as bool? ?? true,
    roundMinutes: j['minutes'] as int? ?? 45,
    overtimeMinutes: j['ot'] as int? ?? 5,
    players: (j['players'] as List).map((e) => Player.fromJson(e as Map<String, dynamic>)).toList(),
    rounds: (j['rounds'] as List).map((e) => Round.fromJson(e as Map<String, dynamic>)).toList(),
    finished: j['finished'] as bool? ?? false,
    prizes: j['prizes'] == null ? null : PrizeConfig.fromJson(j['prizes'] as Map<String, dynamic>),
    rrSchedule: (j['rr'] as List?)
        ?.map((r) => (r as List).map((p) => (p as List).map((x) => x as String?).toList()).toList())
        .toList(),
    timerEndMs: j['tEnd'] as int?,
    timerPausedMs: j['tPaused'] as int?,
    joinCode: j['code'] as String?,
    joinMode: j['join'] as String? ?? 'open',
    autoRounds: j['autoR'] as bool? ?? false,
    resultsPublished: j['resPub'] as bool? ?? false,
    entrySeen: (j['seen'] as Map?)?.map((k, v) => MapEntry(k as String, v as String)),
  );
}

/// Rounds in a round robin for [n] players (odd counts get a bye each round).
int rrRoundCount(int n) => n < 2 ? 0 : (n.isOdd ? n : n - 1);

/// Recommended Swiss rounds by attendance (the common Bandai / TCG table).
int recommendedSwissRounds(int players) {
  if (players <= 2) return 1;
  if (players <= 8) return 3;
  if (players <= 16) return 4;
  if (players <= 32) return 5;
  if (players <= 64) return 6;
  if (players <= 128) return 7;
  if (players <= 226) return 8;
  if (players <= 409) return 9;
  return 10;
}

/// Recommended top cut by attendance.
int recommendedTopCut(int players) {
  if (players < 8) return 0;
  if (players <= 12) return 4;
  if (players <= 64) return 8;
  if (players <= 128) return 16;
  return 32;
}
