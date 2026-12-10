import 'dart:async';

import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'firebase_options.dart';

import 'Api_services/auth_service.dart';
import 'Api_services/push_notification_service.dart';
import 'Providers/posts_provider.dart';
import 'Providers/reels_provider.dart';
import 'Providers/upload_status_controller.dart';
import 'Providers/language_provider.dart';
import 'Repositories/feed_cache.dart';
import 'Main_page/home_page.dart';
import 'Login_signup/login_page.dart';
import 'Screens/splash/splash_screen.dart';
import 'l10n/app_localizations.dart';

List<CameraDescription> cameras = [];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    debugPrint('Firebase initialized successfully');
  } catch (e) {
    debugPrint('Firebase initialization error: $e');
  }

  runApp(const YaaroXApp());

  unawaited(_initializeStartupServices());
}

Future<void> _initializeStartupServices() async {
  try {
    await SharedPreferences.getInstance();
  } catch (e) {
    debugPrint('SharedPreferences initialization warning: $e');
  }

  try {
    await PushNotificationService.instance.initialize();
  } catch (e) {
    debugPrint('Push notification initialization warning: $e');
  }

  try {
    cameras = await availableCameras();
  } catch (e) {
    debugPrint('Camera initialization warning: $e');
  }
}

class YaaroXApp extends StatelessWidget {
  const YaaroXApp({super.key});

  @override
  Widget build(BuildContext context) {
    AuthService.onSessionExpired = () {
      unawaited(FeedCache.clearAllCaches());

      final ctx = AuthService.navigatorKey.currentContext;

      if (ctx == null || !Navigator.of(ctx).mounted) return;

      Navigator.of(ctx).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (route) => false,
      );
    };

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => PostsProvider()),
        ChangeNotifierProvider(create: (_) => ReelsProvider()),
        ChangeNotifierProvider.value(value: UploadStatusController.instance),
        ChangeNotifierProvider(
          create: (_) => LanguageProvider()..loadLanguage(),
        ),
      ],
      child: Consumer<LanguageProvider>(
        builder: (context, languageProvider, child) {
          return MaterialApp(
            navigatorKey: AuthService.navigatorKey,
            debugShowCheckedModeBanner: false,
            scrollBehavior: const NoStretchScrollBehavior(),

            locale: languageProvider.locale,

            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],

            supportedLocales: const [
              Locale('en'),
              Locale('hi'),
              Locale.fromSubtags(languageCode: 'hi', scriptCode: 'Latn'),
            ],

            home: const StartupGate(),
          );
        },
      ),
    );
  }
}

class StartupGate extends StatelessWidget {
  const StartupGate({super.key});

  @override
  Widget build(BuildContext context) {
    return const AuthWrapper();
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool? _isLoggedIn;
  bool _splashMinimumDurationElapsed = false;

  Timer? _splashMinimumTimer;

  @override
  void initState() {
    super.initState();

    _checkAuthStatus();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _splashMinimumTimer = Timer(const Duration(milliseconds: 600), () {
        if (!mounted) return;

        setState(() {
          _splashMinimumDurationElapsed = true;
        });
      });
    });
  }

  @override
  void dispose() {
    _splashMinimumTimer?.cancel();
    super.dispose();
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
    if (_isLoggedIn == null || !_splashMinimumDurationElapsed) {
      return const SplashScreen();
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
