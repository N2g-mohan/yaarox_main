import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yaarox_app/theme/app_colors.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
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
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);

    return Scaffold(
      backgroundColor: const Color(0xFF080A12),
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0B0E18),
                    Color(0xFF06070C),
                    Color(0xFF080B14),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: -screenSize.width * 0.74,
            left: -screenSize.width * 0.74,
            child: _buildSplashArc(
              screenSize.width * 1.36,
              const Color(0xFF0E111B),
            ),
          ),
          Positioned(
            top: -screenSize.width * 0.61,
            left: -screenSize.width * 0.61,
            child: _buildSplashArc(
              screenSize.width * 1.08,
              const Color(0xFF090B13),
            ),
          ),
          Positioned(
            right: -screenSize.width * 0.80,
            bottom: -screenSize.width * 0.96,
            child: _buildSplashArc(
              screenSize.width * 1.36,
              const Color(0xFF0E111B),
            ),
          ),
          Positioned(
            right: -screenSize.width * 0.65,
            bottom: -screenSize.width * 0.78,
            child: _buildSplashArc(
              screenSize.width * 1.08,
              const Color(0xFF090B13),
            ),
          ),
          SafeArea(
            child: Center(
              child: Transform.translate(
                offset: Offset(0, -screenSize.height * 0.10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/images/purpleyaaro_transparnt.png',
                        width: 156,
                        height: 156,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                      const SizedBox(height: 12),
                      Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(
                              text: 'YAARO',
                              style: TextStyle(color: Colors.white),
                            ),
                            TextSpan(
                              text: 'X',
                              style: TextStyle(color: AppColors.darkGoldGold),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 4,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(
                              text: 'Create ',
                              style: TextStyle(color: Color(0xFFA8ABB5)),
                            ),
                            TextSpan(
                              text: '•',
                              style: TextStyle(color: AppColors.darkGoldGold),
                            ),
                            const TextSpan(
                              text: ' Challenge ',
                              style: TextStyle(color: Color(0xFFA8ABB5)),
                            ),
                            TextSpan(
                              text: '•',
                              style: TextStyle(color: AppColors.darkGoldGold),
                            ),
                            const TextSpan(
                              text: ' Connect',
                              style: TextStyle(color: Color(0xFFA8ABB5)),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 17,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSplashArc(double diameter, Color color) {
    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.035)),
      ),
    );
  }
}
