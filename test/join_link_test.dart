// Join links and the QR that carries them.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:zira/engine/models.dart';
import 'package:zira/l10n.dart';
import 'package:zira/state/join_link.dart';
import 'package:zira/theme.dart';
import 'package:zira/widgets/lobby_card.dart';

void main() {
  test('reads the code from a join link, and nothing else', () {
    expect(joinCodeFromUri(Uri.parse('https://duel-network.web.app/join/ABC234')), 'ABC234');
    expect(joinCodeFromUri(Uri.parse('https://duel-network.web.app/join/abc234/')), 'ABC234');
    expect(joinCodeFromUri(Uri.parse('https://duel-network.web.app/?join=XYZ789')), 'XYZ789');
    expect(joinCodeFromUri(Uri.parse('https://duel-network.web.app/')), isNull);
    expect(joinCodeFromUri(Uri.parse('https://duel-network.web.app/privacy.html')), isNull);
    expect(joinCodeFromUri(Uri.parse('https://duel-network.web.app/join/ABC')), isNull);
    expect(joinCodeFromUri(Uri.parse('https://duel-network.web.app/join/ABC10I')), isNull); // 1, 0, I aren't used
  });

  test('the shared text carries the link that opens the app', () {
    Lang.instance.code = 'en';
    expect(S.t.shareCodeText('Friday', 'ABC234'), contains(joinLink('ABC234')));
    expect(joinLink('ABC234'), 'https://duel-network.web.app/join/ABC234');
  });

  testWidgets('a waiting player can show the join QR while joins are open', (tester) async {
    Lang.instance.code = 'en';
    lobbyAnimations = false;
    addTearDown(() => lobbyAnimations = true);
    final t = Tournament(
      id: 't1',
      name: 'Friday',
      joinCode: 'ABC234',
      players: [Player(id: 'a', name: 'Ann', uid: 'ann', tieRand: 0)],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: LobbyCard(t: t, uid: 'ann', icon: Icons.check, color: Colors.green, title: 'in', subtitle: 'wait'),
        ),
      ),
    );
    await tester.tap(find.text(S.t.qrTooltip));
    await tester.pumpAndSettle();
    final qr = tester.widget<QrImageView>(find.byKey(const ValueKey('join-qr')));
    expect(qr, isNotNull);
    expect(find.text('ABC234'), findsOneWidget);
  });

  testWidgets('no QR button once the code is gone', (tester) async {
    Lang.instance.code = 'en';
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
          body: LobbyCard(t: t, uid: 'ann', icon: Icons.check, color: Colors.green, title: 'in', subtitle: 'wait'),
        ),
      ),
    );
    expect(find.text(S.t.qrTooltip), findsNothing);
  });
}
