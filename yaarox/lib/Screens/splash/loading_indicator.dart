import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class LuxuryLoadingIndicator extends StatefulWidget {
  const LuxuryLoadingIndicator({super.key});

  @override
  State<LuxuryLoadingIndicator> createState() => _LuxuryLoadingIndicatorState();
}

class _LuxuryLoadingIndicatorState extends State<LuxuryLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;

  @override
  void initState() {
    super.initState();

    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      height: 8,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(100),
        child: Stack(
          children: [
            /// Background Line
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(100),
              ),
            ),

            /// Moving Glow
            AnimatedBuilder(
              animation: controller,
              builder: (_, __) {
                return Align(
                  alignment: Alignment(controller.value * 2 - 1, 0),
                  child: Container(
                    width: 55,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(100),
                      gradient: const LinearGradient(
                        colors: [
                          AppColors.loadingAccentBlue,
                          AppColors.loadingAccentIndigo,
                          AppColors.loadingAccentPurple,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.deepPurpleAccent.withValues(alpha: .6),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
