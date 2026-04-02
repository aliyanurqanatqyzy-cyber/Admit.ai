import 'package:flutter/material.dart';

class AdmitPathLogo extends StatelessWidget {
  const AdmitPathLogo({
    super.key,
    this.size = 120,
    this.showBackground = false,
    this.backgroundColor = const Color(0xFF103767),
  });

  final double size;
  final bool showBackground;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final logo = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _AdmitPathLogoPainter()),
    );

    if (!showBackground) {
      return logo;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(size * 0.16),
      ),
      alignment: Alignment.center,
      child: Padding(padding: EdgeInsets.all(size * 0.08), child: logo),
    );
  }
}

class AdmitPathLogoWatermark extends StatelessWidget {
  const AdmitPathLogoWatermark({
    super.key,
    this.size = 360,
    this.opacity = 0.08,
  });

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: IgnorePointer(
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(painter: _AdmitPathLogoPainter()),
        ),
      ),
    );
  }
}

class _AdmitPathLogoPainter extends CustomPainter {
  static const Color _green = Color(0xFF8BDD00);
  static const Color _white = Color(0xFFFDFEFF);

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final centerX = width / 2;

    final greenStroke = width * 0.115;
    final whiteStroke = width * 0.125;

    final greenPath = Path()
      ..moveTo(width * 0.25, height * 0.56)
      ..lineTo(centerX, height * 0.74)
      ..lineTo(width * 0.75, height * 0.56)
      ..lineTo(width * 0.75, height * 0.39);

    final greenLeft = Path()
      ..moveTo(width * 0.25, height * 0.56)
      ..lineTo(width * 0.25, height * 0.39);

    final greenPaint = Paint()
      ..color = _green
      ..style = PaintingStyle.stroke
      ..strokeWidth = greenStroke
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;

    canvas.drawPath(greenPath, greenPaint);
    canvas.drawPath(greenLeft, greenPaint);

    final whiteMain = Path()
      ..moveTo(width * 0.12, height * 0.36)
      ..lineTo(centerX, height * 0.15)
      ..lineTo(width * 0.86, height * 0.36)
      ..lineTo(width * 0.49, height * 0.58)
      ..lineTo(width * 0.12, height * 0.36);

    final whiteInner = Path()
      ..moveTo(width * 0.42, height * 0.34)
      ..lineTo(width * 0.59, height * 0.44)
      ..lineTo(width * 0.72, height * 0.36);

    final whiteBase = Path()
      ..moveTo(width * 0.26, height * 0.35)
      ..lineTo(width * 0.48, height * 0.49)
      ..lineTo(width * 0.65, height * 0.39);

    final whitePaint = Paint()
      ..color = _white
      ..style = PaintingStyle.stroke
      ..strokeWidth = whiteStroke
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;

    canvas.drawPath(whiteMain, whitePaint);
    canvas.drawPath(whiteInner, whitePaint);
    canvas.drawPath(whiteBase, whitePaint);

    final tasselPaint = Paint()
      ..color = _white
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 0.03
      ..strokeCap = StrokeCap.round;

    final tasselX = width * 0.16;
    canvas.drawLine(
      Offset(tasselX, height * 0.39),
      Offset(tasselX, height * 0.62),
      tasselPaint,
    );

    final tasselHead = Paint()
      ..color = _white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(tasselX, height * 0.62),
      width * 0.035,
      tasselHead,
    );

    final tasselTail = Path()
      ..moveTo(tasselX, height * 0.65)
      ..lineTo(width * 0.13, height * 0.76)
      ..lineTo(width * 0.19, height * 0.76)
      ..close();
    canvas.drawPath(tasselTail, tasselHead);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
