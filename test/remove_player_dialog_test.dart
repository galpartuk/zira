import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zira/l10n.dart';
import 'package:zira/screens/tabs/players_tab.dart';

void main() {
  Future<List<bool?>> open(WidgetTester tester) async {
    final out = <bool?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () async => out.add(await confirmRemovePlayer(c, 'Bob')),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return out;
  }

  testWidgets('removing does not block by default', (tester) async {
    final out = await open(tester);
    expect(find.text(S.t.removePlayerBody), findsOneWidget);
    await tester.tap(find.text(S.t.remove));
    await tester.pumpAndSettle();
    expect(out, [false]);
  });

  testWidgets('blocking is a choice, and cancel does nothing', (tester) async {
    var out = await open(tester);
    await tester.tap(find.text(S.t.removePlayerBlock));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.t.remove));
    await tester.pumpAndSettle();
    expect(out, [true]);
    out = await open(tester);
    await tester.tap(find.text(S.t.cancel));
    await tester.pumpAndSettle();
    expect(out, [null]);
  });
}
