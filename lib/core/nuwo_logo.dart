import 'package:flutter/material.dart';

class NuwoLogoWidget extends StatelessWidget {
  final double size;
  final Color primaryColor;

  const NuwoLogoWidget({
    super.key,
    this.size = 64,
    this.primaryColor = const Color(0xFF2563EB),
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _NuwoLogoPainter(primaryColor: primaryColor),
      ),
    );
  }
}

class _NuwoLogoPainter extends CustomPainter {
  final Color primaryColor;

  _NuwoLogoPainter({required this.primaryColor});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64.0;
    canvas.scale(s, s);

    final outerRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, 4, 56, 56),
      const Radius.circular(16),
    );
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [primaryColor, const Color(0xFF047857)],
      ).createShader(const Rect.fromLTWH(6, 4, 52, 56));
    canvas.drawRRect(outerRect, bgPaint);

    final innerRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(6, 6, 52, 52),
      const Radius.circular(14),
    );
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.white.withValues(alpha: 0.22);
    canvas.drawRRect(innerRect, borderPaint);

    final nPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white;

    final path = Path()
      ..moveTo(19, 44)
      ..lineTo(19, 22.5)
      ..quadraticBezierTo(19, 19.2, 23.35, 20.82)
      ..lineTo(40.65, 39.78)
      ..lineTo(40.65, 20);
    canvas.drawPath(path, nPaint);

    canvas.drawCircle(const Offset(45, 18), 4, Paint()..color = const Color(0xFFFBBF24));
    canvas.drawCircle(const Offset(45, 18), 2, Paint()..color = const Color(0xFFFEF3C7));
  }

  @override
  bool shouldRepaint(covariant _NuwoLogoPainter oldDelegate) =>
      oldDelegate.primaryColor != primaryColor;
}

