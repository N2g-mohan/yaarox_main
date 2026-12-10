import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';
import 'package:yaarox_app/theme/app_colors.dart';

import '../Api_services/api_config.dart';
import '../Api_services/message_service.dart';
import '../Api_services/post_service.dart';
import '../Api_services/reel_service.dart';
import '../Api_services/user_service.dart';
import '../Main_page/reels_feature/reel_detail_page.dart';
import '../Main_page/service_page/post_detail_page.dart';
import '../Main_page/profile_page.dart';

class ChatMediaPage extends StatefulWidget {
  final String userName;
  final String userId;
  final String? userImage;
  final String currentUserId;
  final bool initialMuted;
  final List<Map<String, dynamic>> messages;
  final Future<bool> Function(String messageId, bool permanentlyDelete)
  onDeleteMedia;

  const ChatMediaPage({
    super.key,
    required this.userName,
    required this.userId,
    required this.currentUserId,
    this.initialMuted = false,
    required this.messages,
    required this.onDeleteMedia,
    this.userImage,
  });

  @override
  State<ChatMediaPage> createState() => _ChatMediaPageState();
}

class _ChatMediaPageState extends State<ChatMediaPage> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  final UserService _userService = UserService();
  final MessageService _messageService = MessageService();

  late final StreamSubscription<PlayerState> _playerStateSubscription;
  late List<_ChatMediaItem> _media;
  String _filter = 'all';
  bool _isManaging = false;
  bool _isDeleting = false;
  bool _isBlocking = false;
  bool _isRestricting = false;
  bool _isRequestingHide = false;
  bool _isMuting = false;
  bool _isBlocked = false;
  bool _isRestricted = false;
  bool _hideRequested = false;
  bool _isMuted = false;
  String? _playingMediaId;
  final Set<String> _selectedMediaIds = {};

  @override
  void initState() {
    super.initState();
    _isMuted = widget.initialMuted;
    _media = _extractMedia(widget.messages);
    _playerStateSubscription = _audioPlayer.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed &&
          mounted &&
          _playingMediaId != null) {
        setState(() => _playingMediaId = null);
      }
    });
  }

  @override
  void dispose() {
    _playerStateSubscription.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  List<_ChatMediaItem> _extractMedia(List<Map<String, dynamic>> messages) {
    final items = <_ChatMediaItem>[];
    for (final message in messages) {
      final messageId = message['_id']?.toString() ?? '';
      if (messageId.isEmpty || message['_isLocalPendingMedia'] == true) {
        continue;
      }

      final messageType =
          message['messageType']?.toString().toLowerCase() ?? '';
      final rawAttachment = message['attachment'];
      final attachment = rawAttachment is Map
          ? Map<String, dynamic>.from(rawAttachment)
          : <String, dynamic>{};
      final attachmentType = attachment['type']?.toString().toLowerCase() ?? '';
      final content = message['content']?.toString() ?? '';
      final referenceId = _extractReferenceId(message, messageType, content);
      final kind = messageType == 'post' || messageType == 'reel'
          ? messageType
          : messageType == 'image' || attachmentType == 'image'
          ? 'image'
          : messageType == 'video' || attachmentType == 'video'
          ? 'video'
          : messageType == 'audio' || attachmentType == 'audio'
          ? 'audio'
          : '';
      if (kind.isEmpty) continue;

      final localPath = attachment['localPath']?.toString() ?? '';
      var url = attachment['url']?.toString() ?? '';
      if (url.isEmpty && content.startsWith('$kind://')) {
        url = content.substring('$kind://'.length);
      }
      if ((kind == 'post' || kind == 'reel') && referenceId.isEmpty) continue;
      if (kind != 'post' &&
          kind != 'reel' &&
          url.isEmpty &&
          localPath.isEmpty) {
        continue;
      }

      final sender = message['senderId'];
      final senderId = sender is Map
          ? sender['_id']?.toString() ?? ''
          : sender?.toString() ?? '';
      final createdAt = DateTime.tryParse(
        message['createdAt']?.toString() ?? '',
      );
      final durationMs = attachment['durationMs'] is num
          ? (attachment['durationMs'] as num).toInt()
          : null;

      items.add(
        _ChatMediaItem(
          id: messageId,
          kind: kind,
          url: url,
          localPath: localPath,
          name: attachment['name']?.toString() ?? '',
          createdAt: createdAt,
          isMine: senderId == widget.currentUserId,
          durationMs: durationMs,
          referenceId: referenceId,
        ),
      );
    }
    items.sort(
      (a, b) =>
          (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
    );
    return items;
  }

  String _extractReferenceId(
    Map<String, dynamic> message,
    String messageType,
    String content,
  ) {
    final field = messageType == 'reel' ? 'reelId' : 'postId';
    final rawField = message[field];
    final fieldId = rawField is Map
        ? rawField['_id']?.toString() ?? ''
        : rawField?.toString() ?? '';
    if (fieldId.isNotEmpty) return fieldId;

    final match = RegExp(
      'yaarox://$messageType/([0-9a-fA-F]{24})',
    ).firstMatch(content);
    return match?.group(1) ?? '';
  }

  List<_ChatMediaItem> get _filteredMedia {
    if (_filter == 'all') return _media;
    return _media.where((item) => item.kind == _filter).toList();
  }

  Future<void> _toggleAudio(_ChatMediaItem item) async {
    if (_playingMediaId == item.id) {
      await _audioPlayer.pause();
      setState(() => _playingMediaId = null);
      return;
    }

    try {
      await _audioPlayer.stop();
      if (item.localPath.isNotEmpty) {
        await _audioPlayer.setFilePath(item.localPath);
      } else {
        await _audioPlayer.setUrl(getAbsoluteImageUrl(item.url));
      }
      setState(() => _playingMediaId = item.id);
      await _audioPlayer.play();
    } catch (error) {
      if (!mounted) return;
      setState(() => _playingMediaId = null);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to play audio: $error')));
    }
  }

  Future<void> _deleteSelected() async {
    if (_selectedMediaIds.isEmpty || _isDeleting) return;
    setState(() => _isDeleting = true);

    final selectedItems = _media
        .where((item) => _selectedMediaIds.contains(item.id))
        .toList();
    final removedIds = <String>{};
    var failed = 0;
    for (final item in selectedItems) {
      final succeeded = await widget.onDeleteMedia(item.id, item.isMine);
      if (succeeded) {
        removedIds.add(item.id);
      } else {
        failed++;
      }
    }

    if (!mounted) return;
    setState(() {
      _media.removeWhere((item) => removedIds.contains(item.id));
      _selectedMediaIds.clear();
      _isDeleting = false;
      _isManaging = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failed == 0
              ? 'Selected media deleted.'
              : 'Deleted ${removedIds.length} item(s); $failed failed.',
        ),
      ),
    );
  }

  Future<void> _deleteOne(_ChatMediaItem item) async {
    final confirmed = await _confirmDelete(item.isMine);
    if (confirmed != true || !mounted) return;
    setState(() => _isDeleting = true);
    final succeeded = await widget.onDeleteMedia(item.id, item.isMine);
    if (!mounted) return;
    setState(() {
      _isDeleting = false;
      if (succeeded) {
        _media.removeWhere((media) => media.id == item.id);
      }
    });
    _showResponse(
      succeeded,
      null,
      item.isMine
          ? 'Media deleted permanently.'
          : 'Media deleted from your chat.',
    );
  }

  Future<bool?> _confirmDelete(bool permanentlyDelete) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.darkGoldSurfaceLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: AppColors.darkGoldGold.withValues(alpha: 0.22),
          ),
        ),
        title: Text(
          permanentlyDelete ? 'Delete permanently?' : 'Delete from your chat?',
          style: const TextStyle(
            color: AppColors.darkGoldTextPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          permanentlyDelete
              ? 'This media was sent by you and will be deleted for everyone.'
              : 'This media will be removed only from your chat media page. The other person can still see it.',
          style: const TextStyle(
            color: AppColors.darkGoldTextSecondary,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.darkGoldDanger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _blockUser() async {
    if (_isBlocking) return;
    final confirmed = await _confirmAction(
      title: 'Block ${widget.userName}?',
      message:
          'This user will no longer be able to send you messages or interact with your account.',
      confirmLabel: 'Block',
      danger: true,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isBlocking = true);
    final response = await _userService.blockUser(widget.userId);
    if (!mounted) return;
    setState(() => _isBlocking = false);
    if (response.success) {
      setState(() => _isBlocked = true);
    }
    _showResponse(response.success, response.error, 'User blocked.');
  }

  Future<void> _restrictUser() async {
    if (_isRestricting) return;
    final confirmed = await _confirmAction(
      title: 'Restrict ${widget.userName}?',
      message:
          'Their profile will be hidden from you. You can remove this restriction later from profile settings.',
      confirmLabel: 'Restrict',
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isRestricting = true);
    final response = await _userService.hideAccountFromUser(widget.userId);
    if (!mounted) return;
    setState(() => _isRestricting = false);
    if (response.success) {
      setState(() => _isRestricted = true);
    }
    _showResponse(response.success, response.error, 'User restricted.');
  }

  Future<void> _requestSharedHide() async {
    if (_isRequestingHide) return;
    final confirmed = await _confirmAction(
      title: 'Request hide for both?',
      message:
          '${widget.userName} must approve. The chat is hidden from your list now and only you can restore it while the request is pending.',
      confirmLabel: 'Request hide',
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isRequestingHide = true);
    final response = await _messageService.updateConversationPrivacy(
      widget.userId,
      'request_shared_hide',
    );
    if (!mounted) return;
    setState(() => _isRequestingHide = false);
    if (response.success) {
      setState(() => _hideRequested = true);
    }
    _showResponse(
      response.success,
      response.error,
      'Shared hide request sent.',
    );
  }

  Future<void> _muteConversation() async {
    if (_isMuting) return;
    final confirmed = await _confirmAction(
      title: _isMuted ? 'Unmute chat?' : 'Mute chat for 8 hours?',
      message: _isMuted
          ? 'Notifications will be enabled again for this chat.'
          : 'You will not receive notification alerts from this chat for 8 hours.',
      confirmLabel: _isMuted ? 'Unmute' : 'Mute',
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isMuting = true);
    final response = await _messageService.muteConversation(
      widget.userId,
      _isMuted ? 0 : 8,
    );
    if (!mounted) return;
    setState(() => _isMuting = false);
    if (response.success) {
      setState(() => _isMuted = !_isMuted);
    }
    _showResponse(
      response.success,
      response.error,
      _isMuted ? 'Chat muted for 8 hours.' : 'Chat unmuted.',
    );
  }

  Future<void> _showReportSheet() async {
    final reasons = [
      'Inappropriate content',
      'Spam',
      'Harassment',
      'Misinformation',
      'Hate speech',
      'Other',
    ];
    final controller = TextEditingController();
    String? selectedReason;
    var submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                decoration: const BoxDecoration(
                  color: AppColors.darkGoldSurface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.darkGoldBorder,
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Icon(
                        Icons.flag_outlined,
                        color: AppColors.darkGoldDanger,
                        size: 30,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Report ${widget.userName}',
                        style: const TextStyle(
                          color: AppColors.darkGoldTextPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Choose the main reason and add any extra details.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.darkGoldTextSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 18),
                      ...reasons.map(
                        (reason) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            onTap: () {
                              setSheetState(() => selectedReason = reason);
                            },
                            borderRadius: BorderRadius.circular(15),
                            child: Ink(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: selectedReason == reason
                                    ? AppColors.darkGoldGold.withValues(
                                        alpha: 0.12,
                                      )
                                    : AppColors.darkGoldSurfaceLight,
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                  color: selectedReason == reason
                                      ? AppColors.darkGoldGold
                                      : AppColors.darkGoldBorder,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    selectedReason == reason
                                        ? Icons.radio_button_checked_rounded
                                        : Icons.radio_button_off_rounded,
                                    color: selectedReason == reason
                                        ? AppColors.darkGoldGold
                                        : AppColors.darkGoldTextSecondary,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    reason,
                                    style: TextStyle(
                                      color: selectedReason == reason
                                          ? AppColors.darkGoldTextPrimary
                                          : AppColors.darkGoldTextSecondary,
                                      fontWeight: selectedReason == reason
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: controller,
                        maxLines: 3,
                        style: const TextStyle(
                          color: AppColors.darkGoldTextPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Additional details (optional)',
                          hintStyle: const TextStyle(
                            color: AppColors.darkGoldTextSecondary,
                          ),
                          filled: true,
                          fillColor: AppColors.darkGoldSurfaceLight,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton.icon(
                          onPressed: selectedReason == null || submitting
                              ? null
                              : () async {
                                  setSheetState(() => submitting = true);
                                  final response = await _messageService
                                      .reportChatUser(
                                        userId: widget.userId,
                                        reason: selectedReason!,
                                        details: controller.text,
                                      );
                                  if (!sheetContext.mounted) return;
                                  Navigator.pop(sheetContext);
                                  _showResponse(
                                    response.success,
                                    response.error,
                                    'Report submitted. Thank you!',
                                  );
                                },
                          icon: submitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.flag_rounded),
                          label: Text(
                            submitting ? 'Submitting...' : 'Submit Report',
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.darkGoldDanger,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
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
    controller.dispose();
  }

  Future<bool?> _confirmAction({
    required String title,
    required String message,
    required String confirmLabel,
    bool danger = false,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.darkGoldSurfaceLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: AppColors.darkGoldGold.withValues(alpha: 0.22),
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: AppColors.darkGoldTextPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(
            color: AppColors.darkGoldTextSecondary,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: danger
                  ? AppColors.darkGoldDanger
                  : AppColors.darkGoldGold,
              foregroundColor: danger
                  ? Colors.white
                  : AppColors.chatAccentDeepCharcoal,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  void _showResponse(bool success, String? error, String successMessage) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(success ? successMessage : error ?? 'Action failed'),
      ),
    );
  }

  void _openImage(_ChatMediaItem item) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: Colors.transparent,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: _buildImage(item, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                onPressed: () => Navigator.pop(dialogContext),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openVideo(_ChatMediaItem item) async {
    final url = getAbsoluteImageUrl(item.url);
    if (url.isEmpty && item.localPath.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _VideoPreviewDialog(url: url, localPath: item.localPath),
    );
  }

  Future<void> _openPost(_ChatMediaItem item) async {
    final response = await PostService().getPost(item.referenceId);
    if (!mounted || !response.success || response.data == null) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => PostDetailPage(post: response.data!)),
    );
  }

  Future<void> _openReel(_ChatMediaItem item) async {
    final response = await ReelService().getReel(item.referenceId);
    if (!mounted || !response.success || response.data == null) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => ReelDetailPage(reel: response.data!)),
    );
  }

  Widget _buildImage(_ChatMediaItem item, {BoxFit fit = BoxFit.cover}) {
    if (item.localPath.isNotEmpty && File(item.localPath).existsSync()) {
      return Image.file(
        File(item.localPath),
        fit: fit,
        errorBuilder: (_, _, _) => const Icon(
          Icons.broken_image_outlined,
          color: AppColors.darkGoldTextSecondary,
        ),
      );
    }
    return Image.network(
      getAbsoluteImageUrl(item.url),
      fit: fit,
      errorBuilder: (_, _, _) => const Icon(
        Icons.broken_image_outlined,
        color: AppColors.darkGoldTextSecondary,
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: SizedBox(
        height: 56,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppColors.darkGoldTextPrimary,
                ),
              ),
            ),
            const Text(
              'Chat Media',
              style: TextStyle(
                color: AppColors.darkGoldTextPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileCard() {
    final image = widget.userImage?.trim() ?? '';
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProfilePage(viewUserId: widget.userId),
          ),
        );
      },
      borderRadius: BorderRadius.circular(24),
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.darkGoldSurfaceLight, AppColors.darkGoldSurface],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: AppColors.darkGoldGold.withValues(alpha: 0.18),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [AppColors.darkGoldGold, AppColors.darkGoldGoldLight],
                ),
              ),
              child: CircleAvatar(
                radius: 29,
                backgroundColor: AppColors.darkGoldSurface,
                backgroundImage: image.isEmpty
                    ? null
                    : NetworkImage(getAbsoluteImageUrl(image)),
                child: image.isEmpty ? const Icon(Icons.person_rounded) : null,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.userName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.darkGoldTextPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Open full profile',
                    style: TextStyle(
                      color: AppColors.darkGoldGold,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.darkGoldGold,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActions() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        _actionButton(
          icon: Icons.block_rounded,
          label: _isBlocked ? 'Blocked' : 'Block',
          onTap: _isBlocked ? null : _blockUser,
          loading: _isBlocking,
          danger: true,
        ),
        _actionButton(
          icon: Icons.person_off_outlined,
          label: _isRestricted ? 'Restricted' : 'Restrict',
          onTap: _isRestricted ? null : _restrictUser,
          loading: _isRestricting,
        ),
        _actionButton(
          icon: Icons.visibility_off_rounded,
          label: _hideRequested ? 'Hide requested' : 'Request hide chat',
          onTap: _hideRequested ? null : _requestSharedHide,
          loading: _isRequestingHide,
        ),
        _actionButton(
          icon: _isMuted
              ? Icons.notifications_active_outlined
              : Icons.notifications_off_outlined,
          label: _isMuted ? 'Unmute' : 'Mute',
          onTap: _muteConversation,
          loading: _isMuting,
        ),
        _actionButton(
          icon: Icons.flag_outlined,
          label: 'Report',
          onTap: _showReportSheet,
          danger: true,
        ),
      ],
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool loading = false,
    bool danger = false,
  }) {
    return SizedBox(
      width: 150,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: loading ? null : onTap,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.darkGoldSurfaceLight,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: danger
                    ? AppColors.darkGoldDanger.withValues(alpha: 0.38)
                    : AppColors.darkGoldBorder,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (loading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(
                    icon,
                    size: 19,
                    color: danger
                        ? AppColors.darkGoldDanger
                        : AppColors.darkGoldGold,
                  ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: danger
                          ? AppColors.darkGoldDanger
                          : AppColors.darkGoldTextPrimary,
                      fontSize: 12,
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

  Widget _buildFilter() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _filterChip('all', 'All'),
        _filterChip('image', 'Images'),
        _filterChip('audio', 'Audio'),
        _filterChip('video', 'Videos'),
        _filterChip('post', 'Posts'),
        _filterChip('reel', 'Reels'),
      ],
    );
  }

  Widget _filterChip(String value, String label) {
    final selected = _filter == value;
    return ChoiceChip(
      selected: selected,
      showCheckmark: false,
      label: Text(label),
      labelStyle: TextStyle(
        color: selected
            ? AppColors.chatAccentDeepCharcoal
            : AppColors.darkGoldTextSecondary,
        fontWeight: FontWeight.w700,
      ),
      selectedColor: AppColors.darkGoldGold,
      backgroundColor: AppColors.darkGoldSurface,
      side: BorderSide(
        color: selected ? AppColors.darkGoldGold : AppColors.darkGoldBorder,
      ),
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  Widget _buildMediaGrid() {
    final media = _filteredMedia;
    if (media.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(
          color: AppColors.darkGoldSurface.withValues(alpha: 0.76),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.darkGoldBorder),
        ),
        child: const Column(
          children: [
            Icon(
              Icons.perm_media_outlined,
              color: AppColors.darkGoldGold,
              size: 40,
            ),
            SizedBox(height: 12),
            Text(
              'No media here yet',
              style: TextStyle(
                color: AppColors.darkGoldTextPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: media.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.95,
      ),
      itemBuilder: (_, index) => _buildMediaItem(media[index]),
    );
  }

  Widget _buildMediaItem(_ChatMediaItem item) {
    final selected = _selectedMediaIds.contains(item.id);
    return InkWell(
      onTap: () {
        if (_isManaging) {
          setState(() {
            if (selected) {
              _selectedMediaIds.remove(item.id);
            } else {
              _selectedMediaIds.add(item.id);
            }
          });
        } else if (item.kind == 'image') {
          _openImage(item);
        } else if (item.kind == 'audio') {
          _toggleAudio(item);
        } else if (item.kind == 'video') {
          _openVideo(item);
        } else if (item.kind == 'post') {
          _openPost(item);
        } else if (item.kind == 'reel') {
          _openReel(item);
        }
      },
      onLongPress: () {
        setState(() {
          _isManaging = true;
          _selectedMediaIds.add(item.id);
        });
      },
      borderRadius: BorderRadius.circular(22),
      child: Ink(
        decoration: BoxDecoration(
          color: AppColors.darkGoldSurface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? AppColors.darkGoldGold : AppColors.darkGoldBorder,
            width: selected ? 2 : 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: Stack(
            fit: StackFit.expand,
            children: [
              item.kind == 'image'
                  ? _buildImage(item)
                  : item.kind == 'audio'
                  ? _buildAudioTile(item)
                  : _buildReferenceTile(item),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.58),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    item.createdAt == null
                        ? _mediaLabel(item.kind)
                        : DateFormat(
                            'dd MMM · hh:mm a',
                          ).format(item.createdAt!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (selected)
                Positioned(
                  top: 9,
                  left: 9,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.darkGoldGold,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 17,
                      color: AppColors.chatAccentDeepCharcoal,
                    ),
                  ),
                ),
              Positioned(
                top: 8,
                right: 8,
                child: PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.58),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.more_vert_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  color: AppColors.darkGoldSurfaceLight,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  onSelected: (value) {
                    if (value == 'delete') _deleteOne(item);
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.darkGoldDanger,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Delete',
                            style: TextStyle(
                              color: AppColors.darkGoldTextPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAudioTile(_ChatMediaItem item) {
    final playing = _playingMediaId == item.id;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.darkGoldSurfaceLight, AppColors.darkGoldSurface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.darkGoldGold.withValues(alpha: 0.12),
              border: Border.all(
                color: AppColors.darkGoldGold.withValues(alpha: 0.32),
              ),
            ),
            child: Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: AppColors.darkGoldGold,
              size: 34,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            item.durationMs == null
                ? 'Voice message'
                : _formatDuration(Duration(milliseconds: item.durationMs!)),
            style: const TextStyle(
              color: AppColors.darkGoldTextPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReferenceTile(_ChatMediaItem item) {
    final isVideo = item.kind == 'video';
    final isPost = item.kind == 'post';
    final icon = isVideo
        ? Icons.play_circle_outline_rounded
        : isPost
        ? Icons.article_outlined
        : Icons.movie_creation_outlined;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.darkGoldSurfaceLight, AppColors.darkGoldSurface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.darkGoldGold.withValues(alpha: 0.12),
              border: Border.all(
                color: AppColors.darkGoldGold.withValues(alpha: 0.32),
              ),
            ),
            child: Icon(icon, color: AppColors.darkGoldGold, size: 34),
          ),
          const SizedBox(height: 12),
          Text(
            _mediaLabel(item.kind),
            style: const TextStyle(
              color: AppColors.darkGoldTextPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  String _mediaLabel(String kind) {
    return switch (kind) {
      'image' => 'Image',
      'audio' => 'Audio',
      'video' => 'Video',
      'post' => 'Shared post',
      'reel' => 'Shared reel',
      _ => 'Media',
    };
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkGoldBackground,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  radius: 1.1,
                  colors: [
                    AppColors.darkGoldGold.withValues(alpha: 0.10),
                    AppColors.darkGoldBackground,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildProfileCard(),
                            const SizedBox(height: 14),
                            _buildActions(),
                            const SizedBox(height: 24),
                            const Text(
                              'Shared media',
                              style: TextStyle(
                                color: AppColors.darkGoldTextPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _buildFilter(),
                            const SizedBox(height: 14),
                            _buildMediaGrid(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_isManaging && _selectedMediaIds.isNotEmpty)
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isDeleting
                            ? null
                            : () {
                                setState(() {
                                  _isManaging = false;
                                  _selectedMediaIds.clear();
                                });
                              },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.darkGoldTextPrimary,
                          side: const BorderSide(
                            color: AppColors.darkGoldBorder,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: _isDeleting ? null : _deleteSelected,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.darkGoldDanger,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        icon: _isDeleting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.delete_outline_rounded),
                        label: Text(
                          'Delete ${_selectedMediaIds.length} selected',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChatMediaItem {
  final String id;
  final String kind;
  final String url;
  final String localPath;
  final String name;
  final DateTime? createdAt;
  final bool isMine;
  final int? durationMs;
  final String referenceId;

  const _ChatMediaItem({
    required this.id,
    required this.kind,
    required this.url,
    required this.localPath,
    required this.name,
    required this.createdAt,
    required this.isMine,
    required this.durationMs,
    required this.referenceId,
  });
}

class _VideoPreviewDialog extends StatefulWidget {
  final String url;
  final String localPath;

  const _VideoPreviewDialog({required this.url, required this.localPath});

  @override
  State<_VideoPreviewDialog> createState() => _VideoPreviewDialogState();
}

class _VideoPreviewDialogState extends State<_VideoPreviewDialog> {
  VideoPlayerController? _controller;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final controller = widget.localPath.isNotEmpty
        ? VideoPlayerController.file(File(widget.localPath))
        : VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();
      if (mounted) setState(() => _initialized = true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to play video')));
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: Colors.transparent,
      child: Stack(
        children: [
          Center(
            child: _initialized && _controller != null
                ? AspectRatio(
                    aspectRatio: _controller!.value.aspectRatio,
                    child: VideoPlayer(_controller!),
                  )
                : const CircularProgressIndicator(
                    color: AppColors.darkGoldGold,
                  ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
