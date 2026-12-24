import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// The LIRA "Balance" symbol: two legs, left and right, bent at the knee.
/// Drawn from the designer's SVG paths (256 x 256 artboard), so it stays sharp
/// at any size. Source files: design/brand/balance/.
class LiraLogo extends StatelessWidget {
  const LiraLogo({
    super.key,
    this.size = 48,
    this.leftColor = LiraColors.left,
    this.rightColor = LiraColors.right,
  });

  /// On the dark green background (login header, app icon).
  const LiraLogo.onDark({super.key, this.size = 48})
      : leftColor = LiraColors.sage,
        rightColor = LiraColors.peach;

  final double size;
  final Color leftColor;
  final Color rightColor;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        // A logo doesn't flip in Arabic: left leg stays on the left.
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: CustomPaint(painter: _LiraLogoPainter(leftColor, rightColor)),
        ),
      );
}

class _LiraLogoPainter extends CustomPainter {
  _LiraLogoPainter(this.left, this.right);

  final Color left;
  final Color right;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 256;
    canvas.scale(s, s);
    Paint pen(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 27
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = c;

    // M70 53 L96 105 Q105 124 94 143 L69 190
    final leftLeg = Path()
      ..moveTo(70, 53)
      ..lineTo(96, 105)
      ..quadraticBezierTo(105, 124, 94, 143)
      ..lineTo(69, 190);
    // M186 53 L160 105 Q151 124 162 143 L187 190
    final rightLeg = Path()
      ..moveTo(186, 53)
      ..lineTo(160, 105)
      ..quadraticBezierTo(151, 124, 162, 143)
      ..lineTo(187, 190);

    canvas.drawPath(leftLeg, pen(left));
    canvas.drawPath(rightLeg, pen(right));
  }

  @override
  bool shouldRepaint(_LiraLogoPainter old) => old.left != left || old.right != right;
}
