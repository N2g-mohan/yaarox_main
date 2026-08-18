import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'animated_logo.dart';
import 'aurora_background.dart';
import 'loading_indicator.dart';
import 'particles.dart';
import 'wave_painter.dart';

class SplashScreen extends StatefulWidget {
  final Widget nextScreen;

  const SplashScreen({super.key, required this.nextScreen});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeController;

  @override
  void initState() {
    super.initState();

    /// Status Bar
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..forward();

    Timer(const Duration(seconds: 3), () {
      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => widget.nextScreen),
      );
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,

      body: FadeTransition(
        opacity: CurvedAnimation(
          parent: _fadeController,
          curve: Curves.easeOut,
        ),

        child: Stack(
          children: [
            //--------------------------------------------------
            // Animated Aurora Background
            //--------------------------------------------------
            const AuroraBackground(),

            //--------------------------------------------------
            // Floating Particles
            //--------------------------------------------------
            const Positioned.fill(
              child: IgnorePointer(child: FloatingParticles()),
            ),

            //--------------------------------------------------
            // Soft Overlay
            //--------------------------------------------------
            IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: .08),
                      Colors.black.withValues(alpha: .22),
                    ],
                  ),
                ),
              ),
            ),

            //--------------------------------------------------
            // Bottom Wave
            //--------------------------------------------------
            const Align(alignment: Alignment.bottomCenter, child: SplashWave()),

            //--------------------------------------------------
            // Main Content
            //--------------------------------------------------
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),

                child: Column(
                  children: [
                    const Spacer(),

                    //--------------------------------------------------
                    // Logo
                    //--------------------------------------------------
                    const AnimatedLogo(),

                    const SizedBox(height: 25),

                    //--------------------------------------------------
                    // Premium Platform Glow
                    //--------------------------------------------------
                    Container(
                      width: 150,
                      height: 14,

                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(100),

                        gradient: LinearGradient(
                          colors: [
                            Colors.deepPurpleAccent.withValues(alpha: .60),
                            Colors.blueAccent.withValues(alpha: .40),
                          ],
                        ),

                        boxShadow: [
                          BoxShadow(
                            color: Colors.deepPurpleAccent.withValues(
                              alpha: .50,
                            ),
                            blurRadius: 35,
                            spreadRadius: 10,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 45),

                    //--------------------------------------------------
                    // App Name
                    //--------------------------------------------------
                    ShaderMask(
                      shaderCallback: (bounds) {
                        return const LinearGradient(
                          colors: [
                            Colors.white,
                            Color(0xffE4D3FF),
                            Color(0xff8A63FF),
                          ],
                        ).createShader(bounds);
                      },

                      child: const Text(
                        "YAAROX",

                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 40,
                          letterSpacing: 8,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    Text(
                      "Adventure • Friends • Explore",

                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .55),
                        fontSize: 14,
                        letterSpacing: 2,
                      ),
                    ),

                    const Spacer(),

                    //--------------------------------------------------
                    // Loader
                    //--------------------------------------------------
                    const LuxuryLoadingIndicator(),

                    const SizedBox(height: 20),

                    Text(
                      "Loading new experiences...",

                      style: TextStyle(
                        color: Colors.white30,
                        fontSize: 12,
                        letterSpacing: 1.5,
                      ),
                    ),

                    const SizedBox(height: 60),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
