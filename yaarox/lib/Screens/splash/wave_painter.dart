import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class SplashWave extends StatelessWidget {
  const SplashWave({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 260,
      width: double.infinity,
      child: CustomPaint(painter: LuxuryWavePainter()),
    );
  }
}

class LuxuryWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();

    path.moveTo(0, size.height * .45);

    path.cubicTo(
      size.width * .12,
      size.height * .20,
      size.width * .26,
      size.height * .72,
      size.width * .42,
      size.height * .48,
    );

    path.cubicTo(
      size.width * .56,
      size.height * .28,
      size.width * .74,
      size.height * .68,
      size.width,
      size.height * .42,
    );

    path.lineTo(size.width, size.height);

    path.lineTo(0, size.height);

    path.close();

    //-----------------------------------------
    // Gradient
    //-----------------------------------------

    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.splashWaveAccentIndigoShade2.withValues(alpha: .45),

          AppColors.splashWaveAccentIndigoShade1.withValues(alpha: .18),

          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(path, fill);

    //-----------------------------------------
    // Glow Edge
    //-----------------------------------------

    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.3
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: .06),

          Colors.deepPurpleAccent,

          Colors.blueAccent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(path, glow);

    //-----------------------------------------
    // Bottom Blur Glow
    //-----------------------------------------

    final glowPaint = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 55)
      ..color = Colors.deepPurpleAccent.withValues(alpha: .18);

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * .85),

        width: size.width * .72,

        height: 70,
      ),

      glowPaint,
    );
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}
