// The About / credits page.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zira/l10n.dart';
import 'package:zira/screens/about_screen.dart';
import 'package:zira/theme.dart';
import 'package:zira/tools/tools_screen.dart';
import 'package:zira/version.dart';

void main() {
  test('the version on the About page is the one in pubspec.yaml', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(line.split(':')[1].trim().split('+').first, appVersion);
  });

  for (final code in ['en', 'he']) {
    testWidgets('About opens from the tools tab and fits a small phone ($code)', (tester) async {
      Lang.instance.code = code;
      tester.view.physicalSize = Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Directionality(
            textDirection: code == 'he' ? TextDirection.rtl : TextDirection.ltr,
            child: ToolsScreen(),
          ),
        ),
      );
      await tester.tap(find.byTooltip(S.t.about));
      await tester.pumpAndSettle();
      expect(find.byType(AboutScreen), findsOneWidget);
      expect(find.text('Gal Partuk'), findsOneWidget);
      expect(find.text('Open to work'), findsOneWidget);
      expect(find.textContaining(appVersion), findsOneWidget);
      for (final k in ['about-email', 'about-linkedin', 'about-github']) {
        expect(find.byKey(ValueKey(k)), findsOneWidget);
      }
      expect(tester.takeException(), isNull); // no overflow
      Lang.instance.code = 'en';
    });
  }

  testWidgets('the look button switches to the light theme and remembers it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    Lang.instance.code = 'en';
    addTearDown(() => Looks.instance.light = false);
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: ToolsScreen()));
    expect(Looks.instance.light, isFalse); // dark is the default
    final dark = Z.ink;
    await tester.tap(find.byKey(const ValueKey('look-toggle'))); // opens the look sheet
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('look-light')));
    await tester.pumpAndSettle();
    expect(Looks.instance.light, isTrue);
    expect(Z.ink, isNot(dark));
    expect((await SharedPreferences.getInstance()).getString(Looks.key), 'light');
    await Looks.instance.load();
    expect(Looks.instance.light, isTrue);
  });

  testWidgets('arena is the default look; neon and classic can be picked and are remembered', (tester) async {
    SharedPreferences.setMockInitialValues({});
    Lang.instance.code = 'en';
    await Looks.instance.load();
    addTearDown(() => Looks.instance.style = LookStyle.arena);
    expect(Looks.instance.style, LookStyle.arena);
    final arenaInk = Z.ink;
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: ToolsScreen()));
    await tester.tap(find.byKey(const ValueKey('look-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('look-neon')));
    await tester.pumpAndSettle();
    expect(Looks.instance.neon, isTrue);
    expect(Z.ink, isNot(arenaInk));
    expect((await SharedPreferences.getInstance()).getString(Looks.styleKey), 'neon');
    await tester.tap(find.byKey(const ValueKey('look-classic')));
    await tester.pumpAndSettle();
    expect(Looks.instance.classic, isTrue);
    expect(Z.ink, const Color(0xFF0C0F14)); // the 1.6 colours, unchanged
    // Neon has its own light version, different from arena's light.
    Looks.instance
      ..style = LookStyle.neon
      ..light = true;
    expect(Looks.instance.neon, isTrue);
    final neonDay = Z.ink;
    Looks.instance.style = LookStyle.arena;
    expect(Z.ink, isNot(neonDay));
    Looks.instance.light = false;
  });
}
