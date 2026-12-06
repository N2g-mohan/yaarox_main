import 'dart:math';

import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:intl/intl.dart';

import '../Api_services/auth_service.dart';
import '../Main_page/home_page.dart';

class AccountDeactivationPage extends StatefulWidget {
  const AccountDeactivationPage({super.key});

  @override
  State<AccountDeactivationPage> createState() =>
      _AccountDeactivationPageState();
}

class _AccountDeactivationPageState extends State<AccountDeactivationPage> {
  static const List<String> _wrongPasswordMessages = [
    'No worries—please check your password and try again.',
    'That password did not match. Take a moment and try once more.',
    'Almost there—double-check your password and give it another try.',
  ];

  static const Map<String, String> _reasons = {
    'need_break': 'I need a break from YaaroX.',
    'privacy_concerns': 'Privacy concerns.',
    'too_many_notifications': 'Too many notifications.',
    'account_security': 'I am concerned about my account security.',
    'not_useful': 'I am not finding YaaroX useful.',
    'new_account': 'I want to create a new account.',
    'other': 'Other.',
  };

  final TextEditingController _customReasonController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: const <String>['email'],
    serverClientId:
        '275318000136-v3c0fp178dca3smr8skudeqgc4ctnlld.apps.googleusercontent.com',
  );
  final Random _random = Random();

  String? _selectedReason;
  String? _googleIdToken;
  String? _passwordError;
  String? _passwordEmpathyMessage;
  int? _lastWrongPasswordMessageIndex;
  Map<String, dynamic>? _status;
  bool _isLoadingStatus = true;
  bool _isSubmitting = false;
  bool _confirmed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _customReasonController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _isLoadingStatus = true;
      _error = null;
    });
    final response = await AuthService().getAccountLifecycleStatus();
    if (!mounted) return;
    setState(() {
      _isLoadingStatus = false;
      _status = response.data;
      _error = response.success
          ? response.data == null
                ? 'Unable to load account status.'
                : null
          : response.error;
    });
  }

  Future<void> _verifyWithGoogle() async {
    try {
      await _googleSignIn.signOut();
      final account = await _googleSignIn.signIn();
      if (!mounted || account == null) return;
      final authentication = await account.authentication;
      if (!mounted) return;
      final token = authentication.idToken;
      if (token == null || token.isEmpty) {
        setState(() => _error = 'Google verification token was unavailable.');
        return;
      }
      setState(() {
        _googleIdToken = token;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Google verification failed: $error');
    }
  }

  Future<void> _confirmAndDeactivate() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoalSurface,
        title: const Text(
          'Deactivate your account?',
          style: TextStyle(color: AppColors.charcoalTextPrimary),
        ),
        content: const Text(
          'Your profile and public content will be hidden. Your chats and account data will be preserved and restored if you reactivate.',
          style: TextStyle(
            color: AppColors.charcoalTextSecondary,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Go back'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.charcoalDanger,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Deactivate account'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    final response = await AuthService().deactivateAccount(
      reason: _selectedReason!,
      customReason: _selectedReason == 'other'
          ? _customReasonController.text.trim()
          : null,
      password: _status?['hasPassword'] == true
          ? _passwordController.text
          : null,
      googleIdToken: _status?['hasPassword'] == true ? null : _googleIdToken,
    );
    if (!mounted) return;
    if (!response.success) {
      setState(() {
        _isSubmitting = false;
        if (response.data?['code'] == 'INVALID_PASSWORD') {
          _passwordError = 'You entered the wrong password. Please try again.';
          _passwordEmpathyMessage = _nextWrongPasswordMessage();
          _error = null;
        } else {
          _passwordError = null;
          _passwordEmpathyMessage = null;
          _error = response.error;
        }
      });
      if (response.data?['code'] == 'DEACTIVATION_COOLDOWN') {
        await _loadStatus();
      }
      return;
    }

    final logout = await AuthService().logout();
    if (!logout.success && mounted) {
      setState(() {
        _isSubmitting = false;
        _error =
            'Account deactivated, but local sign-out failed. ${logout.error}';
      });
    }
  }

  int get _cooldownRemainingMs {
    final value = _status?['cooldownRemainingMs'];
    if (value is num) return value.toInt();
    final date = DateTime.tryParse(
      _status?['nextDeactivationAllowedAt']?.toString() ?? '',
    );
    return date == null
        ? 0
        : date
              .difference(DateTime.now())
              .inMilliseconds
              .clamp(0, 1 << 62)
              .toInt();
  }

  bool get _hasIdentityVerification {
    if (_status?['hasPassword'] == true) {
      return _passwordController.text.isNotEmpty;
    }
    return _status?['hasGoogleIdentity'] == true &&
        (_googleIdToken?.isNotEmpty ?? false);
  }

  bool get _canSubmit =>
      !_isLoadingStatus &&
      !_isSubmitting &&
      _cooldownRemainingMs == 0 &&
      _selectedReason != null &&
      (_selectedReason != 'other' ||
          _customReasonController.text.trim().isNotEmpty) &&
      _hasIdentityVerification &&
      _confirmed;

  String _formatDate(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null
        ? '—'
        : DateFormat('d MMM yyyy, h:mm a').format(date.toLocal());
  }

  String _nextWrongPasswordMessage() {
    var index = _random.nextInt(_wrongPasswordMessages.length);
    final previousIndex = _lastWrongPasswordMessageIndex;
    if (index == previousIndex) {
      index =
          (index + 1 + _random.nextInt(_wrongPasswordMessages.length - 1)) %
          _wrongPasswordMessages.length;
    }
    _lastWrongPasswordMessageIndex = index;
    return _wrongPasswordMessages[index];
  }

  Widget _buildError() {
    final error = _error;
    if (error == null || error.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.charcoalDanger.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.charcoalDanger.withValues(alpha: 0.35),
        ),
      ),
      child: Text(
        error,
        style: const TextStyle(color: AppColors.charcoalDanger),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cooldown = _cooldownRemainingMs;
    return Scaffold(
      backgroundColor: AppColors.charcoalBackground,
      appBar: AppBar(
        backgroundColor: AppColors.charcoalBackground,
        foregroundColor: AppColors.charcoalTextPrimary,
        title: const Text('Deactivate account'),
      ),
      body: _isLoadingStatus
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.charcoalGold),
            )
          : _status == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildError(),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _loadStatus,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadStatus,
              color: AppColors.charcoalGold,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.charcoalSurface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: AppColors.charcoalGold.withValues(alpha: 0.2),
                      ),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Take a break from YaaroX',
                          style: TextStyle(
                            color: AppColors.charcoalTextPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 10),
                        Text(
                          'Your profile, posts, reels and public activity will be hidden. Your messages and account data are kept, not deleted. Sign in again whenever you are ready to reactivate.',
                          style: TextStyle(
                            color: AppColors.charcoalTextSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (cooldown > 0) ...[
                    _buildError(),
                    const SizedBox(height: 12),
                    Text(
                      'You can deactivate again after ${_formatDate(_status?['nextDeactivationAllowedAt'])}.',
                      style: const TextStyle(
                        color: AppColors.charcoalDanger,
                        height: 1.4,
                      ),
                    ),
                  ] else ...[
                    const Text(
                      'Why are you deactivating?',
                      style: TextStyle(
                        color: AppColors.charcoalTextPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    RadioGroup<String>(
                      groupValue: _selectedReason,
                      onChanged: (value) {
                        if (_isSubmitting) return;
                        setState(() {
                          _selectedReason = value;
                          _error = null;
                        });
                      },
                      child: Column(
                        children: _reasons.entries
                            .map(
                              (entry) => RadioListTile<String>(
                                value: entry.key,
                                activeColor: AppColors.charcoalGold,
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  entry.value,
                                  style: const TextStyle(
                                    color: AppColors.charcoalTextPrimary,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    if (_selectedReason == 'other') ...[
                      const SizedBox(height: 4),
                      TextField(
                        controller: _customReasonController,
                        maxLength: 500,
                        minLines: 2,
                        maxLines: 4,
                        style: const TextStyle(
                          color: AppColors.charcoalTextPrimary,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Tell us why (required)',
                          labelStyle: TextStyle(
                            color: AppColors.charcoalTextSecondary,
                          ),
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                    const SizedBox(height: 14),
                    const Text(
                      'Verify it is you',
                      style: TextStyle(
                        color: AppColors.charcoalTextPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_status?['hasPassword'] == true) ...[
                      TextField(
                        controller: _passwordController,
                        obscureText: true,
                        style: const TextStyle(
                          color: AppColors.charcoalTextPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Current password',
                          labelStyle: TextStyle(
                            color: AppColors.charcoalTextSecondary,
                          ),
                          border: OutlineInputBorder(),
                          errorText: _passwordError,
                        ),
                        onChanged: (_) => setState(() {
                          _passwordError = null;
                          _passwordEmpathyMessage = null;
                          _error = null;
                        }),
                      ),
                      if (_passwordEmpathyMessage != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            _passwordEmpathyMessage!,
                            style: const TextStyle(
                              color: AppColors.charcoalTextSecondary,
                              height: 1.4,
                            ),
                          ),
                        ),
                    ] else if (_status?['hasGoogleIdentity'] == true)
                      OutlinedButton.icon(
                        onPressed: _isSubmitting ? null : _verifyWithGoogle,
                        icon: const Icon(Icons.g_mobiledata_rounded),
                        label: Text(
                          _googleIdToken == null
                              ? 'Verify with Google'
                              : 'Google account verified',
                        ),
                      )
                    else
                      const Text(
                        'No supported verification method is available for this account.',
                        style: TextStyle(color: AppColors.charcoalDanger),
                      ),
                    const SizedBox(height: 14),
                    CheckboxListTile(
                      value: _confirmed,
                      onChanged: _isSubmitting
                          ? null
                          : (value) =>
                                setState(() => _confirmed = value == true),
                      activeColor: AppColors.charcoalGold,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        'I understand my account will be hidden until I reactivate it.',
                        style: TextStyle(
                          color: AppColors.charcoalTextSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildError(),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _canSubmit ? _confirmAndDeactivate : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.charcoalDanger,
                          disabledBackgroundColor: AppColors.charcoalDanger
                              .withValues(alpha: 0.3),
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Continue to final confirmation'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class AccountReactivationPage extends StatefulWidget {
  const AccountReactivationPage({super.key});

  @override
  State<AccountReactivationPage> createState() =>
      _AccountReactivationPageState();
}

class _AccountReactivationPageState extends State<AccountReactivationPage> {
  bool _isSubmitting = false;
  String? _error;

  Future<void> _reactivate() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoalSurface,
        title: const Text(
          'Reactivate your account?',
          style: TextStyle(color: AppColors.charcoalTextPrimary),
        ),
        content: const Text(
          'Your profile and preserved content will become visible again.',
          style: TextStyle(color: AppColors.charcoalTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Reactivate'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    final response = await AuthService().reactivateAccount();
    if (!mounted) return;
    if (!response.success) {
      setState(() {
        _isSubmitting = false;
        _error = response.error;
      });
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomePage()),
      (_) => false,
    );
  }

  Future<void> _signOut() async {
    await AuthService().logout();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.charcoalBackground,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 460),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.charcoalSurface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppColors.charcoalGold.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.pause_circle_outline_rounded,
                    color: AppColors.charcoalGold,
                    size: 56,
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Your account is deactivated',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.charcoalTextPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Your profile and content are hidden. Reactivate to restore your account and continue using YaaroX.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.charcoalTextSecondary,
                      height: 1.5,
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 18),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.charcoalDanger),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _isSubmitting ? null : _reactivate,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.charcoalGold,
                        foregroundColor: AppColors.charcoalBackground,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.charcoalBackground,
                              ),
                            )
                          : const Text('Reactivate my account'),
                    ),
                  ),
                  TextButton(
                    onPressed: _isSubmitting ? null : _signOut,
                    child: const Text(
                      'Log out',
                      style: TextStyle(color: AppColors.charcoalTextSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
