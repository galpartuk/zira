// Aviv's list (2026-11-26), on screen: create screen formats + advanced,
// late entry dialog, calling a player, life counter.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zira/engine/models.dart';
import 'package:zira/engine/pairing.dart';
import 'package:zira/l10n.dart';
import 'package:zira/screens/create_tournament_screen.dart';
import 'package:zira/screens/tabs/players_tab.dart';
import 'package:zira/state/app_state.dart';
import 'package:zira/theme.dart';
import 'package:zira/tools/life_screen.dart';
import 'package:zira/widgets/scoring_editor.dart';

import 'l10n_test.dart' show loadHeebo;

/// Rebuilds on every change, like the tournament screen around the tabs.
Widget host(AppState app, Widget Function() child) => ChangeNotifierProvider.value(
  value: app,
  child: MaterialApp(
    theme: buildTheme(),
    home: Builder(
      builder: (context) {
        context.watch<AppState>();
        return child();
      },
    ),
  ),
);

void main() {
  group('narrow hebrew', narrowHebrew);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Lang.instance.code = 'en';
  });

  testWidgets('create: elimination and custom scoring end up in the tournament', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Tournament? made;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => made = await Navigator.push<Tournament>(
              context,
              MaterialPageRoute(builder: (_) => const CreateTournamentScreen()),
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Advanced: 2 points for a win, then switch on game-win %.
    await tester.tap(find.text(S.t.advanced));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(ScoringEditor), matching: find.byIcon(Icons.remove)).first,
    ); // win 3 -> 2
    await tester.pump();
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('tb-gwp')), matching: find.byType(Checkbox)));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('format-elimination')));
    await tester.pump();
    expect(find.text(S.t.advanced), findsNothing, reason: 'an elimination bracket has no standings to break');
    await tester.tap(find.byKey(const ValueKey('format-swiss')));
    await tester.pump();

    await tester.enterText(find.byType(TextField).at(1), 'A\nB\nC');
    await tester.pump();
    await tester.tap(find.text(S.t.createWith(3)));
    await tester.pumpAndSettle();
    expect(made, isNotNull);
    expect(made!.winPoints, 2);
    expect(made!.tiebreakers, ['omw', 'oomw', 'gwp']);
    expect(made!.format, TFormat.swiss);
  });

  testWidgets('late entry: the host picks "losses" and plays the bye', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final app = AppState();
    final t = Tournament(
      name: 'T',
      players: [for (var i = 0; i < 3; i++) Player(id: 'p$i', name: 'P$i')],
    );
    app.tournaments.add(t);
    app.start(t);
    final bye = openBye(t)!;
    // Round 1 done, round 2 paired: the late player missed both.
    for (final m in t.currentRound!.matches) {
      if (!m.isBye) m.result = const MatchResult(Outcome.p1, 2, 0);
    }
    app.advance(t);
    final bye2 = openBye(t)!;
    expect(bye2, isNot(same(bye)));

    await tester.pumpWidget(host(app, () => Scaffold(body: PlayersTab(t: t))));
    await tester.enterText(find.byType(TextField), 'Late');
    await tester.tap(find.text(S.t.add));
    await tester.pumpAndSettle();
    expect(find.text(S.t.lateMissed(2)), findsOneWidget);
    await tester.tap(find.text(S.t.lateAsLoss));
    await tester.tap(find.text(S.t.lateVsBye(t.nameOf(bye2.p1))));
    await tester.tap(find.text(S.t.ok));
    await tester.pumpAndSettle();

    final late = t.players.firstWhere((p) => p.name == 'Late');
    expect(late.missedAs, LateAs.loss);
    expect(late.missed, 1, reason: 'round 2 is now a real match');
    expect(bye2.p2, late.id);
  });

  testWidgets('late entry: cancelling keeps today\'s default', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final app = AppState();
    final t = Tournament(
      name: 'T',
      players: [for (var i = 0; i < 4; i++) Player(id: 'p$i', name: 'P$i')],
    );
    app.tournaments.add(t);
    app.start(t);
    await tester.pumpWidget(host(app, () => Scaffold(body: PlayersTab(t: t))));
    await tester.enterText(find.byType(TextField), 'Late');
    await tester.tap(find.text(S.t.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.t.cancel));
    await tester.pumpAndSettle();
    final late = t.players.firstWhere((p) => p.name == 'Late');
    expect(late.missed, 1);
    expect(late.missedAs, LateAs.none);
  });

  testWidgets('host calls a player for a deck check, then cancels it', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final app = AppState();
    final t = Tournament(
      name: 'T',
      players: [
        Player(id: 'a', name: 'Ann'),
        Player(id: 'b', name: 'Bob'),
      ],
    );
    app.tournaments.add(t);
    app.start(t);
    await tester.pumpWidget(host(app, () => Scaffold(body: PlayersTab(t: t))));
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.t.callPlayer));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.t.callDeck));
    await tester.pumpAndSettle();
    final called = t.players.firstWhere((p) => p.call != null);
    expect(called.call, 'deck');
    expect(find.text(S.t.callDeck), findsOneWidget); // the pill on the row

    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.t.callPlayer));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.t.callClear));
    await tester.pumpAndSettle();
    expect(called.call, isNull);
  });

  testWidgets('life counter: buttons and the calculator', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const LifeScreen()));
    expect(find.text('20'), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('minus-0')));
    await tester.pump();
    expect(find.text('19'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('life-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('key-5')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('key-−')));
    await tester.pumpAndSettle();
    expect(find.text('15'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void narrowHebrew() {
  testWidgets('[he] create screen with advanced open and the life counter fit a narrow phone', (tester) async {
    await loadHeebo();
    Lang.instance.code = 'he';
    addTearDown(() => Lang.instance.code = 'en');
    await tester.binding.setSurfaceSize(const Size(340, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        locale: const Locale('he'),
        supportedLocales: const [Locale('en'), Locale('he')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const CreateTournamentScreen(),
      ),
    );
    await tester.tap(find.text(S.t.advanced));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(const Size(340, 640));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        locale: const Locale('he'),
        supportedLocales: const [Locale('en'), Locale('he')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const LifeScreen(),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
