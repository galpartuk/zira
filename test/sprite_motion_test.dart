import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zira/widgets/cog_spinner.dart';
import 'package:zira/widgets/sprite_motion.dart';

void main() {
  test('hop loop has no seam: the end pose equals the start pose', () {
    final a = hopPose(0), b = hopPose(0.99999);
    expect(b.lift, closeTo(a.lift, 1e-3));
    expect(b.squash, closeTo(a.squash, 1e-3));
    expect(b.turn, closeTo(a.turn, 1e-3));
  });

  test('hop stays on the ground before and after the jump, and turns once in the air', () {
    expect(hopPose(0.1).lift, 0);
    expect(hopPose(0.9).lift, 0);
    expect(hopPose(0.48).lift, closeTo(1, 1e-6));
    expect(hopPose(0.77).turn, greaterThan(6));
  });

  testWidgets('hop and roll render with the sprite', (tester) async {
    cogAnimations = false;
    addTearDown(() => cogAnimations = true);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SpriteMotion(),
              SpriteMotion(move: SpriteMove.roll),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
