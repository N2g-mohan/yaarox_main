import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:flutter/services.dart';
import '../Api_services/auth_service.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {

  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _tokenController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isSendingRequest = false;
  bool _isResetting = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _tokenController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _resetToken;

  Future<void> _requestResetToken() async {
    final usernameOrEmail = _usernameController.text.trim();
    if (usernameOrEmail.isEmpty) {
      _showAlert(
        'Missing field',
        'Enter your username or email to request a reset token.',
      );
      return;
    }

    setState(() => _isSendingRequest = true);

    final response = await AuthService().forgotPassword(
      usernameOrEmail: usernameOrEmail,
    );

    if (!mounted) return;
    setState(() => _isSendingRequest = false);

    if (response.success) {
      final token = response.data?['resetToken']?.toString() ?? '';
      if (token.isNotEmpty) {
        setState(() {
          _resetToken = token;
          _tokenController.text = token;
        });
      }
      _showAlert(
        'Reset Token Created',
        token.isNotEmpty
            ? 'Your reset token has been created. Copy it and use it below to reset your password.'
            : 'A reset token was generated successfully. Use it below to reset your password.',
      );
    } else {
      _showAlert(
        'Request failed',
        response.error ?? 'Could not request reset token.',
      );
    }
  }

  Future<void> _resetPassword() async {
    final resetToken = _tokenController.text.trim();
    final newPassword = _newPasswordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (resetToken.isEmpty || newPassword.isEmpty || confirmPassword.isEmpty) {
      _showAlert(
        'Missing fields',
        'Please fill all fields to reset your password.',
      );
      return;
    }

    if (newPassword != confirmPassword) {
      _showAlert(
        'Password mismatch',
        'New password and confirm password do not match.',
      );
      return;
    }

    if (newPassword.length < 6) {
      _showAlert(
        'Weak password',
        'Password must be at least 6 characters long.',
      );
      return;
    }

    setState(() => _isResetting = true);

    final response = await AuthService().resetPassword(
      resetToken: resetToken,
      newPassword: newPassword,
    );

    if (!mounted) return;
    setState(() => _isResetting = false);

    if (response.success) {
      _showAlert(
        'Success',
        'Password reset successfully. You can now login with the new password.',
      );
      Navigator.pop(context);
    } else {
      _showAlert('Reset failed', response.error ?? 'Could not reset password.');
    }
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
              'OK',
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

  Widget _luxuryTextField({
    required TextEditingController controller,
    required String label,
    required IconData prefixIcon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.midnightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Forgot Password',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                const Text(
                  'Recover your account',
                  style: TextStyle(
                    color: AppColors.midnightTextPrimary,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Request a reset token using your username or email, then use that token to reset your password.',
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
                    color: AppColors.midnightSurface.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: AppColors.midnightBorder),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.30),
                        blurRadius: 28,
                        offset: const Offset(0, 13),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      _luxuryTextField(
                        controller: _usernameController,
                        label: 'Username or Email',
                        prefixIcon: Icons.person_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isSendingRequest
                              ? null
                              : _requestResetToken,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.luxuryPurple,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(17),
                            ),
                          ),
                          child: _isSendingRequest
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                )
                              : const Text(
                                  'Request Reset Token',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ),
                      if (_resetToken != null && _resetToken!.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.midnightSurfaceSoft,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppColors.midnightBorder),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: SelectableText(
                                  _resetToken!,
                                  style: const TextStyle(
                                    color: AppColors.midnightTextPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              IconButton(
                                onPressed: () {
                                  if (_resetToken != null) {
                                    Clipboard.setData(
                                      ClipboardData(text: _resetToken!),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Reset token copied to clipboard',
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(
                                  Icons.copy,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.midnightSurface.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: AppColors.midnightBorder),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.30),
                        blurRadius: 28,
                        offset: const Offset(0, 13),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      _luxuryTextField(
                        controller: _tokenController,
                        label: 'Reset Token',
                        prefixIcon: Icons.vpn_key_outlined,
                        keyboardType: TextInputType.text,
                      ),
                      const SizedBox(height: 16),
                      _luxuryTextField(
                        controller: _newPasswordController,
                        label: 'New Password',
                        prefixIcon: Icons.lock_outline_rounded,
                        obscureText: !_isPasswordVisible,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _isPasswordVisible
                                ? Icons.visibility_rounded
                                : Icons.visibility_off_rounded,
                            color: AppColors.midnightTextSecondary,
                            size: 21,
                          ),
                          onPressed: () => setState(
                            () => _isPasswordVisible = !_isPasswordVisible,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _luxuryTextField(
                        controller: _confirmPasswordController,
                        label: 'Confirm Password',
                        prefixIcon: Icons.lock_outline_rounded,
                        obscureText: !_isConfirmPasswordVisible,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _isConfirmPasswordVisible
                                ? Icons.visibility_rounded
                                : Icons.visibility_off_rounded,
                            color: AppColors.midnightTextSecondary,
                            size: 21,
                          ),
                          onPressed: () => setState(
                            () => _isConfirmPasswordVisible =
                                !_isConfirmPasswordVisible,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isResetting ? null : _resetPassword,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.midnightPurpleSoft,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(17),
                            ),
                          ),
                          child: _isResetting
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                )
                              : const Text(
                                  'Reset Password',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Back to login',
                    style: TextStyle(
                      color: AppColors.midnightPurpleSoft,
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
}
