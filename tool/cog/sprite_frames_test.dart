// Renders SpriteMotion frames: flutter test tool/cog/sprite_frames_test.dart --update-goldens → tool/cog/out/m_*.png
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zira/theme.dart';
import 'package:zira/widgets/sprite_motion.dart';

void main() {
  for (final move in SpriteMove.values) {
    for (final f in const [0.0, 0.1, 0.3, 0.48, 0.65, 0.82, 0.9, 0.99]) {
      testWidgets('${move.name} $f', (tester) async {
        tester.view.physicalSize = const Size(360, 260);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.runAsync(() async {
          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: ColoredBox(
                color: Z.ink,
                child: Center(
                  child: SpriteMotion(move: move, size: 72, frame: f),
                ),
              ),
            ),
          );
          final img = find.byType(Image).evaluate().first.widget as Image;
          await precacheImage(img.image, tester.element(find.byType(Image)));
        });
        await tester.pump();
        await expectLater(
          find.byType(ColoredBox).first,
          matchesGoldenFile('out/m_${move.name}_${(f * 100).round()}.png'),
        );
      });
    }
  }
}
