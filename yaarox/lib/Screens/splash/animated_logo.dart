import 'dart:math';

import 'package:flutter/material.dart';

class AnimatedLogo extends StatefulWidget {
  const AnimatedLogo({super.key});

  @override
  State<AnimatedLogo> createState() => _AnimatedLogoState();
}

class _AnimatedLogoState extends State<AnimatedLogo>
    with TickerProviderStateMixin {
  late AnimationController scaleController;
  late AnimationController rotateController;
  late AnimationController glowController;

  late Animation<double> scaleAnimation;
  late Animation<double> glowAnimation;

  @override
  void initState() {
    super.initState();

    scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    rotateController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();

    glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    scaleAnimation = Tween(begin: .55, end: 1.0).animate(
      CurvedAnimation(parent: scaleController, curve: Curves.elasticOut),
    );

    glowAnimation = Tween(
      begin: .90,
      end: 1.05,
    ).animate(CurvedAnimation(parent: glowController, curve: Curves.easeInOut));

    scaleController.forward();
  }

  @override
  void dispose() {
    scaleController.dispose();
    rotateController.dispose();
    glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        scaleController,
        rotateController,
        glowController,
      ]),

      builder: (_, __) {
        return Transform.scale(
          scale: scaleAnimation.value * glowAnimation.value,

          child: SizedBox(
            width: 320,
            height: 320,

            child: Stack(
              alignment: Alignment.center,

              children: [
                //---------------------------------
                // Outer Glow
                //---------------------------------
                Container(
                  width: 250,
                  height: 250,

                  decoration: BoxDecoration(
                    shape: BoxShape.circle,

                    boxShadow: [
                      BoxShadow(
                        color: Colors.deepPurpleAccent.withValues(alpha: .45),

                        blurRadius: 220,

                        spreadRadius: 55,
                      ),

                      BoxShadow(
                        color: Colors.blueAccent.withValues(alpha: .18),

                        blurRadius: 220,

                        spreadRadius: 55,
                      ),
                    ],
                  ),
                ),

                //---------------------------------
                // Rotating Ring
                //---------------------------------
                Transform.rotate(
                  angle: rotateController.value * pi * 2,

                  child: Container(
                    width: 230,
                    height: 230,

                    decoration: BoxDecoration(
                      shape: BoxShape.circle,

                      border: Border.all(
                        width: 1.3,
                        color: Colors.white.withValues(alpha: .15),
                      ),
                    ),
                  ),
                ),

                //---------------------------------
                // Second Ring
                //---------------------------------
                Transform.rotate(
                  angle: -rotateController.value * pi * 2,

                  child: Container(
                    width: 205,
                    height: 205,

                    decoration: BoxDecoration(
                      shape: BoxShape.circle,

                      border: Border.all(
                        width: 1,

                        color: Colors.deepPurpleAccent.withValues(alpha: .45),
                      ),
                    ),
                  ),
                ),

                //---------------------------------
                // Glass Circle
                //---------------------------------
                Container(
                  width: 165,
                  height: 165,

                  decoration: BoxDecoration(
                    shape: BoxShape.circle,

                    gradient: RadialGradient(
                      colors: [
                        Colors.white.withValues(alpha: .10),

                        Colors.white.withValues(alpha: .02),

                        Colors.transparent,
                      ],
                    ),

                    border: Border.all(
                      color: Colors.white.withValues(alpha: .18),
                      width: 1,
                    ),
                  ),
                ),

                //---------------------------------
                // Logo
                //---------------------------------
                Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: .08),
                        Colors.white.withValues(alpha: .02),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .12),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.deepPurpleAccent.withValues(alpha: .35),
                        blurRadius: 40,
                        spreadRadius: 8,
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Image.asset(
                        "assets/images/purpleyaaro_transparnt.png",
                        width: 95,
                        height: 95,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                  ),
                ),

                //---------------------------------
                // Shine
                //---------------------------------
                Positioned(
                  top: 62,

                  child: Container(
                    width: 70,

                    height: 6,

                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),

                      color: Colors.white24,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
