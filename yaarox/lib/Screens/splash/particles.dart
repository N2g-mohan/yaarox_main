import 'dart:math';
import 'package:flutter/material.dart';

class FloatingParticles extends StatefulWidget {
  const FloatingParticles({super.key});

  @override
  State<FloatingParticles> createState() => _FloatingParticlesState();
}

class _FloatingParticlesState extends State<FloatingParticles>
    with SingleTickerProviderStateMixin {
  late AnimationController controller;

  @override
  void initState() {
    super.initState();

    controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 25),
    )..repeat();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        return CustomPaint(
          painter: _ParticlesPainter(controller.value),
          size: Size.infinite,
        );
      },
    );
  }
}

class _ParticlesPainter extends CustomPainter {
  final double animationValue;

  _ParticlesPainter(this.animationValue);

  final Random random = Random(12345);

  @override
  void paint(Canvas canvas, Size size) {
    //----------------------------------------
    // Small Stars
    //----------------------------------------

    for (int i = 0; i < 120; i++) {
      final dx = random.nextDouble() * size.width;

      double dy =
          random.nextDouble() * size.height - animationValue * size.height;

      if (dy < 0) {
        dy += size.height;
      }

      final radius = random.nextDouble() * 1.8 + .4;

      canvas.drawCircle(
        Offset(dx, dy),
        radius,
        Paint()
          ..color = Colors.white.withValues(alpha: random.nextDouble() * .8),
      );
    }

    //----------------------------------------
    // Purple Sparkles
    //----------------------------------------

    for (int i = 0; i < 25; i++) {
      final dx = random.nextDouble() * size.width;

      double dy =
          random.nextDouble() * size.height - animationValue * size.height * .8;

      if (dy < 0) {
        dy += size.height;
      }

      canvas.drawCircle(
        Offset(dx, dy),
        random.nextDouble() * 3 + 1,
        Paint()..color = Colors.deepPurpleAccent.withValues(alpha: .35),
      );
    }

    //----------------------------------------
    // Blue Sparkles
    //----------------------------------------

    for (int i = 0; i < 18; i++) {
      final dx = random.nextDouble() * size.width;

      double dy =
          random.nextDouble() * size.height - animationValue * size.height * .5;

      if (dy < 0) {
        dy += size.height;
      }

      canvas.drawCircle(
        Offset(dx, dy),
        random.nextDouble() * 4 + 1,
        Paint()..color = Colors.blueAccent.withValues(alpha: .30),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
