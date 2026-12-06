import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class ReelEditorPage extends StatefulWidget {
  final Map<String, dynamic>? reel;

  const ReelEditorPage({super.key, this.reel});

  @override
  State<ReelEditorPage> createState() => _ReelEditorPageState();
}

class _ReelEditorPageState extends State<ReelEditorPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.reelEditorBackgroundDeepNavy,
      body: Stack(
        children: [
          // Background Gradient
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.reelEditorAccentDeepBlue,
                  AppColors.reelEditorAccentDarkBlue,
                  AppColors.reelEditorBackgroundDeepNavy,
                ],
              ),
            ),
          ),

          // Glow Effects
          Positioned(
            top: -120,
            right: -80,
            child: _glow(AppColors.reelEditorAccentBlueShade2, 220),
          ),
          Positioned(
            bottom: -120,
            left: -90,
            child: _glow(AppColors.reelEditorAccentBlueShade1, 220),
          ),

          SafeArea(
            child: Column(
              children: [
                _buildHeader(),

                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(32),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(28),
                              color: Colors.white.withValues(alpha: .08),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: .12),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: .25),
                                  blurRadius: 30,
                                  offset: const Offset(0, 20),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  height: 90,
                                  width: 90,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      colors: [
                                        AppColors.reelEditorAccentBlueShade2,
                                        AppColors.reelEditorAccentBlueShade1,
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(
                                          0xff7B61FF,
                                        ).withValues(alpha: .45),
                                        blurRadius: 30,
                                        spreadRadius: 2,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.movie_creation_rounded,
                                    color: Colors.white,
                                    size: 42,
                                  ),
                                ),

                                const SizedBox(height: 28),

                                const Text(
                                  "Reel Editor",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: .5,
                                  ),
                                ),

                                const SizedBox(height: 14),

                                Text(
                                  "Advanced editing tools are currently under development.\nThey'll be available in a future update.",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: .72),
                                    fontSize: 15,
                                    height: 1.6,
                                  ),
                                ),

                                const SizedBox(height: 28),

                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(100),
                                    color: const Color(
                                      0xff7B61FF,
                                    ).withValues(alpha: .18),
                                    border: Border.all(
                                      color: const Color(
                                        0xff7B61FF,
                                      ).withValues(alpha: .35),
                                    ),
                                  ),
                                  child: const Text(
                                    "🚀 Coming Soon",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.pop(context),
            child: Ink(
              height: 46,
              width: 46,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withValues(alpha: .12)),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),

          const SizedBox(width: 18),

          const Expanded(
            child: Text(
              "Reel Editor",
              style: TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _glow(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: .28),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: .45),
            blurRadius: 100,
            spreadRadius: 40,
          ),
        ],
      ),
    );
  }
}
