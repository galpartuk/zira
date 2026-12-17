// Both players agreed (or a single claim against a guest): until the host's
// phone records the result, the player must see that it is agreed — not a
// fresh "Report result" button or a "time is up, report now" strip.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zira/engine/models.dart';
import 'package:zira/engine/online.dart';
import 'package:zira/l10n.dart';
import 'package:zira/widgets/my_match_card.dart';
import 'package:zira/widgets/time_notice.dart';

Tournament live({bool guest = false}) {
  final t = Tournament(
    id: 't1',
    name: 'T',
    players: [
      Player(id: 'p0', name: 'Alex', uid: 'alex'),
      Player(id: 'p1', name: 'Sam', uid: guest ? null : 'sam'),
    ],
  );
  t.rounds.add(
    Round(
      number: 1,
      stage: Stage.swiss,
      matches: [Match(id: 'm1', table: 1, p1: 'p0', p2: 'p1')],
    ),
  );
  return t;
}

void main() {
  setUp(() => Lang.instance.code = 'en');

  testWidgets('agreed result: no Report button, shows the agreed score', (tester) async {
    final t = live();
    final r = MatchResult(Outcome.p2, 1, 2);
    final state = resolveClaims(t, t.rounds.first.matches.first, [
      Claim(matchId: 'm1', uid: 'alex', result: r, atMs: 1),
      Claim(matchId: 'm1', uid: 'sam', result: r, atMs: 2),
    ]);
    expect(state, isA<Confirmed>());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MyMatchCard(t: t, uid: 'alex', state: state, onReport: (_) async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(S.t.reportResult), findsNothing);
    expect(find.text(S.t.agreedResult(myResultText(r, true))), findsOneWidget);
  });

  test('agreed result: no "time is up" notice', () {
    final t = live()..timerEndMs = DateTime.now().millisecondsSinceEpoch - 60000;
    final r = MatchResult(Outcome.p1, 2, 0);
    expect(TimeNotice.phaseFor(t, 'alex', Confirmed(r)), isNull);
  });

  testWidgets('against a guest: my report counts, I can still change it', (tester) async {
    final t = live(guest: true);
    final r = MatchResult(Outcome.p1, 2, 1);
    final state = resolveClaims(t, t.rounds.first.matches.first, [
      Claim(matchId: 'm1', uid: 'alex', result: r, atMs: 1),
    ]);
    expect(state, isA<Confirmed>());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MyMatchCard(t: t, uid: 'alex', state: state, onReport: (_) async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(S.t.agreedResult(myResultText(r, true))), findsNothing);
    expect(find.text(S.t.change), findsOneWidget);
  });

  testWidgets('offline: a report that never reaches the server frees the buttons', (tester) async {
    sendWait = const Duration(seconds: 2);
    final t = live();
    final never = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MyMatchCard(t: t, uid: 'alex', state: const NoClaims(), onReport: (_) => never.future),
        ),
      ),
    );
    await tester.tap(find.text(S.t.reportResult));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2-0').first);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(S.t.savedOffline), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  test('a result shown before the host records it says so', () {
    final t = live();
    final m = t.rounds.first.matches.first
      ..result = MatchResult(Outcome.p1, 2, 0)
      ..by = agreedBy;
    expect(provenanceText(t, m, viewerUid: 'alex'), S.t.awaitingHost);
  });
}
