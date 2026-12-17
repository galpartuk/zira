// Renders Cogi frames for a preview GIF: flutter test tool/cog --update-goldens → tool/cog/out/*.png
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zira/theme.dart';
import 'package:zira/widgets/cog_spinner.dart';

void main() {
  const frames = 48;
  for (var i = 0; i < frames; i++) {
    testWidgets('cog frame $i', (tester) async {
      tester.view.physicalSize = const Size(240, 240);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ColoredBox(
          color: Z.ink,
          child: Center(child: CogSpinner(size: 200, frame: i / frames)),
        ),
      );
      await expectLater(find.byType(ColoredBox), matchesGoldenFile('out/f${i.toString().padLeft(2, '0')}.png'));
    });
  }
}
