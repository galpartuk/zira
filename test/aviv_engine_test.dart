// Aviv's list (2026-11-26): elimination, custom points / tiebreakers, late entries.
import 'package:flutter_test/flutter_test.dart';
import 'package:zira/engine/models.dart';
import 'package:zira/engine/pairing.dart';
import 'package:zira/engine/standings.dart';

Tournament _t(int n, {TFormat format = TFormat.swiss}) => Tournament(
  name: 'T',
  format: format,
  players: [for (var i = 0; i < n; i++) Player(id: 'p$i', name: 'P$i', tieRand: i)],
);

void _win(Match m) => m.result = const MatchResult(Outcome.p1, 2, 0);

void main() {
  group("late entry and the bye", lateBye);
  group('elimination', () {
    test('5 players: bracket of 8, the 3 best seeds get a bye', () {
      final t = _t(5, format: TFormat.elimination);
      expect(t.plannedSwissRounds, 0);
      expect(effectiveTopCut(t), 8);
      final r = firstTopRound(t);
      expect(r.stage, Stage.top);
      expect(r.matches.length, 4);
      expect(r.matches.where((m) => m.isBye).length, 3);
      final ids = r.matches.expand((m) => [m.p1, if (m.p2 != null) m.p2!]).toSet();
      expect(ids.length, 5);
    });

    test('plays through to a champion, byes advance', () {
      final t = _t(5, format: TFormat.elimination)..thirdPlace = true;
      t.rounds.add(firstTopRound(t));
      expect(t.swissDone, isTrue);
      while (!topCutFinished(t)) {
        for (final m in t.currentRound!.matches) {
          if (!m.isBye) _win(m);
        }
        final n = nextTopRound(t);
        if (n == null) break;
        t.rounds.add(n);
      }
      expect(topCutFinished(t), isTrue);
      final places = finalPlacements(t);
      expect(places.length, 5);
      expect(places.map((p) => p.playerId).toSet().length, 5);
    });

    test('3 players with a 3rd-place match: no crash on the bye', () {
      final t = _t(3, format: TFormat.elimination)..thirdPlace = true;
      t.rounds.add(firstTopRound(t));
      for (final m in t.currentRound!.matches) {
        if (!m.isBye) _win(m);
      }
      final f = nextTopRound(t)!;
      expect(f.matches.where((m) => m.thirdPlace), isEmpty);
      expect(f.matches.length, 1);
    });

    test('no late entries once it started', () {
      final t = _t(4, format: TFormat.elimination);
      t.rounds.add(firstTopRound(t));
      expect(t.acceptsNewPlayers, isFalse);
    });
  });

  group('points and tiebreakers', () {
    test('win / draw points follow the settings', () {
      final t = _t(4)
        ..winPoints = 2
        ..drawPoints = 0;
      t.rounds.add(
        Round(
          number: 1,
          stage: Stage.swiss,
          matches: [
            Match(table: 1, p1: 'p0', p2: 'p1', result: const MatchResult(Outcome.p1, 2, 1)),
            Match(table: 2, p1: 'p2', p2: 'p3', result: const MatchResult(Outcome.draw, 1, 1)),
          ],
        ),
      );
      final s = {for (final x in computeStandings(t)) x.player.id: x};
      expect(s['p0']!.points, 2);
      expect(s['p2']!.points, 0);
      expect(s['p0']!.mwp, 1.0);
    });

    test('game-win % first decides between equal players', () {
      final t = _t(4)..tiebreakers = ['gwp'];
      t.rounds.add(
        Round(
          number: 1,
          stage: Stage.swiss,
          matches: [
            Match(table: 1, p1: 'p0', p2: 'p1', result: const MatchResult(Outcome.p1, 2, 1)),
            Match(table: 2, p1: 'p2', p2: 'p3', result: const MatchResult(Outcome.p1, 2, 0)),
          ],
        ),
      );
      final top = computeStandings(t).first;
      expect(top.player.id, 'p2'); // 2-0 beats 2-1
    });

    test('settings survive JSON, defaults stay out of it', () {
      final d = _t(2).toJson();
      expect(d.containsKey('winPts'), isFalse);
      expect(d.containsKey('tb'), isFalse);
      expect(d.containsKey('shareQr'), isFalse);
      final t = _t(2)
        ..winPoints = 5
        ..drawPoints = 2
        ..tiebreakers = ['gwp', 'omw']
        ..playersShareQr = false
        ..format = TFormat.elimination;
      final back = Tournament.fromJson(t.toJson());
      expect(back.winPoints, 5);
      expect(back.drawPoints, 2);
      expect(back.tiebreakers, ['gwp', 'omw']);
      expect(back.playersShareQr, isFalse);
      expect(back.format, TFormat.elimination);
    });
  });

  group('late entry', () {
    Tournament after1() {
      final t = _t(4);
      t.rounds.add(
        Round(
          number: 1,
          stage: Stage.swiss,
          matches: [
            Match(table: 1, p1: 'p0', p2: 'p1', result: const MatchResult(Outcome.p1, 2, 0)),
            Match(table: 2, p1: 'p2', p2: 'p3', result: const MatchResult(Outcome.p1, 2, 0)),
          ],
        ),
      );
      return t;
    }

    test('default: 0 points and no record (as before)', () {
      final t = after1()..players.add(Player(id: 'late', name: 'Late', missed: 1));
      final s = computeStandings(t).firstWhere((x) => x.player.id == 'late');
      expect(s.points, 0);
      expect(s.record, '0-0');
    });

    test('missed rounds as losses', () {
      final t = after1()..players.add(Player(id: 'late', name: 'Late', missed: 1, missedAs: LateAs.loss));
      final s = computeStandings(t).firstWhere((x) => x.player.id == 'late');
      expect(s.points, 0);
      expect(s.record, '0-1');
    });

    test('missed rounds as wins', () {
      final t = after1()..players.add(Player(id: 'late', name: 'Late', missed: 1, missedAs: LateAs.win));
      final s = computeStandings(t).firstWhere((x) => x.player.id == 'late');
      expect(s.points, 3);
      expect(s.record, '1-0');
    });

    test('player JSON keeps the late record and the call', () {
      final p = Player(id: 'x', name: 'X', missed: 2, missedAs: LateAs.win, call: 'deck');
      final back = Player.fromJson(p.toJson());
      expect(back.missed, 2);
      expect(back.missedAs, LateAs.win);
      expect(back.call, 'deck');
      expect(Player(id: 'y', name: 'Y').toJson().keys, isNot(contains('missed')));
    });
  });
}

void lateBye() {
  test('late entry against the bye: the bye becomes a match, that round is not missed', () {
    final t = Tournament(
      name: 'T',
      players: [for (var i = 0; i < 3; i++) Player(id: 'p$i', name: 'P$i', tieRand: i)],
    );
    t.rounds.add(pairSwissRound(t));
    final bye = openBye(t)!;
    final late = Player(id: 'late', name: 'Late');
    t.addPlayer(late);
    expect(late.missed, 1);
    expect(pairAgainstBye(t, late), isTrue);
    expect(late.missed, 0);
    expect(bye.p2, 'late');
    expect(openBye(t), isNull);
    expect(t.currentRound!.complete, isFalse);
  });

  test('a draft round is re-paired, not missed', () {
    final t = Tournament(
      name: 'T',
      players: [
        Player(id: 'a', name: 'A'),
        Player(id: 'b', name: 'B'),
      ],
    );
    t.rounds.add(pairSwissRound(t)..published = false);
    final late = Player(id: 'late', name: 'Late');
    t.addPlayer(late);
    expect(late.missed, 0);
  });
}
