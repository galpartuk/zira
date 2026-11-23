import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zira/cloud/claims.dart';
import 'package:zira/engine/models.dart';
import 'package:zira/engine/online.dart';
import 'package:zira/l10n.dart';
import 'package:zira/state/app_state.dart';
import 'package:zira/tools/memory_screen.dart';
import 'package:zira/widgets/my_match_card.dart';
import 'package:zira/widgets/result_sheet.dart';

import 'host_ui_test.dart' show pumpHost;
import 'l10n_test.dart' show loadHeebo;

void main() {
  setUpAll(loadHeebo);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // Seats the host in the published round, as player 2 of the first match.
  Future<Match> seatHost(WidgetTester tester, AppState app, Tournament t) async {
    app.start(t);
    app.publish(t);
    final m = t.currentRound!.matches.first;
    final old = t.player(m.p2)!;
    t.players[t.players.indexOf(old)] = Player(id: old.id, name: 'Host', uid: 'host', tieRand: old.tieRand);
    app.changed();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rounds'));
    await tester.pumpAndSettle();
    return m;
  }

  testWidgets('player 2 reporting sees themselves first and the result lands on the right side', (tester) async {
    final (db, app, sync, t) = await pumpHost(tester, 'en', signedIn: true);
    final m = await seatHost(tester, app, t);
    await tester.tap(find.text('Report result'));
    await tester.pumpAndSettle();
    final sheet = tester.widget<ResultSheet>(find.byType(ResultSheet));
    expect(sheet.p1, 'Host');
    expect(sheet.p2, t.nameOf(m.p1));
    await tester.tap(find.text('2-1')); // "I won 2-1"
    await tester.pumpAndSettle();
    final c = Claim.fromJson((await db.doc('tournaments/t1/claims/${m.id}_host').get()).data()!);
    expect((c.result.outcome, c.result.g1, c.result.g2), (Outcome.p2, 1, 2));
    sync.dispose();
  });

  testWidgets('the host settles a dispute in their own match from the card', (tester) async {
    final (db, app, sync, t) = await pumpHost(tester, 'en', signedIn: true);
    final m = await seatHost(tester, app, t);
    await writeClaim(
      db,
      't1',
      Claim(matchId: m.id, uid: t.player(m.p1)!.uid!, result: const MatchResult(Outcome.p1, 2, 0), atMs: 1),
    );
    await writeClaim(db, 't1', Claim(matchId: m.id, uid: 'host', result: const MatchResult(Outcome.p2, 1, 2), atMs: 2));
    await tester.pumpAndSettle();
    if (find.text('Later').evaluate().isNotEmpty) {
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
    }
    // "Other result" decides too, instead of sending one more report.
    await tester.tap(find.text(S.t.resolveDispute));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.t.otherResult));
    await tester.pumpAndSettle();
    await tester.tap(find.text('0-2')); // the host lost 0-2
    await tester.pumpAndSettle();
    expect((m.result!.outcome, m.result!.g1, m.result!.g2), (Outcome.p1, 2, 0));
    sync.dispose();
  });

  test('a report against a guest does not promise a confirmation', () {
    final t = Tournament(
      name: 'T',
      players: [
        Player(id: 'g', name: 'Guest'),
        Player(id: 'o', name: 'Online', uid: 'u'),
      ],
    );
    Lang.instance.code = 'he';
    expect(sentText(t, 'g', isHost: false), 'התוצאה נרשמה - במידה ויש בעיה עם הדיווח נא לפנות למארח');
    Lang.instance.code = 'en';
    expect(sentText(t, 'g', isHost: true), S.t.resultFinal);
    expect(sentText(t, 'o', isHost: false), S.t.resultSent('Online'));
  });

  testWidgets('share opens the share sheet, copy copies; the text has the name and the link', (tester) async {
    final (_, _, sync, _) = await pumpHost(tester, 'en');
    final shared = <String>[], copied = <String>[];
    final msg = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('duelnetwork/share');
    msg.setMockMethodCallHandler(channel, (c) async {
      shared.add(c.arguments as String);
      return true;
    });
    msg.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied.add((c.arguments as Map)['text'] as String);
      return null;
    });
    await tester.tap(find.byTooltip('Share'));
    await tester.pumpAndSettle();
    expect(
      shared.single,
      allOf(contains('Duel Network'), contains('ABC234'), contains('https://duel-network.web.app')),
    );
    expect(copied, isEmpty);
    await tester.tap(find.byTooltip('Copy'));
    await tester.pumpAndSettle();
    expect(copied, shared);
    msg.setMockMethodCallHandler(channel, null);
    msg.setMockMethodCallHandler(SystemChannels.platform, null);
    sync.dispose();
  });

  testWidgets('one Send button in a draft; finishing asks first', (tester) async {
    final (_, app, sync, t) = await pumpHost(tester, 'en');
    t.autoRounds = false;
    t.swissRounds = 1;
    app.start(t);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rounds'));
    await tester.pumpAndSettle();
    expect(find.text('Send to players'), findsOneWidget);
    app.publish(t);
    for (final m in t.currentRound!.matches) {
      app.setResult(t, m, const MatchResult(Outcome.p1, 2, 0));
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.t.finishTournament));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.t.cancel));
    await tester.pumpAndSettle();
    expect(t.finished, isFalse);
    await tester.tap(find.text(S.t.finishTournament));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.t.finishTournament).last);
    await tester.pumpAndSettle();
    expect(t.finished, isTrue);
    sync.dispose();
  });

  testWidgets('leaving the memory gauge turns the app upright, then frees the rotation', (tester) async {
    final calls = <List>[];
    final msg = tester.binding.defaultBinaryMessenger;
    msg.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'SystemChrome.setPreferredOrientations') calls.add(c.arguments as List);
      return null;
    });
    await tester.binding.setSurfaceSize(null);
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(2340, 1080);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MemoryScreen()));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    expect(calls.last, ['DeviceOrientation.portraitUp']);
    tester.view.physicalSize = const Size(1080, 2340);
    await tester.pump();
    expect(calls.last, isEmpty);
    msg.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('the result sheet fits a phone lying sideways, with Clear', (tester) async {
    await tester.binding.setSurfaceSize(const Size(780, 330));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ResultSheet(p1: 'A', p2: 'B', bestOf: 3, elimination: false, current: MatchResult(Outcome.p1, 2, 0)),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
