import 'dart:io';
import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../Api_services/auth_service.dart';
import '../Api_services/user_service.dart';
import '../Api_services/message_service.dart';
import '../Login_signup/login_page.dart';
import '../Login_signup/change_password_page.dart';
import 'package:provider/provider.dart';
import '../Providers/language_provider.dart';
import '../Api_services/interest_service.dart';
import '../Models/interest_categories.dart';
import 'interest_preferences_page.dart';
import '../Api_services/feedback_service.dart';
import '../Screens/chat_page.dart';
import 'account_lifecycle_page.dart';
import 'legal_pages.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, this.openChatSettings = false});

  final bool openChatSettings;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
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
  bool screenshotProtection = false;
  bool seenStatus = true;
  String _groupAddPrivacy = 'everyone';
  bool autoDeleteChats = false;
  String _chatDisappearingLabel = 'Off';
  int? _chatAutoDeleteMinutes;
  String _verificationStatus = 'none';
  bool _isVerificationStatusLoading = true;
  bool _isVerificationRequestLoading = false;
  bool _isVerificationCancellationLoading = false;
  List<String> _interests = [];
  bool _isInterestsLoading = true;

  final Map<int, bool> sectionExpanded = <int, bool>{};
  final ScrollController _settingsScrollController = ScrollController();
  final GlobalKey _chatSettingsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    for (int i = 1; i <= 11; i++) {
      sectionExpanded[i] = widget.openChatSettings && i == 11;
    }
    _loadChatSettings();
    _loadVerificationRequestState();
    _loadInterests();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.openChatSettings) return;
      final context = _chatSettingsKey.currentContext;
      if (context == null) return;

      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        alignment: 0.08,
      );
    });
  }

  @override
  void dispose() {
    _settingsScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadChatSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      screenshotProtection =
          prefs.getBool('chat_screenshot_prevention') ?? false;
      seenStatus = prefs.getBool('chat_seen_status') ?? true;
      autoDeleteChats = prefs.getBool('chat_auto_delete') ?? false;
      _chatDisappearingLabel =
          prefs.getString('chat_auto_delete_label') ?? 'Off';
      _chatAutoDeleteMinutes = prefs.getInt('chat_auto_delete_minutes');
    });
    final groupPrivacy = await MessageService().getGroupPrivacy();
    if (mounted && groupPrivacy.success) {
      final settings = groupPrivacy.data?['groupPrivacy'];
      if (settings is Map && settings['canBeAddedBy'] is String) {
        setState(() => _groupAddPrivacy = settings['canBeAddedBy'] as String);
      }
    }
  }

  Future<void> _updateGroupAddPrivacy(String value) async {
    final previousValue = _groupAddPrivacy;
    setState(() => _groupAddPrivacy = value);
    final response = await MessageService().updateGroupPrivacy(value);
    if (!mounted) return;
    if (!response.success) {
      setState(() => _groupAddPrivacy = previousValue);
      _showMessage(response.error ?? 'Unable to update group privacy.');
      return;
    }
    _showMessage('Group invitation privacy updated.');
  }

  Future<void> _saveChatSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('chat_screenshot_prevention', screenshotProtection);
    await prefs.setBool('chat_seen_status', seenStatus);
    await prefs.setBool('chat_auto_delete', autoDeleteChats);
    await prefs.setString(
      'chat_auto_delete_label',
      autoDeleteChats ? _chatDisappearingLabel : 'Off',
    );
    if (autoDeleteChats && _chatAutoDeleteMinutes != null) {
      await prefs.setInt('chat_auto_delete_minutes', _chatAutoDeleteMinutes!);
    } else {
      await prefs.remove('chat_auto_delete_minutes');
    }

    await AuthService().updateChatSecurity(
      chatScreenshotProtection: screenshotProtection,
      chatSeenStatus: seenStatus,
      chatAutoDelete: autoDeleteChats,
      chatAutoDeleteMinutes: autoDeleteChats ? _chatAutoDeleteMinutes : null,
    );
  }

  Future<void> _loadInterests() async {
    final preferences = await InterestService().getPreferences();
    if (!mounted) return;
    setState(() {
      _interests = preferences?.interests ?? defaultInterestNames();
      _isInterestsLoading = false;
    });
  }

  Future<void> _editInterests() async {
    final result = await Navigator.push<InterestPreferences>(
      context,
      MaterialPageRoute(
        builder: (_) => InterestPreferencesPage(initialInterests: _interests),
      ),
    );
    if (!mounted || result == null) return;
    setState(() => _interests = result.interests);
    _showMessage('Your content interests were updated.');
  }

  Future<void> _resetInterests() async {
    final response = await InterestService().savePreferences(
      defaultInterestNames(),
    );
    if (!mounted) return;
    if (response.success && response.data != null) {
      setState(() => _interests = response.data!.interests);
      _showMessage('Interests reset to a fresh random mix.');
    } else {
      _showMessage(response.error ?? 'Unable to reset interests.');
    }
  }

  Future<void> _resetLocation() async {
    final response = await UserService().resetLocation();
    if (!mounted) return;
    if (!response.success) {
      _showMessage(response.error ?? 'Unable to reset location.');
      return;
    }

    _showMessage(
      'Location reset. Nearby suggestions will use your next location.',
    );
  }

  Future<void> _showFeedbackForm({required String type}) async {
    String messageText = '';
    File? screenshot;
    bool submitting = false;
    final isBug = type == 'bug';

    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> pickScreenshot() async {
              final picked = await ImagePicker().pickImage(
                source: ImageSource.gallery,
                imageQuality: 86,
              );
              if (picked != null && dialogContext.mounted) {
                setDialogState(() => screenshot = File(picked.path));
              }
            }

            Future<void> submit() async {
              final message = messageText.trim();
              if (message.isEmpty || submitting) return;

              setDialogState(() => submitting = true);
              final response = await FeedbackService().submit(
                type: type,
                message: message,
                screenshot: screenshot,
              );

              if (!dialogContext.mounted || !mounted) return;

              if (response.success) {
                Navigator.pop(dialogContext);
                _showMessage(
                  isBug
                      ? 'Bug report sent to the YaaroX team.'
                      : 'Thanks. Your feedback helps shape YaaroX.',
                );
              } else {
                setDialogState(() => submitting = false);
                _showMessage(response.error ?? 'Unable to submit request.');
              }
            }

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                decoration: BoxDecoration(
                  color: AppColors.charcoalSurface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: AppColors.charcoalGold.withValues(alpha: 0.16),
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isBug ? 'Report a bug' : 'Give feedback',
                        style: const TextStyle(
                          color: AppColors.charcoalTextPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isBug
                            ? 'Tell us what went wrong. A screenshot helps us reproduce it faster.'
                            : 'Tell us what feels good, what feels difficult, and how we can improve.',
                        style: const TextStyle(
                          color: AppColors.charcoalTextSecondary,
                          fontSize: 12,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        autofocus: true,
                        maxLines: 5,
                        onChanged: (value) => messageText = value,
                        style: const TextStyle(
                          color: AppColors.charcoalTextPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: isBug
                              ? 'What happened? What did you expect?'
                              : 'Write your thoughts...',
                          hintStyle: const TextStyle(
                            color: AppColors.charcoalTextSecondary,
                          ),
                          filled: true,
                          fillColor: AppColors.charcoalSurfaceSoft,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(17),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      if (isBug) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: pickScreenshot,
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: Text(
                            screenshot == null
                                ? 'Attach screenshot'
                                : 'Screenshot attached',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.charcoalGoldSoft,
                            side: BorderSide(
                              color: AppColors.charcoalGold.withValues(
                                alpha: 0.45,
                              ),
                            ),
                            minimumSize: const Size(double.infinity, 46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton.icon(
                          onPressed: submitting ? null : submit,
                          icon: submitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  isBug
                                      ? Icons.send_rounded
                                      : Icons.favorite_rounded,
                                ),
                          label: Text(
                            submitting ? 'Sending...' : 'Send to YaaroX',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openFeatureDiscussion() async {
    final queries = ['superadmin', 'yaarox_team', 'developer', 'admin'];
    final found = <Map<String, dynamic>>[];

    for (final query in queries) {
      final response = await UserService().searchUsers(query);
      if (!response.success || response.data == null) continue;

      for (final user in response.data!) {
        final role = (user['role'] ?? user['userRole'] ?? 'user')
            .toString()
            .toLowerCase();
        if (!['moderator', 'admin', 'super_admin'].contains(role)) continue;
        found.add(user);
      }
    }

    if (!mounted) return;

    if (found.isEmpty) {
      _showMessage(
        'Developer chat is unavailable right now. Please try again later.',
      );
      return;
    }

    final developer = found.first;
    final developerId =
        developer['_id']?.toString() ?? developer['id']?.toString() ?? '';
    if (developerId.isEmpty) {
      _showMessage(
        'Developer chat is unavailable right now. Please try again later.',
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatPage(
          userName: 'YaaroX Developer',
          otherUserId: developerId,
          userImage: developer['profilePicture']?.toString(),
          isDeveloperChat: true,
        ),
      ),
    );
  }

  Widget _buildSupportStudio() {
    return _sectionContainer(
      index: 8,
      title: 'YaaroX Support Studio',
      subtitle: 'Shape the app, report issues and talk to our team',
      icon: Icons.auto_awesome_rounded,
      children: [
        _clickableTile(
          'Report a bug',
          subtitle: 'Attach a screenshot and explain exactly what happened.',
          icon: Icons.bug_report_outlined,
          onTap: () => _showFeedbackForm(type: 'bug'),
        ),
        _clickableTile(
          'Give feedback',
          subtitle: 'Tell us what is working and what should feel better.',
          icon: Icons.rate_review_outlined,
          onTap: () => _showFeedbackForm(type: 'feedback'),
        ),
        _clickableTile(
          'Discuss a new feature',
          subtitle: 'Share your idea directly with the YaaroX team.',
          icon: Icons.forum_outlined,
          onTap: _openFeatureDiscussion,
        ),
      ],
    );
  }

  Widget _buildInterestSettingsTile() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(15, 14, 10, 14),
        decoration: BoxDecoration(
          color: AppColors.charcoalSurfaceSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Content interests',
                    style: TextStyle(
                      color: AppColors.charcoalTextPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _editInterests,
                  icon: const Icon(
                    Icons.edit_rounded,
                    color: AppColors.charcoalGoldSoft,
                    size: 19,
                  ),
                ),
                IconButton(
                  onPressed: _resetInterests,
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: AppColors.charcoalGoldSoft,
                    size: 19,
                  ),
                ),
              ],
            ),
            Text(
              _isInterestsLoading
                  ? 'Loading preferences...'
                  : _interests.join('  |  '),
              style: const TextStyle(
                color: AppColors.charcoalTextSecondary,
                fontSize: 12,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Used to personalize posts and reels. Reset picks three random topics.',
              style: TextStyle(
                color: AppColors.charcoalTextSecondary,
                fontSize: 11,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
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
      final profileResponse = await AuthService().getProfile(
        forceRefresh: true,
      );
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
          _verificationStatus = isVerified ? 'verified' : status;
          _isVerificationStatusLoading = false;
        });
      } else {
        setState(() {
          _isVerificationStatusLoading = false;
        });
        debugPrint(
          'Unable to load verification status: ${profileResponse.error ?? 'Unknown error'}',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isVerificationStatusLoading = false;
        });
      }
      debugPrint('Unable to load verification status: $error');
    }
  }

  Widget _buildVerificationRequestCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.charcoalSurfaceSoft,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.charcoalGold.withValues(alpha: 0.18),
        ),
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
                        color: AppColors.charcoalTextPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Get a verified badge for better trust and visibility.',
                      style: TextStyle(
                        color: AppColors.charcoalTextSecondary,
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
                  color: AppColors.charcoalGoldSoft.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.verified_outlined,
                  color: AppColors.charcoalGoldSoft,
                  size: 24,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_isVerificationStatusLoading) ...[
            const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppColors.charcoalGoldSoft,
                ),
              ),
            ),
          ] else if (_verificationStatus == 'pending') ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.greenAccent.withValues(alpha: 0.24),
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: Colors.greenAccent,
                    size: 20,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Request submitted successfully',
                      style: TextStyle(
                        color: AppColors.charcoalTextPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _isVerificationCancellationLoading
                    ? null
                    : _cancelVerificationRequest,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.charcoalGoldSoft,
                  disabledForegroundColor: AppColors.charcoalTextSecondary,
                  side: BorderSide(
                    color: AppColors.charcoalGold.withValues(alpha: 0.45),
                  ),
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                icon: _isVerificationCancellationLoading
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.charcoalGoldSoft,
                        ),
                      )
                    : const Icon(Icons.close_rounded, size: 19),
                label: Text(
                  _isVerificationCancellationLoading
                      ? 'Cancelling...'
                      : 'Cancel request',
                ),
              ),
            ),
          ] else if (_verificationStatus == 'verified') ...[
            _verificationStatusBanner(
              icon: Icons.verified_rounded,
              color: Colors.greenAccent,
              message: 'Your account is verified',
            ),
          ] else if (_verificationStatus == 'revoked') ...[
            _verificationStatusBanner(
              icon: Icons.info_outline_rounded,
              color: Colors.orangeAccent,
              message: 'Verification was revoked. Contact support for help.',
            ),
          ] else ...[
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: _isVerificationRequestLoading
                    ? null
                    : _requestVerification,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.charcoalGoldSoft,
                  foregroundColor: Colors.black,
                  disabledBackgroundColor: AppColors.charcoalGold.withValues(
                    alpha: 0.24,
                  ),
                  disabledForegroundColor: AppColors.charcoalTextSecondary,
                  elevation: 2,
                  shadowColor: AppColors.charcoalGold.withValues(alpha: 0.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: _isVerificationRequestLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.black,
                        ),
                      )
                    : const Icon(Icons.verified_rounded, size: 20),
                label: Text(
                  _isVerificationRequestLoading
                      ? 'Submitting request...'
                      : 'Request verification',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _verificationStatusBanner({
    required IconData icon,
    required Color color,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.charcoalTextPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _requestVerification() async {
    if (_verificationStatus == 'pending' ||
        _verificationStatus == 'verified' ||
        _verificationStatus == 'revoked' ||
        _isVerificationRequestLoading) {
      return;
    }

    setState(() {
      _isVerificationRequestLoading = true;
    });

    final response = await AuthService().requestVerification();

    if (!mounted) return;
    setState(() {
      _isVerificationRequestLoading = false;
      if (response.success) _verificationStatus = 'pending';
    });

    if (response.success) {
      await _loadVerificationRequestState();
      if (!mounted) return;
      _showMessage(
        'Verification request submitted. Please wait for admin approval.',
      );
    } else {
      await _loadVerificationRequestState();
      if (!mounted) return;
      _showMessage(response.error ?? 'Unable to submit verification request.');
    }
  }

  Future<void> _cancelVerificationRequest() async {
    String validationError = '';
    String enteredReason = '';

    final reason = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.charcoalSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(
                  color: AppColors.charcoalGold.withValues(alpha: 0.22),
                ),
              ),
              title: const Text(
                'Cancel verification request?',
                style: TextStyle(
                  color: AppColors.charcoalTextPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Please tell us why you are cancelling. Your reason will be saved with the request.',
                    style: TextStyle(
                      color: AppColors.charcoalTextSecondary,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    autofocus: true,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(
                      color: AppColors.charcoalTextPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Enter your reason',
                      hintStyle: const TextStyle(
                        color: AppColors.charcoalTextSecondary,
                      ),
                      errorText: validationError.isEmpty
                          ? null
                          : validationError,
                      filled: true,
                      fillColor: AppColors.charcoalSurfaceSoft,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (value) {
                      enteredReason = value;
                      if (validationError.isNotEmpty) {
                        setDialogState(() => validationError = '');
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text(
                    'Keep request',
                    style: TextStyle(color: AppColors.charcoalTextSecondary),
                  ),
                ),
                FilledButton(
                  onPressed: () {
                    final trimmedReason = enteredReason.trim();
                    if (trimmedReason.length < 5) {
                      setDialogState(() {
                        validationError = 'Please enter at least 5 characters.';
                      });
                      return;
                    }
                    Navigator.pop(dialogContext, trimmedReason);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.charcoalGoldSoft,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Submit cancellation',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (reason == null || !mounted) return;
    setState(() {
      _isVerificationCancellationLoading = true;
    });

    final response = await AuthService().cancelVerificationRequest(
      reason: reason,
    );

    if (!mounted) return;
    setState(() {
      _isVerificationCancellationLoading = false;
      if (response.success) _verificationStatus = 'cancelled';
    });

    await _loadVerificationRequestState();
    if (!mounted) return;
    _showMessage(
      response.success
          ? 'Verification request cancelled successfully.'
          : response.error ?? 'Unable to cancel verification request.',
    );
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
              color: AppColors.charcoalSurface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: AppColors.charcoalGold.withValues(alpha: 0.22),
              ),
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
                    color: AppColors.charcoalDanger.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.logout_rounded,
                    color: AppColors.charcoalDanger,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Logout from account?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.charcoalTextPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'You will need to sign in again to access your account.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.charcoalTextSecondary,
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
                          foregroundColor: AppColors.charcoalTextPrimary,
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
                          backgroundColor: AppColors.charcoalDanger,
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

  void _showAutoDeleteDialog() {
    final options = [
      {'label': 'Off', 'duration': null},
      {'label': '6 hours', 'duration': const Duration(hours: 6)},
      {'label': '12 hours', 'duration': const Duration(hours: 12)},
      {'label': '24 hours', 'duration': const Duration(hours: 24)},
      {'label': 'Custom', 'duration': 'custom'},
    ];

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 22),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.charcoalSurface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: AppColors.charcoalGold.withValues(alpha: 0.16),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Auto-delete chats',
                  style: TextStyle(
                    color: AppColors.charcoalTextPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                ...options.map((option) {
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    tileColor: AppColors.charcoalSurfaceSoft,
                    title: Text(
                      option['label'].toString(),
                      style: const TextStyle(
                        color: AppColors.charcoalTextPrimary,
                      ),
                    ),
                    trailing: option['label'] == _chatDisappearingLabel
                        ? const Icon(
                            Icons.check,
                            color: AppColors.charcoalGoldSoft,
                          )
                        : null,
                    onTap: () async {
                      Navigator.pop(dialogContext);
                      if (option['duration'] == 'custom') {
                        final custom = await _showCustomAutoDeleteDialog();
                        if (custom != null) {
                          setState(() {
                            _chatDisappearingLabel = _formatDurationLabel(
                              custom,
                            );
                            autoDeleteChats = true;
                            _chatAutoDeleteMinutes = custom.inMinutes;
                          });
                          await _saveChatSettings();
                        }
                        return;
                      }
                      setState(() {
                        _chatDisappearingLabel = option['label'].toString();
                        autoDeleteChats = option['duration'] != null;
                        _chatAutoDeleteMinutes =
                            (option['duration'] as Duration?)?.inMinutes;
                      });
                      await _saveChatSettings();
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<Duration?> _showCustomAutoDeleteDialog() async {
    final TextEditingController hoursController = TextEditingController();
    final TextEditingController minutesController = TextEditingController();
    Duration? result;

    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 22),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.charcoalSurface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: AppColors.charcoalGold.withValues(alpha: 0.16),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Custom duration',
                  style: TextStyle(
                    color: AppColors.charcoalTextPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: hoursController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(
                          color: AppColors.charcoalTextPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Hours',
                          labelStyle: const TextStyle(
                            color: AppColors.charcoalTextSecondary,
                          ),
                          filled: true,
                          fillColor: AppColors.charcoalSurfaceSoft,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: minutesController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(
                          color: AppColors.charcoalTextPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Minutes',
                          labelStyle: const TextStyle(
                            color: AppColors.charcoalTextSecondary,
                          ),
                          filled: true,
                          fillColor: AppColors.charcoalSurfaceSoft,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    final hours =
                        int.tryParse(hoursController.text.trim()) ?? 0;
                    final minutes =
                        int.tryParse(minutesController.text.trim()) ?? 0;
                    if (hours == 0 && minutes == 0) {
                      Navigator.pop(dialogContext);
                      return;
                    }
                    result = Duration(hours: hours, minutes: minutes);
                    Navigator.pop(dialogContext);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.charcoalGoldSoft,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text('Set duration'),
                ),
              ],
            ),
          ),
        );
      },
    );

    return result;
  }

  String _formatDurationLabel(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (hours > 0 && minutes == 0) return '${hours}h';
    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m';
    return 'Custom';
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.charcoalSurfaceSoft,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  void _comingSoon(String title) {
    _showMessage('$title will be available after its page/API is connected.');
  }

  void _openLegalPage(LegalDocument document) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LegalPage(document: document)),
    );
  }

  void _showLanguageSelector() {
    final languageProvider = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.charcoalSurfaceSoft,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final currentLocale = languageProvider.locale;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Language',
                  style: TextStyle(
                    color: AppColors.charcoalTextPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 6),

                const Text(
                  'Choose your preferred language',
                  style: TextStyle(
                    color: AppColors.charcoalTextSecondary,
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 18),

                // English
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'English',
                    style: TextStyle(
                      color: AppColors.charcoalTextPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  trailing: currentLocale.languageCode == 'en'
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.charcoalGoldSoft,
                        )
                      : null,
                  onTap: () async {
                    await languageProvider.changeLanguage('en');

                    if (context.mounted) {
                      Navigator.pop(context);
                    }
                  },
                ),

                // Hindi
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'हिन्दी',
                    style: TextStyle(
                      color: AppColors.charcoalTextPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  trailing:
                      currentLocale.languageCode == 'hi' &&
                          currentLocale.scriptCode != 'Latn'
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.charcoalGoldSoft,
                        )
                      : null,
                  onTap: () async {
                    await languageProvider.changeLanguage('hi');

                    if (context.mounted) {
                      Navigator.pop(context);
                    }
                  },
                ),

                // Hinglish
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Hinglish',
                    style: TextStyle(
                      color: AppColors.charcoalTextPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text(
                    'Hindi in English letters',
                    style: TextStyle(
                      color: AppColors.charcoalTextSecondary,
                      fontSize: 12,
                    ),
                  ),
                  trailing:
                      currentLocale.languageCode == 'hi' &&
                          currentLocale.scriptCode == 'Latn'
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.charcoalGoldSoft,
                        )
                      : null,
                  onTap: () async {
                    await languageProvider.changeLanguage('hi_Latn');

                    if (context.mounted) {
                      Navigator.pop(context);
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

  Widget _sectionContainer({
    required int index,
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Widget> children,
    Key? sectionKey,
  }) {
    final isExpanded = sectionExpanded[index] ?? false;

    return AnimatedContainer(
      key: sectionKey,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.charcoalSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isExpanded
              ? AppColors.charcoalGold.withValues(alpha: 0.32)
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
                          color: AppColors.charcoalGold.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.charcoalGold.withValues(
                              alpha: 0.16,
                            ),
                          ),
                        ),
                        child: Icon(
                          icon,
                          color: AppColors.charcoalGoldSoft,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                color: AppColors.charcoalTextPrimary,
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
                                color: AppColors.charcoalTextSecondary,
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
                          color: AppColors.charcoalTextSecondary,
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
        color: AppColors.charcoalSurfaceSoft,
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
                          color: titleColor ?? AppColors.charcoalTextPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: AppColors.charcoalTextSecondary,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  icon,
                  size: 18,
                  color: iconColor ?? AppColors.charcoalTextSecondary,
                ),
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
        color: selected
            ? AppColors.charcoalGold.withValues(alpha: 0.10)
            : AppColors.charcoalSurfaceSoft,
        borderRadius: BorderRadius.circular(16),
        child: RadioListTile<String>(
          value: value,
          activeColor: AppColors.charcoalGoldSoft,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          title: Text(
            title,
            style: TextStyle(
              color: selected
                  ? AppColors.charcoalGoldSoft
                  : AppColors.charcoalTextPrimary,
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
          color: AppColors.charcoalSurfaceSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: SwitchListTile.adaptive(
          value: value,
          onChanged: onChanged,
          activeThumbColor: AppColors.charcoalGoldSoft,
          activeTrackColor: AppColors.charcoalGold.withValues(alpha: 0.38),
          contentPadding: const EdgeInsets.symmetric(horizontal: 15),
          title: Text(
            title,
            style: const TextStyle(
              color: AppColors.charcoalTextPrimary,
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
                      color: AppColors.charcoalTextSecondary,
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
                color: AppColors.charcoalGoldSoft,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: const TextStyle(
                color: AppColors.charcoalTextSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.charcoalBackground,
      body: SafeArea(
        child: CustomScrollView(
          controller: _settingsScrollController,
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              elevation: 0,
              backgroundColor: AppColors.charcoalBackground.withValues(
                alpha: 0.96,
              ),
              surfaceTintColor: Colors.transparent,
              leading: IconButton(
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppColors.charcoalTextPrimary,
                  size: 20,
                ),
              ),
              title: const Text(
                'Settings',
                style: TextStyle(
                  color: AppColors.charcoalTextPrimary,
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
                          colors: [
                            AppColors.charcoalGold.withValues(alpha: 0.18),
                            AppColors.charcoalSurface,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: AppColors.charcoalGold.withValues(alpha: 0.25),
                        ),
                      ),
                      child: const Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor:
                                AppColors.settingsBackgroundOverlayGold,
                            child: Icon(
                              Icons.tune_rounded,
                              color: AppColors.charcoalGoldSoft,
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
                                    color: AppColors.charcoalTextPrimary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                SizedBox(height: 5),
                                Text(
                                  'Manage privacy, security, notifications and app preferences.',
                                  style: TextStyle(
                                    color: AppColors.charcoalTextSecondary,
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
                        _buildInterestSettingsTile(),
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
                          'Reset your location',
                          subtitle:
                              'Clear saved location and choose a new place for nearby suggestions.',
                          onTap: _resetLocation,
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
                          subtitle:
                              context
                                      .watch<LanguageProvider>()
                                      .locale
                                      .languageCode ==
                                  'hi'
                              ? 'हिन्दी'
                              : 'English',
                          onTap: _showLanguageSelector,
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
                      sectionKey: _chatSettingsKey,
                      index: 11,
                      title: 'Chat settings',
                      subtitle: 'Screenshot block, seen status and auto-delete',
                      icon: Icons.chat_bubble_outline_rounded,
                      children: [
                        _toggleTile(
                          title: 'Screenshot prevention',
                          subtitle:
                              'Block the chat screenshot action for other user in the conversation.',
                          value: screenshotProtection,
                          onChanged: (val) async {
                            setState(() => screenshotProtection = val);
                            await _saveChatSettings();
                            _showMessage(
                              val
                                  ? 'Screenshot prevention enabled.'
                                  : 'Screenshot prevention disabled.',
                            );
                          },
                        ),
                        _toggleTile(
                          title: 'Seen status',
                          subtitle:
                              'Control whether other users see when you read their chat messages.',
                          value: seenStatus,
                          onChanged: (val) async {
                            setState(() => seenStatus = val);
                            await _saveChatSettings();
                            _showMessage(
                              val
                                  ? 'Seen status enabled.'
                                  : 'Seen status disabled.',
                            );
                          },
                        ),
                        _clickableTile(
                          'Auto-delete chats',
                          subtitle: autoDeleteChats
                              ? 'Auto-delete set to $_chatDisappearingLabel'
                              : 'Choose disappearing message expiry for this chat.',
                          icon: Icons.timer_off_rounded,
                          onTap: _showAutoDeleteDialog,
                        ),
                        _permissionHeader(
                          'GROUP INVITATIONS',
                          'Who can add you to a group?',
                        ),
                        _radioTile(
                          groupValue: _groupAddPrivacy,
                          value: 'everyone',
                          title: 'Everyone',
                          onChanged: (value) {
                            if (value != null) {
                              _updateGroupAddPrivacy(value);
                            }
                          },
                        ),
                        _radioTile(
                          groupValue: _groupAddPrivacy,
                          value: 'following',
                          title: 'People you follow',
                          onChanged: (value) {
                            if (value != null) {
                              _updateGroupAddPrivacy(value);
                            }
                          },
                        ),
                        _radioTile(
                          groupValue: _groupAddPrivacy,
                          value: 'nobody',
                          title: 'Nobody',
                          onChanged: (value) {
                            if (value != null) {
                              _updateGroupAddPrivacy(value);
                            }
                          },
                        ),
                      ],
                    ),

                    _buildSupportStudio(),

                    _sectionContainer(
                      index: 9,
                      title: 'Legal & about',
                      subtitle: 'Policies, terms and app information',
                      icon: Icons.info_outline_rounded,
                      children: [
                        _clickableTile(
                          'Privacy policy',
                          onTap: () => _openLegalPage(LegalDocument.privacy),
                        ),
                        _clickableTile(
                          'Terms & conditions',
                          onTap: () => _openLegalPage(LegalDocument.terms),
                        ),
                        _clickableTile(
                          'Community guidelines',
                          onTap: () => _openLegalPage(LegalDocument.community),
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
                          titleColor: AppColors.charcoalDanger,
                          iconColor: AppColors.charcoalDanger,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const AccountDeactivationPage(),
                              ),
                            );
                          },
                        ),
                        _clickableTile(
                          'Logout',
                          icon: Icons.logout_rounded,
                          titleColor: AppColors.charcoalDanger,
                          iconColor: AppColors.charcoalDanger,
                          onTap: _showLogoutDialog,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'YaaroX • Secure settings experience',
                      style: TextStyle(
                        color: AppColors.settingsTextCharcoal,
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
