import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:zira/cloud/auth_service.dart';
import 'package:zira/cloud/claims.dart';
import 'package:zira/cloud/tournament_repo.dart';
import 'package:zira/engine/models.dart';
import 'package:zira/engine/online.dart';
import 'package:zira/l10n.dart';
import 'package:zira/screens/tournament_screen.dart';
import 'package:zira/state/app_state.dart';
import 'package:zira/state/host_sync.dart';
import 'package:zira/theme.dart';
import 'package:zira/widgets/round_timer.dart';

import 'l10n_test.dart' show loadHeebo;

Future<(FakeFirebaseFirestore, AppState, HostSync, Tournament)> pumpHost(
  WidgetTester tester,
  String lang, {
  bool signedIn = false,
}) async {
  Lang.instance.code = lang;
  await tester.binding.setSurfaceSize(const Size(400, 860));
  final db = FakeFirebaseFirestore();
  final app = AppState(store: CloudStore(db, 'host'), draftRounds: true);
  await app.load();
  final t = Tournament(
    id: 't1',
    name: 'Friday',
    joinCode: 'ABC234',
    players: [
      Player(id: 'a', name: 'Alice', uid: 'alice', tieRand: 1),
      Player(id: 'b', name: 'Bob', uid: 'bob', tieRand: 2),
      Player(id: 'c', name: 'Carmel', uid: 'carmel', tieRand: 3),
      Player(id: 'd', name: 'Dana', uid: 'dana', tieRand: 4),
    ],
  );
  app.add(t);
  final sync = HostSync(db, app, 'host');
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: app),
        ChangeNotifierProvider<HostSync?>.value(value: sync),
        if (signedIn) ...[
          ChangeNotifierProvider<AuthService?>.value(
            value: AuthService(MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'host')), db),
          ),
          Provider<FirebaseFirestore?>.value(value: db),
        ],
      ],
      child: MaterialApp(
        theme: buildTheme(),
        home: const TournamentScreen(id: 't1'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (db, app, sync, t);
}

void main() {
  setUpAll(loadHeebo);

  testWidgets('draft round: send to players, then claims show as waiting', (tester) async {
    final (db, app, sync, t) = await pumpHost(tester, 'en');
    expect(find.text('ABC234'), findsOneWidget);
    app.start(t);
    await tester.pumpAndSettle();
    expect(find.text('Send to players'), findsWidgets);
    expect(find.byType(RoundTimer), findsNothing);

    await tester.tap(find.text('Send to players').first);
    await tester.pumpAndSettle();
    expect(t.currentRound!.published, isTrue);
    expect(find.byType(RoundTimer), findsOneWidget);

    final m = t.currentRound!.matches.first;
    final uid = t.player(m.p1)!.uid!;
    await writeClaim(db, 't1', Claim(matchId: m.id, uid: uid, result: const MatchResult(Outcome.p1, 2, 0), atMs: 1));
    await tester.pumpAndSettle();
    // The host sees what was reported and by whom, before the opponent confirms.
    expect(find.text(S.t.pendingReport(t.nameOf(m.p1), t.nameOf(m.p2))), findsOneWidget);
    expect(m.result, isNull);
    sync.dispose();
  });

  testWidgets('Hebrew host screen has no overflow', (tester) async {
    final (_, app, sync, t) = await pumpHost(tester, 'he');
    app.start(t);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    sync.dispose();
    Lang.instance.code = 'en';
  });

  testWidgets('host who plays: tapping their own match sends a player report, not a final result', (tester) async {
    final (db, app, sync, t) = await pumpHost(tester, 'en');
    // The host plays too, as 'Alice' would: give the host's uid to a player.
    final hostPlayer = Player(id: 'h', name: 'Host', uid: 'host', tieRand: 9);
    t.players
      ..removeWhere((p) => p.id == 'd')
      ..add(hostPlayer);
    app.start(t);
    app.publish(t);
    await tester.pumpAndSettle();
    final mine = t.currentRound!.matches.firstWhere((m) => m.involves('h'));
    await tester.tap(find.text('Rounds'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Host').last); // the match in the round list
    await tester.pumpAndSettle();
    await tester.tap(find.text('2-0'));
    await tester.pumpAndSettle();
    expect(mine.result, isNull, reason: 'the opponent still has to confirm');
    final claims = await db.collection('tournaments/t1/claims').get();
    expect(claims.docs.map((d) => d.id), contains('${mine.id}_host'));
    sync.dispose();
  });

  testWidgets('only unconfirmed reports left: the host can accept them and move on', (tester) async {
    final (db, app, sync, t) = await pumpHost(tester, 'en');
    app.start(t);
    app.publish(t);
    await tester.pumpAndSettle();
    for (final m in t.currentRound!.matches) {
      await writeClaim(
        db,
        't1',
        Claim(matchId: m.id, uid: t.player(m.p1)!.uid!, result: const MatchResult(Outcome.p1, 2, 0), atMs: 1),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('Continue · accept 2 reports'), findsOneWidget);
    await tester.tap(find.text('Continue · accept 2 reports'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    expect(t.rounds.length, 2); // round 2 drafted
    expect(t.rounds.first.matches.every((m) => m.by!.startsWith('p:')), isTrue);
    sync.dispose();
  });

  testWidgets('finished: Send results to players', (tester) async {
    final (db, app, sync, t) = await pumpHost(tester, 'en');
    app.start(t);
    app.publish(t);
    for (final m in t.currentRound!.matches) {
      app.setResult(t, m, const MatchResult(Outcome.p1, 2, 0));
    }
    t.finished = true;
    app.changed();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send results to players'));
    await tester.pumpAndSettle();
    expect(t.resultsPublished, isTrue);
    expect((await db.doc('tournaments/t1').get()).data()!['data']['resPub'], isTrue);
    sync.dispose();
  });

  test('back one round drops the current round even with results', () async {
    final app = AppState();
    final t = Tournament(
      name: 'T',
      players: [for (var i = 0; i < 4; i++) Player(id: 'p$i', name: 'P$i', tieRand: i)],
    );
    app.add(t);
    app.start(t);
    for (final m in t.currentRound!.matches) {
      app.setResult(t, m, const MatchResult(Outcome.p1, 2, 0));
    }
    app.advance(t);
    app.setResult(t, t.currentRound!.matches.first, const MatchResult(Outcome.p2, 0, 2));
    app.backOneRound(t);
    expect(t.rounds.length, 1);
    expect(t.currentRound!.complete, isTrue);
  });
}
