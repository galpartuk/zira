// Gal's notes after the 2026-11-30 tournament: win % in the standings, the
// host sets the clock by hand, when each round went out, scanning the QR.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zira/engine/models.dart';
import 'package:zira/engine/standings.dart';
import 'package:zira/l10n.dart';
import 'package:zira/screens/tabs/rounds_tab.dart';
import 'package:zira/screens/tabs/standings_tab.dart';
import 'package:zira/state/app_state.dart';
import 'package:zira/state/join_link.dart';
import 'package:zira/widgets/round_timer.dart';

import 'aviv_ui_test.dart' show host;

Tournament four() => Tournament(
  name: 'T',
  players: [for (var i = 0; i < 4; i++) Player(id: 'p$i', name: 'P$i')],
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Lang.instance.code = 'en';
  });

  test('scanned QR: a join link or a bare code; anything else is not ours', () {
    expect(joinCodeFromText('https://duel-network.web.app/join/abc234'), 'ABC234');
    expect(joinCodeFromText(' ABC234 '), 'ABC234');
    expect(joinCodeFromText('https://example.com/menu'), isNull);
    expect(joinCodeFromText('hello'), isNull);
  });

  test('Win column = share of games won: 2-0 every match is 100%, 2-1 is 67%', () {
    final app = AppState();
    final t = four();
    app.tournaments.add(t);
    app.start(t);
    final ms = t.currentRound!.matches;
    ms[0].result = const MatchResult(Outcome.p1, 2, 0);
    ms[1].result = const MatchResult(Outcome.p1, 2, 1);
    final st = {for (final s in computeStandings(t)) s.player.id: s};
    expect(st[ms[0].p1]!.gameRate, 1.0);
    expect(st[ms[0].p2]!.gameRate, 0.0);
    expect(st[ms[1].p1]!.gameRate, closeTo(2 / 3, 1e-9));
    expect(st[ms[1].p2]!.gameRate, closeTo(1 / 3, 1e-9));
    expect(st[ms[0].p2]!.gwp, greaterThan(0), reason: 'the GW% tiebreaker keeps its floor');
  });

  test('a round remembers when it went out: at once offline, on "send" online', () {
    final local = AppState();
    final t = four();
    local.tournaments.add(t);
    final before = DateTime.now().millisecondsSinceEpoch;
    local.start(t);
    expect(t.currentRound!.sentMs, greaterThanOrEqualTo(before));
    expect(Round.fromJson(t.currentRound!.toJson()).sentMs, t.currentRound!.sentMs);

    final online = AppState(draftRounds: true);
    final o = four();
    online.tournaments.add(o);
    online.start(o);
    expect(o.currentRound!.sentMs, isNull, reason: 'a draft has not been sent');
    online.publish(o);
    expect(o.currentRound!.sentMs, isNotNull);
  });

  test('setting the clock by hand: stopped waits there, running runs from there', () {
    final app = AppState();
    final t = four();
    app.setTimerRemaining(t, 12 * 60000);
    expect(t.timerPausedMs, 12 * 60000);
    app.startTimer(t);
    app.setTimerRemaining(t, 5 * 60000);
    final left = t.timerEndMs! - DateTime.now().millisecondsSinceEpoch;
    expect(left, closeTo(5 * 60000, 1000));
  });

  testWidgets('standings show the win % column', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final app = AppState();
    final t = four();
    app.tournaments.add(t);
    app.start(t);
    final m = t.currentRound!.matches.first;
    m.result = const MatchResult(Outcome.p1, 2, 1);
    await tester.pumpWidget(host(app, () => Scaffold(body: StandingsTab(t: t))));
    expect(find.text(S.t.colWin), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(ValueKey('win-${m.p1}'))).data, '67%');
    expect(tester.widget<Text>(find.byKey(ValueKey('win-${m.p2}'))).data, '33%');
  });

  testWidgets('host taps the time, types 7:30, and the clock shows it', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final app = AppState();
    final t = four();
    app.tournaments.add(t);
    await tester.pumpWidget(host(app, () => Scaffold(body: RoundTimer(t: t))));
    await tester.tap(find.byKey(const ValueKey('clock-digits')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('clock-min')), '7');
    await tester.enterText(find.byKey(const ValueKey('clock-sec')), '30');
    await tester.tap(find.byKey(const ValueKey('clock-save')));
    await tester.pumpAndSettle();
    expect(t.timerPausedMs, (7 * 60 + 30) * 1000);
    expect(find.text('7:30'), findsOneWidget);
  });

  testWidgets('the host sees when the round was sent', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final app = AppState();
    final t = four()..joinCode = 'ABC234';
    app.tournaments.add(t);
    app.start(t);
    t.currentRound!.sentMs = DateTime.now().copyWith(hour: 14, minute: 5).millisecondsSinceEpoch;
    await tester.pumpWidget(host(app, () => Scaffold(body: RoundsTab(t: t))));
    await tester.pump();
    expect(find.text(S.t.sentAt('14:05')), findsOneWidget);
  });
}
