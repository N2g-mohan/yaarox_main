import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../Api_services/auth_service.dart';
import '../Login_signup/login_page.dart';
import '../Login_signup/change_password_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const Color _background = Color(0xFF090A0D);
  static const Color _surface = Color(0xFF121318);
  static const Color _surfaceSoft = Color(0xFF181A20);
  static const Color _gold = Color(0xFFD7B46A);
  static const Color _goldSoft = Color(0xFFF0D494);
  static const Color _textPrimary = Color(0xFFF6F2E8);
  static const Color _textSecondary = Color(0xFFA8A8AE);
  static const Color _danger = Color(0xFFFF6B6B);

  String accountType = 'Private account';
  String messagePermission = 'All';
  String likesPermission = 'Friends';
  String tagsPermission = 'Friends';
  String storiesPermission = 'All';
  String postPermission = 'All';

  bool hideFromSearch = false;
  bool hideFromAnywhere = false;
  bool activeStatus = true;
  bool darkMode = true;
  bool pushNotifications = true;
  bool notificationSound = true;
  bool vibration = true;
  bool autoplayVideos = true;
  bool dataSaver = false;
  bool biometricLock = false;
  bool _verificationRequested = false;
  bool _isVerificationRequestLoading = false;

  final Map<int, bool> sectionExpanded = <int, bool>{};

  @override
  void initState() {
    super.initState();
    for (int i = 1; i <= 10; i++) {
      sectionExpanded[i] = i == 1;
    }
    _loadVerificationRequestState();
  }

  Future<void> _logout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('token');
      await prefs.remove('userId');

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
        (route) => false,
      );
    } catch (e) {
      debugPrint('Logout error: $e');
      if (!mounted) return;
      _showMessage('Unable to logout. Please try again.');
    }
  }

  Future<void> _loadVerificationRequestState() async {
    try {
      final profileResponse = await AuthService().getProfile();
      if (!mounted) return;
      if (profileResponse.success && profileResponse.data != null) {
        final status =
            (profileResponse.data!['verificationStatus'] ??
                    profileResponse.data!['status'] ??
                    'none')
                .toString()
                .toLowerCase();
        final isVerified =
            profileResponse.data!['isVerified'] == true || status == 'verified';
        setState(() {
          _verificationRequested = status == 'pending' || isVerified;
        });
        return;
      }
      setState(() {
        _verificationRequested = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _verificationRequested = false;
      });
    }
  }

  Widget _buildVerificationRequestCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surfaceSoft,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _gold.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Verified account request',
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Get a verified badge for better trust and visibility.',
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _goldSoft.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.verified_outlined,
                  color: _goldSoft,
                  size: 24,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _verificationRequested || _isVerificationRequestLoading
                ? null
                : _requestVerification,
            style: FilledButton.styleFrom(
              backgroundColor: _goldSoft,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: _isVerificationRequestLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.black,
                    ),
                  )
                : Text(
                    _verificationRequested
                        ? 'Request submitted'
                        : 'Request verification',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
          ),
          if (_verificationRequested) ...[
            const SizedBox(height: 12),
            const Text(
              'Your request is pending admin review.',
              style: TextStyle(
                color: _textSecondary,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _requestVerification() async {
    if (_verificationRequested || _isVerificationRequestLoading) return;

    setState(() {
      _isVerificationRequestLoading = true;
    });

    final response = await AuthService().requestVerification();

    if (!mounted) return;
    setState(() {
      _isVerificationRequestLoading = false;
    });

    if (response.success) {
      setState(() {
        _verificationRequested = true;
      });
      await _loadVerificationRequestState();
      _showMessage(
        'Verification request submitted. Please wait for admin approval.',
      );
    } else {
      _showMessage(response.error ?? 'Unable to submit verification request.');
    }
  }

  void _showLogoutDialog() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _gold.withValues(alpha: 0.22)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 30,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: _danger.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.logout_rounded, color: _danger),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Logout from account?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'You will need to sign in again to access your account.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textPrimary,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.10),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _logout();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: _danger,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Logout'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: _surfaceSoft,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  void _comingSoon(String title) {
    _showMessage('$title will be available after its page/API is connected.');
  }

  Widget _sectionContainer({
    required int index,
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Widget> children,
  }) {
    final isExpanded = sectionExpanded[index] ?? false;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isExpanded
              ? _gold.withValues(alpha: 0.32)
              : Colors.white.withValues(alpha: 0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  setState(() {
                    sectionExpanded[index] = !isExpanded;
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.all(17),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _gold.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _gold.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Icon(icon, color: _goldSoft, size: 22),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                color: _textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AnimatedRotation(
                        duration: const Duration(milliseconds: 220),
                        turns: isExpanded ? 0.5 : 0,
                        child: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: _textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 240),
              crossFadeState: isExpanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: const SizedBox(width: double.infinity),
              secondChild: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: Column(children: children),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _clickableTile(
    String title, {
    String? subtitle,
    IconData icon = Icons.arrow_forward_ios_rounded,
    VoidCallback? onTap,
    Color? titleColor,
    Color? iconColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: _surfaceSoft,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: titleColor ?? _textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Icon(icon, size: 18, color: iconColor ?? _textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _radioTile({
    required String groupValue,
    required String value,
    required String title,
    required ValueChanged<String?> onChanged,
  }) {
    final selected = groupValue == value;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: selected ? _gold.withValues(alpha: 0.10) : _surfaceSoft,
        borderRadius: BorderRadius.circular(16),
        child: RadioListTile<String>(
          value: value,
          activeColor: _goldSoft,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          title: Text(
            title,
            style: TextStyle(
              color: selected ? _goldSoft : _textPrimary,
              fontSize: 14.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _toggleTile({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
    String? subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        decoration: BoxDecoration(
          color: _surfaceSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: SwitchListTile.adaptive(
          value: value,
          onChanged: onChanged,
          activeThumbColor: _goldSoft,
          activeTrackColor: _gold.withValues(alpha: 0.38),
          contentPadding: const EdgeInsets.symmetric(horizontal: 15),
          title: Text(
            title,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: subtitle == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    subtitle,
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _permissionHeader(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 2),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: _goldSoft,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: const TextStyle(color: _textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: CustomScrollView(
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              elevation: 0,
              backgroundColor: _background.withValues(alpha: 0.96),
              surfaceTintColor: Colors.transparent,
              leading: IconButton(
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: _textPrimary,
                  size: 20,
                ),
              ),
              title: const Text(
                'Settings',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4,
                ),
              ),
              centerTitle: false,
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [_gold.withValues(alpha: 0.18), _surface],
                        ),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: _gold.withValues(alpha: 0.25),
                        ),
                      ),
                      child: const Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: Color(0x22D7B46A),
                            child: Icon(
                              Icons.tune_rounded,
                              color: _goldSoft,
                              size: 27,
                            ),
                          ),
                          SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Your experience, your control',
                                  style: TextStyle(
                                    color: _textPrimary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                SizedBox(height: 5),
                                Text(
                                  'Manage privacy, security, notifications and app preferences.',
                                  style: TextStyle(
                                    color: _textSecondary,
                                    fontSize: 12.5,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    _buildVerificationRequestCard(),

                    const SizedBox(height: 20),

                    _sectionContainer(
                      index: 1,
                      title: 'Account type',
                      subtitle: 'Choose who can view your account',
                      icon: Icons.account_circle_outlined,
                      children: [
                        _radioTile(
                          groupValue: accountType,
                          value: 'Private account',
                          title: 'Private account',
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => accountType = val);
                          },
                        ),
                        _radioTile(
                          groupValue: accountType,
                          value: 'Public Account',
                          title: 'Public account',
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => accountType = val);
                          },
                        ),
                      ],
                    ),

                    _sectionContainer(
                      index: 2,
                      title: 'Privacy controls',
                      subtitle: 'Control interactions and visibility',
                      icon: Icons.shield_outlined,
                      children: [
                        _clickableTile(
                          'Close friends',
                          onTap: () => _comingSoon('Close friends'),
                        ),
                        _clickableTile(
                          'Blocked accounts',
                          onTap: () => _comingSoon('Blocked accounts'),
                        ),
                        _clickableTile(
                          'Hidden accounts',
                          onTap: () => _comingSoon('Hidden accounts'),
                        ),
                        _clickableTile(
                          'Restricted accounts',
                          onTap: () => _comingSoon('Restricted accounts'),
                        ),
                      ],
                    ),

                    _sectionContainer(
                      index: 3,
                      title: 'Account & security',
                      subtitle: 'Personal information and login safety',
                      icon: Icons.security_rounded,
                      children: [
                        _clickableTile(
                          'Account information',
                          onTap: () => _comingSoon('Account information'),
                        ),
                        _clickableTile(
                          'Change password',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const ChangePasswordPage(),
                              ),
                            );
                          },
                        ),
                        _clickableTile(
                          'Login activity',
                          onTap: () => _comingSoon('Login activity'),
                        ),
                        _clickableTile(
                          'Two-step verification',
                          onTap: () => _comingSoon('Two-step verification'),
                        ),
                        _toggleTile(
                          title: 'Biometric app lock',
                          subtitle:
                              'Require fingerprint or face unlock when available.',
                          value: biometricLock,
                          onChanged: (value) {
                            setState(() => biometricLock = value);
                            _comingSoon('Biometric app lock');
                          },
                        ),
                      ],
                    ),

                    _sectionContainer(
                      index: 4,
                      title: 'Profile visibility',
                      subtitle: 'Manage discoverability and activity status',
                      icon: Icons.visibility_outlined,
                      children: [
                        _toggleTile(
                          title: 'Hide from search',
                          value: hideFromSearch,
                          onChanged: (val) =>
                              setState(() => hideFromSearch = val),
                        ),
                        _toggleTile(
                          title: 'Hide recommendations',
                          subtitle:
                              'Do not suggest your profile to other people.',
                          value: hideFromAnywhere,
                          onChanged: (val) =>
                              setState(() => hideFromAnywhere = val),
                        ),
                        _toggleTile(
                          title: 'Show active status',
                          value: activeStatus,
                          onChanged: (val) =>
                              setState(() => activeStatus = val),
                        ),
                      ],
                    ),

                    _sectionContainer(
                      index: 5,
                      title: 'Device permissions',
                      subtitle: 'Review access used by the app',
                      icon: Icons.phonelink_lock_outlined,
                      children: [
                        _clickableTile(
                          'Camera',
                          onTap: () =>
                              _comingSoon('Camera permission settings'),
                        ),
                        _clickableTile(
                          'Microphone',
                          onTap: () =>
                              _comingSoon('Microphone permission settings'),
                        ),
                        _clickableTile(
                          'Photos & videos',
                          onTap: () => _comingSoon('Media permission settings'),
                        ),
                        _clickableTile(
                          'Location',
                          onTap: () =>
                              _comingSoon('Location permission settings'),
                        ),
                        _clickableTile(
                          'Contacts',
                          onTap: () =>
                              _comingSoon('Contacts permission settings'),
                        ),
                      ],
                    ),

                    _sectionContainer(
                      index: 6,
                      title: 'App preferences',
                      subtitle: 'Appearance, language and media usage',
                      icon: Icons.dashboard_customize_outlined,
                      children: [
                        _toggleTile(
                          title: 'Dark mode',
                          subtitle:
                              'UI preference only until global theme is connected.',
                          value: darkMode,
                          onChanged: (val) => setState(() => darkMode = val),
                        ),
                        _clickableTile(
                          'Language',
                          subtitle: 'English / Hinglish',
                          onTap: () => _comingSoon('Language selection'),
                        ),
                        _toggleTile(
                          title: 'Autoplay videos',
                          value: autoplayVideos,
                          onChanged: (val) =>
                              setState(() => autoplayVideos = val),
                        ),
                        _toggleTile(
                          title: 'Data saver',
                          subtitle:
                              'Reduce media quality while using mobile data.',
                          value: dataSaver,
                          onChanged: (val) => setState(() => dataSaver = val),
                        ),
                        _clickableTile(
                          'Clear cache',
                          subtitle: 'Free temporary storage used by media.',
                          onTap: () => _comingSoon('Clear cache'),
                        ),
                      ],
                    ),

                    _sectionContainer(
                      index: 7,
                      title: 'Notifications',
                      subtitle: 'Choose alerts and interaction permissions',
                      icon: Icons.notifications_none_rounded,
                      children: [
                        _toggleTile(
                          title: 'Push notifications',
                          value: pushNotifications,
                          onChanged: (val) =>
                              setState(() => pushNotifications = val),
                        ),
                        _toggleTile(
                          title: 'Notification sound',
                          value: notificationSound,
                          onChanged: (val) =>
                              setState(() => notificationSound = val),
                        ),
                        _toggleTile(
                          title: 'Vibration',
                          value: vibration,
                          onChanged: (val) => setState(() => vibration = val),
                        ),
                        _permissionHeader('MESSAGES', 'Who can message you?'),
                        _radioTile(
                          groupValue: messagePermission,
                          value: 'All',
                          title: 'Everyone',
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => messagePermission = val);
                          },
                        ),
                        _radioTile(
                          groupValue: messagePermission,
                          value: 'Friends',
                          title: 'Friends only',
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => messagePermission = val);
                          },
                        ),
                        _permissionHeader('LIKES', 'Who can like your posts?'),
                        _radioTile(
                          groupValue: likesPermission,
                          value: 'Friends',
                          title: 'Friends only',
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => likesPermission = val);
                          },
                        ),
                        _radioTile(
                          groupValue: likesPermission,
                          value: 'All People',
                          title: 'Everyone',
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => likesPermission = val);
                          },
                        ),
                        _permissionHeader('TAGS', 'Who can tag you?'),
                        _radioTile(
                          groupValue: tagsPermission,
                          value: 'Friends',
                          title: 'Friends only',
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => tagsPermission = val);
                          },
                        ),
                        _radioTile(
                          groupValue: tagsPermission,
                          value: 'All',
                          title: 'Everyone',
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => tagsPermission = val);
                          },
                        ),
                        _permissionHeader(
                          'STORIES',
                          'Who can see your stories?',
                        ),
                        _radioTile(
                          groupValue: storiesPermission,
                          value: 'All',
                          title: 'Everyone',
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => storiesPermission = val);
                          },
                        ),
                        _radioTile(
                          groupValue: storiesPermission,
                          value: 'Close Friends',
                          title: 'Close friends',
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => storiesPermission = val);
                          },
                        ),
                        _permissionHeader('POSTS', 'Who can see your posts?'),
                        _radioTile(
                          groupValue: postPermission,
                          value: 'All',
                          title: 'Everyone',
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => postPermission = val);
                          },
                        ),
                        _radioTile(
                          groupValue: postPermission,
                          value: 'Only Friends',
                          title: 'Friends only',
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => postPermission = val);
                          },
                        ),
                      ],
                    ),

                    _sectionContainer(
                      index: 8,
                      title: 'Help & support',
                      subtitle: 'Get answers and contact support',
                      icon: Icons.support_agent_rounded,
                      children: [
                        _clickableTile(
                          'Help center',
                          onTap: () => _comingSoon('Help center'),
                        ),
                        _clickableTile(
                          'Frequently asked questions',
                          onTap: () => _comingSoon('FAQ'),
                        ),
                        _clickableTile(
                          'Chat with support',
                          onTap: () => _comingSoon('Support chat'),
                        ),
                        _clickableTile(
                          'Report a problem',
                          onTap: () => _comingSoon('Report a problem'),
                        ),
                      ],
                    ),

                    _sectionContainer(
                      index: 9,
                      title: 'Legal & about',
                      subtitle: 'Policies, terms and app information',
                      icon: Icons.info_outline_rounded,
                      children: [
                        _clickableTile(
                          'Privacy policy',
                          onTap: () => _comingSoon('Privacy policy'),
                        ),
                        _clickableTile(
                          'Terms & conditions',
                          onTap: () => _comingSoon('Terms & conditions'),
                        ),
                        _clickableTile(
                          'Community guidelines',
                          onTap: () => _comingSoon('Community guidelines'),
                        ),
                        _clickableTile(
                          'App version',
                          subtitle: '1.0.0',
                          icon: Icons.verified_outlined,
                        ),
                      ],
                    ),

                    _sectionContainer(
                      index: 10,
                      title: 'Account actions',
                      subtitle: 'Switch, deactivate or logout',
                      icon: Icons.manage_accounts_outlined,
                      children: [
                        _clickableTile(
                          'Add another account',
                          onTap: () => _comingSoon('Add another account'),
                        ),
                        _clickableTile(
                          'Deactivate account',
                          titleColor: _danger,
                          iconColor: _danger,
                          onTap: () => _comingSoon('Deactivate account'),
                        ),
                        _clickableTile(
                          'Logout',
                          icon: Icons.logout_rounded,
                          titleColor: _danger,
                          iconColor: _danger,
                          onTap: _showLogoutDialog,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'YaaroX • Secure settings experience',
                      style: TextStyle(
                        color: Color(0xFF64656C),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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
