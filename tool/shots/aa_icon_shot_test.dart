// The tab strip's Aa, drawn as the strip draws it, to look at:
// flutter test --update-goldens tool/shots/aa_icon_shot_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tipitaka_pali/ui/widgets/aa_icon_path.dart';

class _P extends CustomPainter {
  @override
  void paint(Canvas c, Size s) =>
      c.drawPath(aaIconPath(s), Paint()..color = const Color(0xFFEAC88E));
  @override
  bool shouldRepaint(_) => false;
}

void main() {
  testWidgets('Aa', (tester) async {
    tester.view.physicalSize = const Size(400, 160);
    tester.view.devicePixelRatio = 2;
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: Container(
      color: const Color(0xFF733517),
      alignment: Alignment.center,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        CustomPaint(size: const Size(22, 22), painter: _P()),
        const SizedBox(width: 30),
        CustomPaint(size: const Size(60, 60), painter: _P()),
      ]),
    )));
    await expectLater(find.byType(Container), matchesGoldenFile('shots/aa.png'));
  });
}
