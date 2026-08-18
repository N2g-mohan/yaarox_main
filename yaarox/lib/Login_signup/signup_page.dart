import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
// import 'package:google_sign_in/google_sign_in.dart';
import '../Api_services/auth_service.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  static const Color _background = Color(0xFF070A13);
  static const Color _surface = Color(0xFF111625);
  static const Color _surfaceSoft = Color(0xFF171D30);
  static const Color _purple = Color(0xFF8B5CF6);
  static const Color _purpleSoft = Color(0xFFA78BFA);
  // static const Color _gold = Color(0xFFF4C86A);
  static const Color _textPrimary = Color(0xFFF8F8FC);
  static const Color _textSecondary = Color(0xFFA7AEC0);
  static const Color _border = Color(0xFF283046);

  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isRegistering = false;
  final bool _isSelectingGoogleAccount = false;

  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  // final GoogleSignIn _googleSignIn = GoogleSignIn(
  //   scopes: const <String>['email'],
  // );

  String? _usernameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Widget _luxuryTextField({
    required TextEditingController controller,
    required String label,
    required IconData prefixIcon,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    String? errorText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: errorText != null ? Colors.redAccent : _border,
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
            obscureText: obscureText,
            keyboardType: keyboardType,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            cursorColor: _purpleSoft,
            decoration: InputDecoration(
              labelText: label,
              labelStyle: const TextStyle(color: _textSecondary, fontSize: 13),
              floatingLabelStyle: const TextStyle(
                color: _purpleSoft,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              prefixIcon: Icon(prefixIcon, color: _purpleSoft, size: 21),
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
                  color: errorText != null ? Colors.redAccent : _purple,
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

  Future<void> _onRegisterPressed() async {
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    setState(() {
      _usernameError = username.isEmpty ? "Username is required" : null;
      _emailError = email.isEmpty ? "Email is required" : null;
      _passwordError = password.isEmpty ? "Password is required" : null;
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
            backgroundColor: _surfaceSoft,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        );
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.error ?? "Server error."),
            behavior: SnackBarBehavior.floating,
            backgroundColor: _surfaceSoft,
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
          backgroundColor: _surfaceSoft,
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

  // Future<void> _selectGoogleAccount() async {
  //   if (_isSelectingGoogleAccount) return;
  //
  //   setState(() => _isSelectingGoogleAccount = true);
  //
  //   try {
  //     await _googleSignIn.signOut();
  //
  //     final GoogleSignInAccount? account = await _googleSignIn.signIn();
  //
  //     if (!mounted || account == null) return;
  //
  //     setState(() {
  //       _emailController.text = account.email;
  //
  //       if (_usernameController.text.trim().isEmpty) {
  //         final suggestedUsername = account.displayName?.trim();
  //         _usernameController.text =
  //             suggestedUsername != null && suggestedUsername.isNotEmpty
  //             ? suggestedUsername
  //             : account.email.split('@').first;
  //       }
  //
  //       _emailError = null;
  //       _usernameError = null;
  //     });
  //
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(
  //         content: Text('${account.email} selected'),
  //         behavior: SnackBarBehavior.floating,
  //         backgroundColor: _surfaceSoft,
  //         shape: RoundedRectangleBorder(
  //           borderRadius: BorderRadius.circular(14),
  //         ),
  //       ),
  //     );
  //   } catch (e) {
  //     if (!mounted) return;
  //     _showAlert(
  //       'Google Sign-In',
  //       'Google account chooser could not be opened. Check Google Sign-In Android configuration.',
  //     );
  //   } finally {
  //     if (mounted) {
  //       setState(() => _isSelectingGoogleAccount = false);
  //     }
  //   }
  // }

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
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: loading ? null : onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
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
                      color: _purpleSoft,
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
                      color: _textPrimary,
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
        backgroundColor: _surfaceSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: _border),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: _textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(color: _textSecondary, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              "OK",
              style: TextStyle(color: _purpleSoft, fontWeight: FontWeight.w700),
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
        backgroundColor: _background,
        body: Stack(
          children: [
            const Positioned(
              top: -110,
              right: -90,
              child: _GlowOrb(size: 260, color: Color(0x338B5CF6)),
            ),
            const Positioned(
              bottom: 80,
              left: -120,
              child: _GlowOrb(size: 250, color: Color(0x22F4C86A)),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                    child: Row(
                      children: [
                        Material(
                          color: _surface,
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
                                border: Border.all(color: _border),
                              ),
                              child: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: _textPrimary,
                                size: 19,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 13),
                        const Text(
                          'Register',
                          style: TextStyle(
                            color: _textPrimary,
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
                                    colors: [_purple, _purpleSoft],
                                  ),
                                  borderRadius: BorderRadius.circular(19),
                                  boxShadow: [
                                    BoxShadow(
                                      color: _purple.withValues(alpha: 0.35),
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
                                  color: _textPrimary,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.8,
                                ),
                              ),
                              const SizedBox(height: 7),
                              const Text(
                                'Join the community and start your next journey with a secure account.',
                                style: TextStyle(
                                  color: _textSecondary,
                                  fontSize: 13.5,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 28),
                              Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: _surface.withValues(alpha: 0.90),
                                  borderRadius: BorderRadius.circular(26),
                                  border: Border.all(color: _border),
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
                                      label: 'Password',
                                      prefixIcon: Icons.lock_outline_rounded,
                                      obscureText: !_isPasswordVisible,
                                      errorText: _passwordError,
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _isPasswordVisible
                                              ? Icons.visibility_rounded
                                              : Icons.visibility_off_rounded,
                                          color: _textSecondary,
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
                                          color: _textSecondary,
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
                                            colors: [_purple, _purpleSoft],
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            17,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: _purple.withValues(
                                                alpha: 0.30,
                                              ),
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
                                  Expanded(child: Divider(color: _border)),
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      "or register with",
                                      style: TextStyle(
                                        color: _textSecondary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Expanded(child: Divider(color: _border)),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  _socialButton(
                                    title: 'Google',
                                    loading: _isSelectingGoogleAccount,
                                    // onTap: _selectGoogleAccount,
                                    onTap: () {},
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
                                          color: Color(0xFFE53935),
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
                                      color: _textSecondary,
                                      fontSize: 13,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: 'Login now',
                                        style: const TextStyle(
                                          color: _purpleSoft,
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
