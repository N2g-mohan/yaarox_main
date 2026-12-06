import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../Api_services/auth_service.dart';
import '../Main_page/home_page.dart';
import 'signup_page.dart';
import 'forgot_password_page.dart';
import 'package:provider/provider.dart';
import '../Providers/language_provider.dart';
import '../l10n/app_localizations.dart';
import '../Screens/account_lifecycle_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {

  final TextEditingController userIdController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: const <String>['email'],
    serverClientId:
        '275318000136-v3c0fp178dca3smr8skudeqgc4ctnlld.apps.googleusercontent.com',
  );

  bool isPasswordVisible = false;
  bool isNotRobot = false;
  bool _isLoggingIn = false;
  bool _isSelectingGoogleAccount = false;

  @override
  void dispose() {
    userIdController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  void _continueAfterLogin({bool isDeactivated = false}) {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) =>
            isDeactivated ? const AccountReactivationPage() : const HomePage(),
      ),
      (route) => false,
    );
  }

  /// Existing login API logic
  Future<void> _loginUser() async {
    final username = userIdController.text.trim();
    final password = passwordController.text.trim();

    if (username.isEmpty || password.isEmpty) {
      _showAlert(
        AppLocalizations.of(context)!.missingFields,
        AppLocalizations.of(context)!.pleaseFillUsernamePassword,
      );
      return;
    }

    if (!isNotRobot) {
      _showAlert(
        AppLocalizations.of(context)!.captchaRequired,
        AppLocalizations.of(context)!.pleaseConfirmNotRobot,
      );
      return;
    }

    setState(() => _isLoggingIn = true);

    try {
      final authService = AuthService();
      final response = await authService.login(
        username: username,
        password: password,
      );

      if (!mounted) return;

      if (response.success) {
        _continueAfterLogin(
          isDeactivated: response.data?['accountStatus'] == 'deactivated',
        );
      } else {
        if (response.error != null &&
            response.error!.contains('Google Sign-In')) {
          _showGoogleOnlyLoginDialog(context, message: response.error!);
        } else {
          _showAlert(
            AppLocalizations.of(context)!.loginFailed,
            response.error ??
                AppLocalizations.of(context)!.wrongUsernameOrPassword,
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      _showAlert(
        AppLocalizations.of(context)!.error,
        AppLocalizations.of(context)!.internetConnectionNotAvailable,
      );
    } finally {
      if (mounted) {
        setState(() => _isLoggingIn = false);
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isSelectingGoogleAccount) return;

    setState(() => _isSelectingGoogleAccount = true);

    try {
      await _googleSignIn.signOut();
      final GoogleSignInAccount? account = await _googleSignIn.signIn();

      if (!mounted || account == null) return;

      final GoogleSignInAuthentication auth = await account.authentication;
      final String? idToken = auth.idToken;

      if (idToken == null || idToken.isEmpty) {
        _showAlert(
          'Google Sign-In',
          'Could not obtain Google authentication token.',
        );
        return;
      }

      final authService = AuthService();
      final response = await authService.googleAuth(idToken: idToken);

      if (!mounted) return;

      if (response.success) {
        final responseUser = response.data?['user'];
        final accountStatus = responseUser is Map
            ? responseUser['accountStatus']?.toString()
            : null;
        if (accountStatus == 'deactivated') {
          _continueAfterLogin(isDeactivated: true);
        } else if (response.data != null &&
            response.data!['offerPasswordSetup'] == true) {
          _showPasswordSetupDialog(context);
        } else {
          _continueAfterLogin();
        }
      } else if (response.data != null &&
          response.data!['requiresLinking'] == true) {
        final email = response.data!['email'] ?? account.email;
        _showAccountLinkingDialog(context, email: email, idToken: idToken);
      } else {
        _showAlert(
          'Google Sign-In Failed',
          response.error ?? 'Authentication failed.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      _showAlert('Google Sign-In', 'Google Sign-In error: $e');
    } finally {
      if (mounted) {
        setState(() => _isSelectingGoogleAccount = false);
      }
    }
  }

  void _showAccountLinkingDialog(
    BuildContext context, {
    required String email,
    required String idToken,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.midnightSurfaceSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppColors.midnightBorder),
        ),
        title: const Text(
          'Account Already Exists',
          style: TextStyle(
            color: AppColors.midnightTextPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'An account already exists with $email. Would you like to link your Google account for faster login?',
          style: const TextStyle(
            color: AppColors.midnightTextSecondary,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.midnightTextSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.luxuryPurple,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () async {
              Navigator.pop(dialogContext);
              final authService = AuthService();
              final response = await authService.linkGoogleAccount(
                idToken: idToken,
              );

              if (!mounted) return;
              if (response.success) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const HomePage()),
                  (route) => false,
                );
              } else {
                _showAlert(
                  'Linking Failed',
                  response.error ?? 'Failed to link account.',
                );
              }
            },
            child: const Text(
              'Link Google Account',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showPasswordSetupDialog(BuildContext context) {
    final pwdController = TextEditingController();
    String? pwdError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.midnightSurfaceSoft,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: AppColors.midnightBorder),
          ),
          title: const Text(
            'Your YaaroX account is ready',
            style: TextStyle(
              color: AppColors.midnightTextPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Would you like to set a password for backup login?',
                style: TextStyle(
                  color: AppColors.midnightTextSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: pwdController,
                obscureText: true,
                style: const TextStyle(color: AppColors.midnightTextPrimary),
                decoration: InputDecoration(
                  labelText: 'New Password',
                  labelStyle: const TextStyle(
                    color: AppColors.midnightTextSecondary,
                  ),
                  errorText: pwdError,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const HomePage()),
                  (route) => false,
                );
              },
              child: const Text(
                'Skip for Now',
                style: TextStyle(color: AppColors.midnightTextSecondary),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.luxuryPurple,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                final password = pwdController.text.trim();
                final authService = AuthService();
                final res = await authService.setupPassword(password: password);

                if (!mounted) return;
                if (res.success) {
                  Navigator.pop(dialogContext);
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (context) => const HomePage()),
                    (route) => false,
                  );
                } else {
                  setDialogState(() {
                    pwdError = res.error ?? 'Failed to set password.';
                  });
                }
              },
              child: const Text(
                'Set Password',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showGoogleOnlyLoginDialog(
    BuildContext context, {
    required String message,
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.midnightSurfaceSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppColors.midnightBorder),
        ),
        title: const Text(
          'Google-Only Account',
          style: TextStyle(
            color: AppColors.midnightTextPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(
            color: AppColors.midnightTextSecondary,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ForgotPasswordPage(),
                ),
              );
            },
            child: const Text(
              'Forgot Password',
              style: TextStyle(color: AppColors.midnightTextSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.luxuryPurple,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              Navigator.pop(dialogContext);
              _handleGoogleSignIn();
            },
            child: const Text(
              'Continue with Google',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openZohoOption() {
    _showAlert(
      AppLocalizations.of(context)!.zohoSignIn,
      AppLocalizations.of(context)!.zohoOptionReadyMessage,
    );
  }

  void _showLanguageSelector() {
    final languageProvider = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.midnightSurfaceSoft,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final currentLocale = languageProvider.locale;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Language',
                  style: TextStyle(
                    color: AppColors.midnightTextPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 18),

                // English
                ListTile(
                  title: const Text(
                    'English',
                    style: TextStyle(
                      color: AppColors.midnightTextPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  trailing: currentLocale.languageCode == 'en'
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.midnightPurpleSoft,
                        )
                      : null,
                  onTap: () async {
                    await languageProvider.changeLanguage('en');

                    if (sheetContext.mounted) {
                      Navigator.pop(sheetContext);
                    }
                  },
                ),

                // Hindi
                ListTile(
                  title: const Text(
                    'हिन्दी',
                    style: TextStyle(
                      color: AppColors.midnightTextPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  trailing:
                      currentLocale.languageCode == 'hi' &&
                          currentLocale.scriptCode != 'Latn'
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.midnightPurpleSoft,
                        )
                      : null,
                  onTap: () async {
                    await languageProvider.changeLanguage('hi');

                    if (sheetContext.mounted) {
                      Navigator.pop(sheetContext);
                    }
                  },
                ),

                // Hinglish
                ListTile(
                  title: const Text(
                    'Hinglish',
                    style: TextStyle(
                      color: AppColors.midnightTextPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text(
                    'Hindi in English letters',
                    style: TextStyle(
                      color: AppColors.midnightTextSecondary,
                      fontSize: 12,
                    ),
                  ),
                  trailing:
                      currentLocale.languageCode == 'hi' &&
                          currentLocale.scriptCode == 'Latn'
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.midnightPurpleSoft,
                        )
                      : null,
                  onTap: () async {
                    await languageProvider.changeLanguage('hi_Latn');

                    if (sheetContext.mounted) {
                      Navigator.pop(sheetContext);
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _luxuryTextField({
    required TextEditingController controller,
    required String label,
    required IconData prefixIcon,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffixIcon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.midnightSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.midnightBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        style: const TextStyle(
          color: AppColors.midnightTextPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        cursorColor: AppColors.midnightPurpleSoft,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(
            color: AppColors.midnightTextSecondary,
            fontSize: 13,
          ),
          floatingLabelStyle: const TextStyle(
            color: AppColors.midnightPurpleSoft,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
          prefixIcon: Icon(
            prefixIcon,
            color: AppColors.midnightPurpleSoft,
            size: 21,
          ),
          suffixIcon: suffixIcon,
          filled: true,
          fillColor: Colors.transparent,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(
              color: AppColors.luxuryPurple,
              width: 1.3,
            ),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _socialButton({
    required String title,
    required Widget icon,
    required VoidCallback onTap,
    bool loading = false,
  }) {
    return Expanded(
      child: Material(
        color: AppColors.midnightSurface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: loading ? null : onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.midnightBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.20),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (loading)
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.3,
                      color: AppColors.midnightPurpleSoft,
                    ),
                  )
                else
                  SizedBox(width: 26, height: 26, child: icon),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.midnightTextPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAlert(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.midnightSurfaceSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppColors.midnightBorder),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: AppColors.midnightTextPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(
            color: AppColors.midnightTextSecondary,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              AppLocalizations.of(context)!.ok,
              style: TextStyle(
                color: AppColors.midnightPurpleSoft,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ScrollConfiguration(
      behavior: const _NoStretchScrollBehavior(),
      child: Scaffold(
        backgroundColor: AppColors.midnightBackground,
        body: Stack(
          children: [
            const Positioned(
              top: -110,
              right: -90,
              child: _GlowOrb(size: 260, color: AppColors.loginAccentOverlayIndigo),
            ),
            const Positioned(
              bottom: 90,
              left: -120,
              child: _GlowOrb(size: 250, color: AppColors.loginGlowOverlayGold),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                    child: Row(
                      children: [
                        Material(
                          color: AppColors.midnightSurface,
                          borderRadius: BorderRadius.circular(15),
                          child: InkWell(
                            onTap: () {
                              if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              }
                            },
                            borderRadius: BorderRadius.circular(15),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                  color: AppColors.midnightBorder,
                                ),
                              ),
                              child: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: AppColors.midnightTextPrimary,
                                size: 19,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 13),
                        Text(
                          l10n.login,
                          style: const TextStyle(
                            color: AppColors.midnightTextPrimary,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 58,
                                    height: 58,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          AppColors.luxuryPurple,
                                          AppColors.midnightPurpleSoft,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(19),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppColors.luxuryPurple
                                              .withValues(alpha: 0.35),
                                          blurRadius: 24,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.lock_person_rounded,
                                      color: Colors.white,
                                      size: 29,
                                    ),
                                  ),

                                  Material(
                                    color: AppColors.midnightSurface,
                                    borderRadius: BorderRadius.circular(15),
                                    child: InkWell(
                                      onTap: _showLanguageSelector,
                                      borderRadius: BorderRadius.circular(15),
                                      child: Container(
                                        height: 48,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 13,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            15,
                                          ),
                                          border: Border.all(
                                            color: AppColors.midnightBorder,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.language_rounded,
                                              color:
                                                  AppColors.midnightPurpleSoft,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 7),
                                            Text(
                                              () {
                                                final locale = context
                                                    .watch<LanguageProvider>()
                                                    .locale;

                                                if (locale.languageCode ==
                                                        'hi' &&
                                                    locale.scriptCode ==
                                                        'Latn') {
                                                  return 'Hinglish';
                                                }

                                                if (locale.languageCode ==
                                                    'hi') {
                                                  return 'हिन्दी';
                                                }

                                                return 'English';
                                              }(),
                                              style: const TextStyle(
                                                color: AppColors
                                                    .midnightTextPrimary,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(
                                              Icons.keyboard_arrow_down_rounded,
                                              color: AppColors
                                                  .midnightTextSecondary,
                                              size: 18,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              Text(
                                l10n.welcomeBack,
                                style: const TextStyle(
                                  color: AppColors.midnightTextPrimary,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.8,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                l10n.signInToContinue,
                                style: const TextStyle(
                                  color: AppColors.midnightTextSecondary,
                                  fontSize: 13.5,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 28),

                              Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: AppColors.midnightSurface.withValues(
                                    alpha: 0.90,
                                  ),
                                  borderRadius: BorderRadius.circular(26),
                                  border: Border.all(
                                    color: AppColors.midnightBorder,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.30,
                                      ),
                                      blurRadius: 28,
                                      offset: const Offset(0, 13),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  children: [
                                    _luxuryTextField(
                                      controller: userIdController,
                                      label: AppLocalizations.of(
                                        context,
                                      )!.usernameEmailPhone,
                                      prefixIcon: Icons.person_outline_rounded,
                                      keyboardType: TextInputType.emailAddress,
                                    ),
                                    const SizedBox(height: 16),
                                    _luxuryTextField(
                                      controller: passwordController,
                                      label: AppLocalizations.of(
                                        context,
                                      )!.password,
                                      prefixIcon: Icons.lock_outline_rounded,
                                      obscureText: !isPasswordVisible,
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          isPasswordVisible
                                              ? Icons.visibility_rounded
                                              : Icons.visibility_off_rounded,
                                          color:
                                              AppColors.midnightTextSecondary,
                                          size: 21,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            isPasswordVisible =
                                                !isPasswordVisible;
                                          });
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  const ForgotPasswordPage(),
                                            ),
                                          );
                                        },
                                        child: Text(
                                          l10n.forgotPassword,
                                          style: TextStyle(
                                            color: AppColors.midnightPurpleSoft,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.midnightSurfaceSoft,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: AppColors.midnightBorder,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Checkbox(
                                            value: isNotRobot,
                                            activeColor: AppColors.luxuryPurple,
                                            checkColor: Colors.white,
                                            side: const BorderSide(
                                              color: AppColors
                                                  .midnightTextSecondary,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                            ),
                                            onChanged: (value) {
                                              setState(() {
                                                isNotRobot = value ?? false;
                                              });
                                            },
                                          ),
                                          Expanded(
                                            child: Text(
                                              l10n.iAmNotRobot,
                                              style: TextStyle(
                                                color: AppColors
                                                    .midnightTextPrimary,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            Icons.verified_user_outlined,
                                            color: AppColors.midnightGold,
                                            size: 22,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 54,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [
                                              AppColors.luxuryPurple,
                                              AppColors.midnightPurpleSoft,
                                            ],
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            17,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppColors.luxuryPurple
                                                  .withValues(alpha: 0.30),
                                              blurRadius: 20,
                                              offset: const Offset(0, 9),
                                            ),
                                          ],
                                        ),
                                        child: ElevatedButton(
                                          onPressed: _isLoggingIn
                                              ? null
                                              : _loginUser,
                                          style: ElevatedButton.styleFrom(
                                            elevation: 0,
                                            backgroundColor: Colors.transparent,
                                            disabledBackgroundColor:
                                                Colors.transparent,
                                            shadowColor: Colors.transparent,
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(17),
                                            ),
                                          ),
                                          child: _isLoggingIn
                                              ? const SizedBox(
                                                  width: 24,
                                                  height: 24,
                                                  child:
                                                      CircularProgressIndicator(
                                                        color: Colors.white,
                                                        strokeWidth: 2.5,
                                                      ),
                                                )
                                              : Text(
                                                  l10n.login,
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 52,
                                      child: OutlinedButton(
                                        onPressed: () {
                                          Navigator.pushAndRemoveUntil(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  const HomePage(),
                                            ),
                                            (route) => false,
                                          );
                                        },
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              AppColors.midnightTextPrimary,
                                          side: const BorderSide(
                                            color: AppColors.midnightBorder,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              17,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          l10n.skipForNow,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 24),
                              Row(
                                children: [
                                  Expanded(
                                    child: Divider(
                                      color: AppColors.midnightBorder,
                                    ),
                                  ),
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      l10n.google,
                                      style: TextStyle(
                                        color: AppColors.midnightTextSecondary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      color: AppColors.midnightBorder,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),

                              Row(
                                children: [
                                  _socialButton(
                                    title: l10n.google,
                                    loading: _isSelectingGoogleAccount,
                                    onTap: _handleGoogleSignIn,
                                    icon: Image.asset(
                                      'assets/images/google_icon.png',
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  _socialButton(
                                    title: l10n.zoho,
                                    onTap: _openZohoOption,
                                    icon: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                      alignment: Alignment.center,
                                      child: const Text(
                                        'Z',
                                        style: TextStyle(
                                          color: AppColors.loginTextRed,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 28),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      l10n.dontHaveAccount,
                                      style: TextStyle(
                                        color: AppColors.midnightTextSecondary,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              const RegisterPage(),
                                        ),
                                      );
                                    },
                                    child: Text(
                                      l10n.registerNow,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.midnightPurpleSoft,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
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
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final double size;
  final Color color;

  const _GlowOrb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          boxShadow: [
            BoxShadow(color: color, blurRadius: 105, spreadRadius: 34),
          ],
        ),
      ),
    );
  }
}

class _NoStretchScrollBehavior extends MaterialScrollBehavior {
  const _NoStretchScrollBehavior();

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
