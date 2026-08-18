import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'Api_services/auth_service.dart';
import 'Main_page/home_page.dart';
import 'Login_signup/login_page.dart';
import 'Screens/splash/splash_screen.dart';

List<CameraDescription> cameras = [];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize SharedPreferences with error handling
  try {
    await SharedPreferences.getInstance();
  } catch (e) {
    debugPrint('SharedPreferences initialization warning: $e');
  }

  try {
    cameras = await availableCameras();
  } catch (e) {
    debugPrint('Camera initialization warning: $e');
  }

  runApp(const YaaroXApp());
}

class YaaroXApp extends StatelessWidget {
  const YaaroXApp({super.key});

  @override
  Widget build(BuildContext context) {
    AuthService.onSessionExpired = () {
      final ctx = AuthService.navigatorKey.currentContext;
      if (ctx == null || !Navigator.of(ctx).mounted) return;
      Navigator.of(ctx).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (route) => false,
      );
    };

    return MaterialApp(
      navigatorKey: AuthService.navigatorKey,
      debugShowCheckedModeBanner: false,
      scrollBehavior: const NoStretchScrollBehavior(),
      home: const SplashScreen(nextScreen: AuthWrapper()),
    );
  }
}

/// Auth wrapper to check if user is logged in
class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool? _isLoggedIn;

  @override
  void initState() {
    super.initState();
    _checkAuthStatus();
  }

  Future<void> _checkAuthStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');

    if (mounted) {
      setState(() {
        _isLoggedIn = token != null && token.isNotEmpty;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoggedIn == null) {
      // Loading state
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return _isLoggedIn! ? const HomePage() : const LoginPage();
  }
}

class NoStretchScrollBehavior extends MaterialScrollBehavior {
  const NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics();
  }
}
