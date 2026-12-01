import 'models.dart';

/// Default match points as in the Bandai rules: win 3, draw 1, loss / double
/// loss 0. A tournament can change win / draw ([Tournament.winPoints]).
const int kWinPts = 3;
const int kDrawPts = 1;

class Standing {
  final Player player;
  int points = 0;
  int wins = 0;
  int losses = 0;
  int draws = 0;
  int byes = 0;
  int played = 0; // includes byes
  int gamesWon = 0;
  int gamesPlayed = 0;
  final List<String> opponents = []; // byes excluded
  double mwp = 0; // own match-win %, floored
  double gameRate = 0; // own game-win %, as is (the table's Win column): 2-0 every match = 100%
  double omw = 0; // opponents' match-win %
  double oomw = 0; // opponents' opponents' match-win %
  double gwp = 0; // own game-win %, floored
  double ogw = 0; // opponents' game-win %
  int rank = 0;

  Standing(this.player);

  String get record => draws > 0 ? '$wins-$losses-$draws' : '$wins-$losses';
}

/// Standings after the Swiss / round-robin stage (top cut does not change
/// points). Only reported matches count.
///
/// Tiebreakers: points → [Tournament.tiebreakers] (default OMW% → OOMW%, the
/// order Bandai uses for the Digimon Card Game) → random (fixed per player).
/// A late entry's missed rounds count as losses or wins when the host chose so
/// ([Player.missedAs]); they have no opponent, so they only move MW%.
///
/// [beforeRound] (an index into [Tournament.rounds]) gives the standings as
/// they were when that round was paired — what a match card should show.
List<Standing> computeStandings(Tournament t, {int? beforeRound}) {
  final map = {for (final p in t.players) p.id: Standing(p)};
  final winPts = t.winPoints, drawPts = t.drawPoints;

  final rounds = beforeRound == null ? t.rounds : t.rounds.take(beforeRound);
  for (final r in rounds) {
    if (r.stage != Stage.swiss) continue;
    for (final m in r.matches) {
      if (m.isBye) {
        final s = map[m.p1];
        if (s == null) continue;
        s
          ..points += winPts
          ..wins += 1
          ..byes += 1
          ..played += 1;
        continue;
      }
      final res = m.result;
      if (res == null) continue;
      final a = map[m.p1], b = map[m.p2];
      if (a == null || b == null) continue;
      a.played++;
      b.played++;
      a.opponents.add(b.player.id);
      b.opponents.add(a.player.id);
      a.gamesWon += res.g1;
      b.gamesWon += res.g2;
      final games = res.g1 + res.g2;
      a.gamesPlayed += games;
      b.gamesPlayed += games;
      switch (res.outcome) {
        case Outcome.p1:
          a.points += winPts;
          a.wins++;
          b.losses++;
        case Outcome.p2:
          b.points += winPts;
          b.wins++;
          a.losses++;
        case Outcome.draw:
          a.points += drawPts;
          b.points += drawPts;
          a.draws++;
          b.draws++;
        case Outcome.doubleLoss:
          a.losses++;
          b.losses++;
      }
    }
  }

  // Missed rounds of a late entry (only up to the rounds being counted).
  final counted = rounds.where((r) => r.stage == Stage.swiss).length;
  for (final s in map.values) {
    final p = s.player;
    if (p.missedAs == LateAs.none || p.missed == 0) continue;
    final n = p.missed < counted ? p.missed : counted;
    s.played += n;
    if (p.missedAs == LateAs.win) {
      s.wins += n;
      s.points += n * winPts;
    } else {
      s.losses += n;
    }
  }

  final floor = t.omwFloor;
  for (final s in map.values) {
    final raw = s.played == 0 || winPts == 0 ? 0.0 : s.points / (winPts * s.played);
    s.mwp = raw < floor ? floor : (raw > 1 ? 1 : raw);
    final g = s.gamesPlayed == 0 ? 0.0 : s.gamesWon / s.gamesPlayed;
    s.gameRate = g;
    s.gwp = g < floor ? floor : g;
  }
  for (final s in map.values) {
    s.omw = s.opponents.isEmpty ? 0 : s.opponents.map((o) => map[o]!.mwp).reduce((x, y) => x + y) / s.opponents.length;
  }
  for (final s in map.values) {
    s.oomw = s.opponents.isEmpty ? 0 : s.opponents.map((o) => map[o]!.omw).reduce((x, y) => x + y) / s.opponents.length;
    s.ogw = s.opponents.isEmpty ? 0 : s.opponents.map((o) => map[o]!.gwp).reduce((x, y) => x + y) / s.opponents.length;
  }

  final tb = t.tiebreakers;
  final list = map.values.toList()..sort((a, b) => compareStandings(a, b, tb));
  for (var i = 0; i < list.length; i++) {
    list[i].rank = i + 1;
  }
  return list;
}

int _cmpPct(double a, double b) {
  // Round so equal fractions computed by different paths compare equal.
  final x = (a * 1e9).round(), y = (b * 1e9).round();
  return y.compareTo(x);
}

double tiebreakerValue(Standing s, String tb) => switch (tb) {
  'omw' => s.omw,
  'oomw' => s.oomw,
  'gwp' => s.gwp,
  'ogw' => s.ogw,
  _ => 0,
};

int compareStandings(Standing a, Standing b, [List<String> tiebreakers = defaultTiebreakers]) {
  if (a.points != b.points) return b.points.compareTo(a.points);
  for (final tb in tiebreakers) {
    final c = _cmpPct(tiebreakerValue(a, tb), tiebreakerValue(b, tb));
    if (c != 0) return c;
  }
  return a.player.tieRand.compareTo(b.player.tieRand);
}

String pct(double v) => '${(v * 100).toStringAsFixed(1)}%';
