// Gal's notes after the 2026-12-07 tournament: players on the same points
// shared their places' packs (the table alone paid them unequally), the host
// needs to move prizes by hand, and typing a new round time over the old one
// appended to it ("45" + "20" = "4520").
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zira/engine/models.dart';
import 'package:zira/engine/prizes.dart';
import 'package:zira/l10n.dart';
import 'package:zira/screens/tabs/prizes_tab.dart';
import 'package:zira/state/app_state.dart';
import 'package:zira/widgets/round_timer.dart';

import 'aviv_ui_test.dart' show host;

/// Four players, one round played: two winners on 3 points, two on 0.
/// 4 packs over a 70/30 table: 3 + 1 by place, 2 + 2 by points.
(AppState, Tournament) twoWinners() {
  final app = AppState();
  final t = Tournament(
    name: 'T',
    swissRounds: 1,
    players: [for (var i = 0; i < 4; i++) Player(id: 'p$i', name: 'P$i')],
    prizes: PrizeConfig(entryFee: 1, percents: [70, 30]),
  );
  app.tournaments.add(t);
  app.start(t);
  for (final m in t.currentRound!.matches) {
    m.result = const MatchResult(Outcome.p1, 2, 0);
  }
  app.advance(t);
  return (app, t);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Lang.instance.code = 'en';
  });

  test('a tournament pays equal points equally once the host turns it on', () {
    final (_, t) = twoWinners();
    expect(t.finished, isTrue);
    expect(tournamentPrizes(t).lines.map((l) => l.amount).toList(), [3, 1]);
    t.prizes.byPoints = true;
    expect(tournamentPrizes(t).lines.map((l) => l.amount).toList(), [2, 2]);
  });

  testWidgets('prize tab: same-points switch, then a hand adjustment that must balance', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final (app, t) = twoWinners();
    await tester.pumpWidget(host(app, () => Scaffold(body: PrizesTab(t: t))));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('prize-by-points')));
    await tester.pump();
    expect(t.prizes.byPoints, isTrue);
    expect(find.text(S.t.amount('packs', 2)), findsNWidgets(2));

    await tester.tap(find.byKey(const ValueKey('prize-adjust')));
    await tester.pump();
    final first = tournamentPrizes(t).lines.first.playerId!;
    final last = t.players.map((p) => p.id).firstWhere((id) => !tournamentPrizes(t).lines.any((l) => l.playerId == id));

    // One pack from the leader to a player outside the table: off balance in between.
    await tester.tap(find.byKey(ValueKey('adj-minus-$first')));
    await tester.pump();
    expect(find.text(S.t.adjustLeft(S.t.amount('packs', 1))), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('adj-plus-$last')));
    await tester.pump();
    expect(find.text(S.t.adjustBalanced(S.t.amount('packs', 4))), findsOneWidget);
    expect(t.prizes.manual, {first: 1, last: 1});
    expect(PrizeConfig.fromJson(t.prizes.toJson()).manual, {first: 1, last: 1});

    await tester.tap(find.byKey(const ValueKey('prize-reset')));
    await tester.pump();
    expect(t.prizes.manual, isEmpty);
  });

  testWidgets('set clock: the old time is selected, so typing 20 gives 20:00', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final app = AppState();
    final t = Tournament(name: 'T');
    app.tournaments.add(t);
    await tester.pumpWidget(host(app, () => Scaffold(body: RoundTimer(t: t))));
    await tester.tap(find.byKey(const ValueKey('clock-digits')));
    await tester.pumpAndSettle();

    final min = tester.widget<TextField>(find.byKey(const ValueKey('clock-min'))).controller!;
    expect(min.text, '45');
    expect(min.selection, const TextSelection(baseOffset: 0, extentOffset: 2), reason: 'typing replaces');

    // A keyboard types into the selection: the old value goes.
    await tester.enterText(find.byKey(const ValueKey('clock-min')), '4520');
    await tester.pump();
    expect(find.text(S.t.clockInvalid(kMaxClockMinutes)), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('clock-save'))).onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('clock-quick-20')));
    await tester.pump();
    expect(find.text(S.t.clockWillShow('20:00')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('clock-save')));
    await tester.pumpAndSettle();
    expect(t.timerPausedMs, 20 * 60000);
  });
}
