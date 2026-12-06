import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:flutter/gestures.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../Api_services/auth_service.dart';
import '../Main_page/home_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {

  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isRegistering = false;
  bool _isSelectingGoogleAccount = false;

  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: const <String>['email'],
    serverClientId:
        '275318000136-v3c0fp178dca3smr8skudeqgc4ctnlld.apps.googleusercontent.com',
  );

  String? _usernameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;

  final FocusNode _passwordFocusNode = FocusNode();
  bool _isPasswordFocused = false;

  @override
  void initState() {
    super.initState();
    _passwordFocusNode.addListener(() {
      setState(() {
        _isPasswordFocused = _passwordFocusNode.hasFocus;
      });
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  String? _validatePasswordPolicy(String password) {
    if (password.length < 8 || password.length > 15) {
      return "Password 8 se 15 characters ke beech honi chahiye.";
    }
    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return "Password me kam se kam 1 lowercase letter (a-z) hona chahiye.";
    }
    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return "Password me kam se kam 1 number (0-9) hona chahiye.";
    }
    if (!RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) {
      return "Password me kam se kam 1 special character (!@#...) hona chahiye.";
    }
    final lower = password.toLowerCase();
    const commonPatterns = [
      'password',
      'p@ssword',
      'qwerty',
      'admin',
      'welcome',
      'letmein',
      'iloveyou',
      'yaarox',
      '12345678',
      '87654321',
      'abcdefgh',
      'pass1234',
    ];
    if (commonPatterns.any((pattern) => lower.contains(pattern))) {
      return "Yeh password zyaada common / aasaan hai aur allowed nahi hai.";
    }
    if (RegExp(r'(.)\1{3,}').hasMatch(password)) {
      return "Password me repeated characters (jaise 0000, 1111, aaaa) allowed nahi hain.";
    }
    if (lower.length >= 4) {
      int asc = 1;
      int desc = 1;
      for (int i = 1; i < lower.length; i++) {
        final prev = lower.codeUnitAt(i - 1);
        final curr = lower.codeUnitAt(i);
        final isPrevAlphaNum =
            (prev >= 48 && prev <= 57) || (prev >= 97 && prev <= 122);
        final isCurrAlphaNum =
            (curr >= 48 && curr <= 57) || (curr >= 97 && curr <= 122);
        if (isPrevAlphaNum && isCurrAlphaNum) {
          if (curr == prev + 1) {
            asc++;
          } else {
            asc = 1;
          }
          if (curr == prev - 1) {
            desc++;
          } else {
            desc = 1;
          }
        } else {
          asc = 1;
          desc = 1;
        }
        if (asc >= 4 || desc >= 4) {
          return "Password me sequential patterns (jaise 1234, abcd, 8765) allowed nahi hain.";
        }
      }
    }
    return null;
  }

  Widget _luxuryTextField({
    required TextEditingController controller,
    required String label,
    required IconData prefixIcon,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    String? errorText,
    FocusNode? focusNode,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.midnightSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: errorText != null
                  ? Colors.redAccent
                  : AppColors.midnightBorder,
            ),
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
            focusNode: focusNode,
            onChanged: onChanged,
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
                borderSide: BorderSide(
                  color: errorText != null
                      ? Colors.redAccent
                      : AppColors.luxuryPurple,
                  width: 1.3,
                ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.redAccent,
                  size: 15,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    errorText,
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPasswordRulesDropdown() {
    final password = _passwordController.text;

    final hasMinMax = password.length >= 8 && password.length <= 15;
    final hasLower = RegExp(r'[a-z]').hasMatch(password);
    final hasNumber = RegExp(r'[0-9]').hasMatch(password);
    final hasSpecial = RegExp(r'[^a-zA-Z0-9]').hasMatch(password);

    final lower = password.toLowerCase();
    const commonPatterns = [
      'password',
      'p@ssword',
      'qwerty',
      'admin',
      'welcome',
      'letmein',
      'iloveyou',
      'yaarox',
      '12345678',
      '87654321',
      'abcdefgh',
      'pass1234',
    ];
    final isCommon = commonPatterns.any((p) => lower.contains(p));
    final hasRepeated = RegExp(r'(.)\1{3,}').hasMatch(password);

    bool isSequential = false;
    if (lower.length >= 4) {
      int asc = 1;
      int desc = 1;
      for (int i = 1; i < lower.length; i++) {
        final prev = lower.codeUnitAt(i - 1);
        final curr = lower.codeUnitAt(i);
        final isPrevAlphaNum =
            (prev >= 48 && prev <= 57) || (prev >= 97 && prev <= 122);
        final isCurrAlphaNum =
            (curr >= 48 && curr <= 57) || (curr >= 97 && curr <= 122);
        if (isPrevAlphaNum && isCurrAlphaNum) {
          if (curr == prev + 1) {
            asc++;
          } else {
            asc = 1;
          }
          if (curr == prev - 1) {
            desc++;
          } else {
            desc = 1;
          }
        } else {
          asc = 1;
          desc = 1;
        }
        if (asc >= 4 || desc >= 4) {
          isSequential = true;
          break;
        }
      }
    }

    final isPatternSafe = !isCommon && !hasRepeated && !isSequential;

    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.midnightSurfaceSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.luxuryPurple.withValues(alpha: 0.4),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.shield_outlined,
                color: AppColors.midnightPurpleSoft,
                size: 16,
              ),
              SizedBox(width: 6),
              Text(
                'Password Rules / Niyam:',
                style: TextStyle(
                  color: AppColors.midnightPurpleSoft,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _ruleItem('8 - 15 characters long', hasMinMax),
          _ruleItem('At least 1 lowercase letter (a-z)', hasLower),
          _ruleItem('At least 1 number (0-9)', hasNumber),
          _ruleItem('At least 1 special character (!@#...)', hasSpecial),
          _ruleItem(
            'No common or sequential patterns (1234, abcd, 0000)',
            isPatternSafe,
          ),
        ],
      ),
    );
  }

  Widget _ruleItem(String label, bool isSatisfied) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            isSatisfied
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            color: isSatisfied
                ? Colors.greenAccent
                : AppColors.midnightTextSecondary.withValues(alpha: 0.6),
            size: 14,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: isSatisfied
                    ? Colors.greenAccent
                    : AppColors.midnightTextSecondary,
                fontSize: 11.5,
                fontWeight: isSatisfied ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onRegisterPressed() async {
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    final policyError = _validatePasswordPolicy(password);

    setState(() {
      _usernameError = username.isEmpty ? "Username is required" : null;
      _emailError = email.isEmpty ? "Email is required" : null;
      _passwordError = password.isEmpty
          ? "Password is required"
          : (policyError != null
                ? "Yeh password allowed nahi hai. Kripya aisa ya is se milta-julta password use na karein.\n($policyError)"
                : null);
      _confirmPasswordError = confirmPassword.isEmpty
          ? "Please confirm your password"
          : (confirmPassword != password ? "Passwords do not match" : null);
    });

    if (_usernameError != null ||
        _emailError != null ||
        _passwordError != null ||
        _confirmPasswordError != null) {
      return;
    }

    setState(() => _isRegistering = true);

    try {
      final authService = AuthService();
      final response = await authService.signup(
        username: username,
        email: email,
        password: password,
      );

      if (!mounted) return;

      if (response.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text("Registration successful!"),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppColors.midnightSurfaceSoft,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        );
        Navigator.pop(context);
      } else {
        final serverErr = response.error ?? "Server error.";
        setState(() {
          _passwordError =
              "Yeh password allowed nahi hai. Kripya aisa ya is se milta-julta password use na karein.\n($serverErr)";
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Yeh password allowed nahi hai. Kripya aisa ya is se milta-julta password use na karein.\n($serverErr)",
            ),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppColors.midnightSurfaceSoft,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Internet connection not available."),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.midnightSurfaceSoft,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isRegistering = false);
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
        if (response.data != null &&
            response.data!['offerPasswordSetup'] == true) {
          _showPasswordSetupDialog(context);
        } else {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => const HomePage()),
            (route) => false,
          );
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
      if (mounted) setState(() => _isSelectingGoogleAccount = false);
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

  void _openZohoOption() {
    _showAlert(
      'Zoho Sign-Up',
      'Zoho option is ready in the UI. Real Zoho sign-up needs a Zoho OAuth Client ID, redirect URI and backend token verification.',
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
            child: const Text(
              "OK",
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
              bottom: 80,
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
                        const Text(
                          'Register',
                          style: TextStyle(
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
                                      color: AppColors.luxuryPurple.withValues(
                                        alpha: 0.35,
                                      ),
                                      blurRadius: 24,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  color: Colors.white,
                                  size: 29,
                                ),
                              ),
                              const SizedBox(height: 20),
                              const Text(
                                'Create your account',
                                style: TextStyle(
                                  color: AppColors.midnightTextPrimary,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.8,
                                ),
                              ),
                              const SizedBox(height: 7),
                              const Text(
                                'Join the community and start your next journey with a secure account.',
                                style: TextStyle(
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
                                      controller: _usernameController,
                                      label: 'User Name',
                                      prefixIcon: Icons.person_outline_rounded,
                                      errorText: _usernameError,
                                    ),
                                    const SizedBox(height: 16),
                                    _luxuryTextField(
                                      controller: _emailController,
                                      label: 'Email',
                                      prefixIcon: Icons.email_outlined,
                                      keyboardType: TextInputType.emailAddress,
                                      errorText: _emailError,
                                    ),
                                    const SizedBox(height: 16),
                                    _luxuryTextField(
                                      controller: _passwordController,
                                      focusNode: _passwordFocusNode,
                                      onChanged: (_) {
                                        if (_isPasswordFocused) {
                                          setState(() {});
                                        }
                                      },
                                      label: 'Password',
                                      prefixIcon: Icons.lock_outline_rounded,
                                      obscureText: !_isPasswordVisible,
                                      errorText: _passwordError,
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _isPasswordVisible
                                              ? Icons.visibility_rounded
                                              : Icons.visibility_off_rounded,
                                          color:
                                              AppColors.midnightTextSecondary,
                                          size: 21,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            _isPasswordVisible =
                                                !_isPasswordVisible;
                                          });
                                        },
                                      ),
                                    ),
                                    if (_isPasswordFocused)
                                      _buildPasswordRulesDropdown(),
                                    const SizedBox(height: 16),
                                    _luxuryTextField(
                                      controller: _confirmPasswordController,
                                      label: 'Confirm Password',
                                      prefixIcon: Icons.verified_user_outlined,
                                      obscureText: !_isConfirmPasswordVisible,
                                      errorText: _confirmPasswordError,
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _isConfirmPasswordVisible
                                              ? Icons.visibility_rounded
                                              : Icons.visibility_off_rounded,
                                          color:
                                              AppColors.midnightTextSecondary,
                                          size: 21,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            _isConfirmPasswordVisible =
                                                !_isConfirmPasswordVisible;
                                          });
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 20),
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
                                          onPressed: _isRegistering
                                              ? null
                                              : _onRegisterPressed,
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
                                          child: _isRegistering
                                              ? const SizedBox(
                                                  width: 24,
                                                  height: 24,
                                                  child:
                                                      CircularProgressIndicator(
                                                        color: Colors.white,
                                                        strokeWidth: 2.5,
                                                      ),
                                                )
                                              : const Text(
                                                  "Register",
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
                              const Row(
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
                                      "or register with",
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
                              Row(
                                children: [
                                  _socialButton(
                                    title: 'Google',
                                    loading: _isSelectingGoogleAccount,
                                    onTap: _handleGoogleSignIn,
                                    icon: Image.asset(
                                      'assets/images/google_icon.png',
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  _socialButton(
                                    title: 'Zoho',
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
                              Center(
                                child: RichText(
                                  text: TextSpan(
                                    text: 'Already have an account? ',
                                    style: const TextStyle(
                                      color: AppColors.midnightTextSecondary,
                                      fontSize: 13,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: 'Login now',
                                        style: const TextStyle(
                                          color: AppColors.midnightPurpleSoft,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                        ),
                                        recognizer: TapGestureRecognizer()
                                          ..onTap = () {
                                            Navigator.pop(context);
                                          },
                                      ),
                                    ],
                                  ),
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
