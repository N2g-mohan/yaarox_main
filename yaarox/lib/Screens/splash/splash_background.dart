import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class SplashBackground extends StatelessWidget {
  const SplashBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        //-------------------------------
        // Main Gradient
        //-------------------------------
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.splashAuroraAccentDeepBlue, AppColors.splashAuroraAccentDeepNavy, AppColors.splashAuroraAccentDeepBlack],
            ),
          ),
        ),

        //-------------------------------
        // Purple Glow
        //-------------------------------
        Positioned(
          top: -150,
          left: -100,
          child: Container(
            width: 380,
            height: 380,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.deepPurple.withValues(alpha: .25),
              boxShadow: [
                BoxShadow(
                  color: Colors.deepPurple.withValues(alpha: .45),
                  blurRadius: 220,
                  spreadRadius: 90,
                ),
              ],
            ),
          ),
        ),

        //-------------------------------
        // Blue Glow
        //-------------------------------
        Positioned(
          bottom: -200,
          right: -120,
          child: Container(
            width: 420,
            height: 420,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.blue.withValues(alpha: .18),
              boxShadow: [
                BoxShadow(
                  color: Colors.blue.withValues(alpha: .40),
                  blurRadius: 220,
                  spreadRadius: 90,
                ),
              ],
            ),
          ),
        ),

        //-------------------------------
        // Small Purple Light
        //-------------------------------
        Positioned(
          top: 180,
          right: -60,
          child: Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.purpleAccent.withValues(alpha: .15),
              boxShadow: [
                BoxShadow(
                  color: Colors.purpleAccent.withValues(alpha: .35),
                  blurRadius: 130,
                  spreadRadius: 45,
                ),
              ],
            ),
          ),
        ),

        //-------------------------------
        // Soft White Highlight
        //-------------------------------
        Align(
          alignment: const Alignment(0, -.25),
          child: Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  Colors.white.withValues(alpha: .06),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
