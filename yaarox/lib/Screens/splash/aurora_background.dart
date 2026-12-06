import 'dart:math';
import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class AuroraBackground extends StatefulWidget {
  const AuroraBackground({super.key});

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController controller;

  @override
  void initState() {
    super.initState();

    controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat(reverse: true);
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
        return Stack(
          children: [
            //----------------------------------------
            // Background
            //----------------------------------------
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,

                  end: Alignment.bottomCenter,

                  colors: [
                    AppColors.splashAuroraAccentDeepBlue,

                    AppColors.splashAuroraAccentDeepNavy,

                    AppColors.splashAuroraAccentDeepBlack,
                  ],
                ),
              ),
            ),

            //----------------------------------------
            // Purple Aurora
            //----------------------------------------
            Positioned(
              top: -180,

              left: -100,

              child: Transform.rotate(
                angle: controller.value * pi / 6,

                child: Container(
                  width: 420,

                  height: 420,

                  decoration: BoxDecoration(
                    shape: BoxShape.circle,

                    gradient: RadialGradient(
                      colors: [
                        Colors.deepPurpleAccent.withValues(alpha: .35),

                        Colors.deepPurple.withValues(alpha: .12),

                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),

            //----------------------------------------
            // Blue Aurora
            //----------------------------------------
            Positioned(
              bottom: -180,

              right: -120,

              child: Transform.rotate(
                angle: -controller.value * pi / 8,

                child: Container(
                  width: 460,

                  height: 460,

                  decoration: BoxDecoration(
                    shape: BoxShape.circle,

                    gradient: RadialGradient(
                      colors: [
                        Colors.blueAccent.withValues(alpha: .28),

                        Colors.blue.withValues(alpha: .10),

                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),

            //----------------------------------------
            // Center Light
            //----------------------------------------
            Align(
              alignment: Alignment.center,

              child: Transform.scale(
                scale: .9 + controller.value * .15,

                child: Container(
                  width: 260,

                  height: 260,

                  decoration: BoxDecoration(
                    shape: BoxShape.circle,

                    gradient: RadialGradient(
                      colors: [
                        Colors.white.withValues(alpha: .05),

                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),

            //----------------------------------------
            // Top Beam
            //----------------------------------------
            Positioned(
              top: -120,

              left: -60,

              right: -60,

              child: Opacity(
                opacity: .18,

                child: Transform.rotate(
                  angle: -.35,

                  child: Container(
                    height: 180,

                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,

                          Colors.deepPurpleAccent,

                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            //----------------------------------------
            // Bottom Beam
            //----------------------------------------
            Positioned(
              bottom: -100,

              left: -40,

              right: -40,

              child: Opacity(
                opacity: .15,

                child: Transform.rotate(
                  angle: .25,

                  child: Container(
                    height: 150,

                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,

                          Colors.blueAccent,

                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
