// The join card on the tournaments list: in the app, scanning the host's QR is the main way in.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zira/engine/models.dart';
import 'package:zira/l10n.dart';
import 'package:zira/screens/join_screen.dart';
import 'package:zira/theme.dart';
import 'package:zira/widgets/lobby_card.dart';
import 'package:zira/widgets/sprite_motion.dart';

void main() {
  setUp(() => Lang.instance.code = 'en');

  testWidgets('the scan button is the big main button, the code is the fallback', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: const Scaffold(body: SingleChildScrollView(child: JoinCard())),
      ),
    );
    final scan = find.byKey(const ValueKey('scan-qr'));
    expect(scan, findsOneWidget);
    expect(find.descendant(of: scan, matching: find.text(S.t.scanToJoin)), findsOneWidget);
    expect(tester.widget(scan), isA<FilledButton>());
    expect(find.text(S.t.orTypeCode), findsOneWidget);
    // Scan comes first, above the code box.
    expect(tester.getTopLeft(scan).dy, lessThan(tester.getTopLeft(find.byType(TextField)).dy));
    expect(find.widgetWithText(OutlinedButton, S.t.join), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the waiting card shows the hopping sprite', (tester) async {
    lobbyAnimations = false;
    addTearDown(() => lobbyAnimations = true);
    final t = Tournament(
      id: 't1',
      name: 'Friday',
      players: [Player(id: 'a', name: 'Ann', uid: 'ann', tieRand: 0)],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: LobbyCard(t: t, uid: 'ann', color: Colors.green, title: 'in', subtitle: 'wait'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final hop = tester.widget<SpriteMotion>(find.byType(SpriteMotion));
    expect(hop.move, SpriteMove.hop);
    expect(tester.takeException(), isNull);
  });
}
