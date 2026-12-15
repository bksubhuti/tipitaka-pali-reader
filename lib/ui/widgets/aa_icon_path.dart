import 'package:flutter/widgets.dart';

/// "Aa" in Gentium Plus, as a shape: the tab strip's buttons draw shapes,
/// not text. The outlines are the font's own, taken from it with CoreText
/// (font units, 1000 to the em, y up from the baseline).
Path aaIconPath(Size size) {
  // The letters run from x 0 to 1034, y -15 to about 660.
  const left = 0.0, right = 1034.0, bottom = -15.0, top = 660.0;
  final scale = (size.width / (right - left)) < (size.height / (top - bottom))
      ? size.width / (right - left)
      : size.height / (top - bottom);
  final dx = (size.width - (right - left) * scale) / 2;
  final dy = (size.height - (top - bottom) * scale) / 2;
  Offset at(double x, double y) =>
      Offset(dx + (x - left) * scale, dy + (top - y) * scale);
  final path = Path();
  final parts = _outline.trim().split(' ');
  for (var i = 0; i < parts.length;) {
    final p = parts[i];
    Offset point(String s) {
      final xy = s.split(',');
      return at(double.parse(xy[0]), double.parse(xy[1]));
    }
    switch (p[0]) {
      case 'M':
        final a = point(p.substring(1));
        path.moveTo(a.dx, a.dy);
        i += 1;
      case 'L':
        final a = point(p.substring(1));
        path.lineTo(a.dx, a.dy);
        i += 1;
      case 'Q':
        final a = point(p.substring(1)), b = point(parts[i + 1]);
        path.quadraticBezierTo(a.dx, a.dy, b.dx, b.dy);
        i += 2;
      case 'C':
        final a = point(p.substring(1)),
            b = point(parts[i + 1]),
            c = point(parts[i + 2]);
        path.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
        i += 3;
      default:
        path.close();
        i += 1;
    }
  }
  return path;
}

const _outline =
    'M186.0,217.3 L131.8,54.2 Q127.0,39.1 145.0,32.2 Q163.1,25.4 203.1,21.0 L203.1,0.0 L0.0,0.0 L0.0,21.0 Q33.2,26.9 52.7,33.2 Q72.3,39.6 77.1,54.2 L258.8,604.0 Q270.0,616.2 286.6,626.2 Q303.2,636.2 315.9,643.1 L521.0,54.2 Q525.9,40.5 539.8,32.7 Q553.7,24.9 585.0,21.0 L585.0,0.0 L378.9,0.0 L378.9,21.0 Q416.5,23.4 431.4,30.8 Q446.3,38.1 440.9,54.2 L385.3,217.3 Z M370.1,261.2 L284.2,512.2 L200.7,261.2 Z M1027.4,40.0 Q985.9,11.7 958.8,-1.5 Q931.7,-14.6 918.0,-14.6 Q900.9,-14.6 890.2,11.0 Q879.4,36.6 879.4,80.1 L879.4,342.8 Q879.4,376.0 862.3,398.7 Q845.2,421.4 797.4,419.9 Q766.1,419.4 740.5,401.1 Q714.9,382.8 717.8,353.5 Q718.8,347.7 701.2,340.3 Q683.6,333.0 663.3,328.4 Q643.1,323.7 634.8,325.7 L627.9,344.7 Q643.1,377.4 677.8,405.5 Q712.4,433.6 756.1,451.2 Q799.8,468.8 840.8,468.8 Q894.6,468.8 923.6,440.7 Q952.7,412.6 952.7,362.3 L952.7,86.9 Q952.7,48.8 972.2,48.8 Q979.0,48.8 989.8,51.5 Q1000.5,54.2 1020.0,62.0 Z M884.3,238.3 Q828.1,229.5 796.9,220.7 Q765.6,211.9 749.5,202.4 Q733.4,192.9 722.7,181.6 Q710.5,168.5 702.4,151.6 Q694.4,134.8 694.4,111.8 Q694.4,85.9 703.9,72.3 Q713.4,58.6 726.1,53.7 Q738.8,48.8 747.1,48.8 Q777.4,48.8 811.5,64.9 Q845.7,81.1 884.3,115.2 L888.2,79.1 Q842.3,29.8 796.9,7.6 Q751.5,-14.6 718.3,-14.6 Q694.8,-14.6 670.9,-4.2 Q647.0,6.3 630.6,29.8 Q614.3,53.2 614.3,90.8 Q614.3,128.4 627.2,153.1 Q640.2,177.7 658.2,195.8 Q674.3,211.9 697.3,225.6 Q720.2,239.3 763.9,251.5 Q807.6,263.7 884.3,274.9 Z';
