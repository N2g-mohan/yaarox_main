import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../Api_services/api_config.dart';
import '../Api_services/message_service.dart';
import '../theme/app_colors.dart';

typedef GroupMemberAction =
    Future<void> Function(Map<String, dynamic> member, String action);

class GroupInfoPage extends StatefulWidget {
  const GroupInfoPage({
    super.key,
    required this.groupId,
    required this.groupName,
    required this.initialGroup,
    required this.messages,
    required this.currentUserId,
    required this.onAddMembers,
    required this.onMemberAction,
    required this.onOpenProfile,
    required this.onMessageMember,
    required this.onOpenMedia,
  });

  final String groupId;
  final String groupName;
  final Map<String, dynamic> initialGroup;
  final List<Map<String, dynamic>> messages;
  final String? currentUserId;
  final Future<void> Function(bool sendInvitation) onAddMembers;
  final GroupMemberAction onMemberAction;
  final ValueChanged<String> onOpenProfile;
  final ValueChanged<Map<String, dynamic>> onMessageMember;
  final ValueChanged<Map<String, dynamic>> onOpenMedia;

  @override
  State<GroupInfoPage> createState() => _GroupInfoPageState();
}

class _GroupInfoPageState extends State<GroupInfoPage> {
  final MessageService _service = MessageService();
  final TextEditingController _searchController = TextEditingController();
  late Map<String, dynamic> _group;
  late List<Map<String, dynamic>> _messages;
  bool _loading = false;
  String _activeTab = 'Members';
  String _mediaFilter = 'All';
  String? _error;

  @override
  void initState() {
    super.initState();
    _group = Map<String, dynamic>.from(widget.initialGroup);
    _messages = widget.messages;
    _loadGroup();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _members =>
      (_group['groupMembers'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  Map<String, dynamic> get _currentMember {
    for (final member in _members) {
      if (_memberId(member) == widget.currentUserId) return member;
    }
    return const {};
  }

  String get _currentRole => _currentMember['role']?.toString() ?? 'member';

  bool get _isAdmin =>
      _currentRole == 'main_admin' || _currentRole == 'acting_admin';

  bool get _isMainAdmin => _currentRole == 'main_admin';

  bool get _canAddMembers =>
      _isAdmin ||
      (_group['groupSettings'] is Map &&
          (_group['groupSettings'] as Map)['whoCanAddMembers'] == 'members');

  bool get _canApproveJoinRequests =>
      _isAdmin ||
      (_group['groupSettings'] is Map &&
          (_group['groupSettings'] as Map)['whoCanApproveJoinRequests'] ==
              'members');

  List<Map<String, dynamic>> get _joinRequests =>
      (_group['groupJoinRequests'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  Future<void> _loadGroup() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final response = await _service.getGroupConversation(widget.groupId);
    if (!mounted) return;
    if (!response.success || response.data?['group'] is! Map) {
      setState(() {
        _loading = false;
        _error = response.error ?? 'Could not load group details.';
      });
      return;
    }
    final payload = response.data!;
    setState(() {
      _group = Map<String, dynamic>.from(payload['group'] as Map);
      final rawMessages = payload['messages'];
      if (rawMessages is List) {
        _messages = rawMessages
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
      _loading = false;
    });
  }

  String _memberId(Map member) {
    final user = member['userId'];
    if (user is Map) return user['_id']?.toString() ?? '';
    return user?.toString() ?? '';
  }

  Map<String, dynamic> _userData(Map member) {
    final user = member['userId'];
    return user is Map ? Map<String, dynamic>.from(user) : const {};
  }

  List<Map<String, dynamic>> get _sharedMedia => _messages.where((message) {
    final type = message['messageType']?.toString().toLowerCase();
    return const ['image', 'video', 'audio', 'file'].contains(type) &&
        message['attachment'] is Map;
  }).toList();

  Future<void> _copyInviteLink() async {
    final response = await _service.createGroupInviteLink(widget.groupId);
    if (!mounted) return;
    final link = response.data?['inviteLink']?.toString();
    if (!response.success || link == null || link.isEmpty) {
      _showMessage(response.error ?? 'Could not create an invite link.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) _showMessage('Invite link copied.');
  }

  Future<void> _muteGroup() async {
    final result = await _service.muteGroup(widget.groupId, 8);
    if (!mounted) return;
    _showMessage(
      result.success
          ? 'Notifications muted for 8 hours.'
          : result.error ?? 'Unable to mute notifications.',
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _editGroupDetails() async {
    var groupNameValue = _group['groupName']?.toString() ?? widget.groupName;
    var groupDescriptionValue = _group['groupDescription']?.toString() ?? '';
    XFile? selectedPhoto;
    String? savedImageUrl;
    var isSaving = false;
    String? formError;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> saveDetails() async {
            final name = groupNameValue.trim();
            if (name.isEmpty) {
              setDialogState(() => formError = 'Group name cannot be empty.');
              return;
            }
            setDialogState(() {
              isSaving = true;
              formError = null;
            });

            String? imageUrl;
            if (selectedPhoto != null) {
              final uploaded = await _service.uploadChatMedia(
                type: 'image',
                file: File(selectedPhoto!.path),
              );
              if (!dialogContext.mounted) return;
              if (!uploaded.success) {
                setDialogState(() {
                  isSaving = false;
                  formError = uploaded.error ?? 'Group photo upload failed.';
                });
                return;
              }
              imageUrl = uploaded.data?['url']?.toString();
              if (imageUrl == null || imageUrl.isEmpty) {
                setDialogState(() {
                  isSaving = false;
                  formError = 'The uploaded group photo URL is missing.';
                });
                return;
              }
              savedImageUrl = imageUrl;
            }

            final result = await _service.updateGroup(
              groupId: widget.groupId,
              groupName: name,
              groupDescription: groupDescriptionValue.trim(),
              groupImage: imageUrl,
            );
            if (!dialogContext.mounted) return;
            if (!result.success) {
              setDialogState(() {
                isSaving = false;
                formError = result.error ?? 'Could not update group details.';
              });
              return;
            }
            Navigator.pop(dialogContext, true);
          }

          final existingImage = _group['groupImage']?.toString() ?? '';
          final ImageProvider<Object>? photoProvider = selectedPhoto != null
              ? FileImage(File(selectedPhoto!.path))
              : existingImage.isNotEmpty
              ? NetworkImage(getAbsoluteImageUrl(existingImage))
              : null;

          return AlertDialog(
            backgroundColor: AppColors.darkGoldSurfaceLight,
            surfaceTintColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 24,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
              side: BorderSide(
                color: AppColors.darkGoldGold.withValues(alpha: 0.3),
              ),
            ),
            titlePadding: const EdgeInsets.fromLTRB(22, 20, 18, 8),
            contentPadding: const EdgeInsets.fromLTRB(22, 8, 22, 12),
            title: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.darkGoldGold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.edit_rounded,
                    color: AppColors.darkGoldGold,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Edit group details',
                        style: TextStyle(
                          color: AppColors.darkGoldTextPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Update how members see your group',
                        style: TextStyle(
                          color: AppColors.darkGoldTextSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: isSaving
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppColors.darkGoldTextSecondary,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 440,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.62,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Column(
                          children: [
                            Stack(
                              alignment: Alignment.bottomRight,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: [
                                        AppColors.darkGoldGold,
                                        AppColors.darkGoldGoldLight,
                                      ],
                                    ),
                                  ),
                                  child: CircleAvatar(
                                    radius: 42,
                                    backgroundColor: AppColors.darkGoldSurface,
                                    backgroundImage: photoProvider,
                                    child: photoProvider == null
                                        ? const Icon(
                                            Icons.groups_rounded,
                                            color: AppColors.darkGoldGold,
                                            size: 34,
                                          )
                                        : null,
                                  ),
                                ),
                                IconButton.filled(
                                  tooltip: 'Choose group photo',
                                  onPressed: isSaving
                                      ? null
                                      : () async {
                                          final photo = await ImagePicker()
                                              .pickImage(
                                                source: ImageSource.gallery,
                                                imageQuality: 85,
                                              );
                                          if (photo == null ||
                                              !dialogContext.mounted) {
                                            return;
                                          }
                                          setDialogState(() {
                                            selectedPhoto = photo;
                                            formError = null;
                                          });
                                        },
                                  style: IconButton.styleFrom(
                                    backgroundColor: AppColors.darkGoldGold,
                                    foregroundColor:
                                        AppColors.darkGoldBackground,
                                    fixedSize: const Size(34, 34),
                                  ),
                                  icon: const Icon(
                                    Icons.camera_alt_rounded,
                                    size: 17,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Tap the camera to update the group photo',
                              style: TextStyle(
                                color: AppColors.darkGoldTextSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        initialValue: groupNameValue,
                        onChanged: (value) => groupNameValue = value,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.sentences,
                        style: const TextStyle(
                          color: AppColors.darkGoldTextPrimary,
                        ),
                        decoration: _groupEditDecoration(
                          label: 'Group name',
                          hint: 'Enter a clear group name',
                          icon: Icons.groups_2_outlined,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        initialValue: groupDescriptionValue,
                        onChanged: (value) => groupDescriptionValue = value,
                        minLines: 3,
                        maxLines: 5,
                        maxLength: 500,
                        textCapitalization: TextCapitalization.sentences,
                        style: const TextStyle(
                          color: AppColors.darkGoldTextPrimary,
                          height: 1.4,
                        ),
                        decoration: _groupEditDecoration(
                          label: 'Description',
                          hint: 'What is this group about?',
                          icon: Icons.notes_rounded,
                        ).copyWith(alignLabelWithHint: true),
                      ),
                      if (formError != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.darkGoldDanger,
                              size: 17,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                formError!,
                                style: const TextStyle(
                                  color: AppColors.darkGoldDanger,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (isSaving) ...[
                        const SizedBox(height: 10),
                        const LinearProgressIndicator(
                          color: AppColors.darkGoldGold,
                          backgroundColor: AppColors.darkGoldSurface,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(22, 4, 22, 18),
            actions: [
              OutlinedButton(
                onPressed: isSaving
                    ? null
                    : () => Navigator.pop(dialogContext, false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.darkGoldTextSecondary,
                  side: const BorderSide(color: AppColors.darkGoldBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: isSaving ? null : saveDetails,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.darkGoldGold,
                  foregroundColor: AppColors.darkGoldBackground,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded, size: 18),
                label: Text(isSaving ? 'Saving' : 'Save changes'),
              ),
            ],
          );
        },
      ),
    );
    if (!mounted || saved != true) {
      return;
    }
    final savedName = groupNameValue.trim();
    final savedDescription = groupDescriptionValue.trim();
    setState(() {
      _group = {
        ..._group,
        'groupName': savedName,
        'groupDescription': savedDescription,
        if (savedImageUrl != null) 'groupImage': savedImageUrl,
      };
    });
  }

  InputDecoration _groupEditDecoration({
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: AppColors.darkGoldGold),
      filled: true,
      fillColor: AppColors.darkGoldSurface,
      counterStyle: const TextStyle(
        color: AppColors.darkGoldTextSecondary,
        fontSize: 10,
      ),
      labelStyle: const TextStyle(color: AppColors.darkGoldTextSecondary),
      hintStyle: TextStyle(
        color: AppColors.darkGoldTextSecondary.withValues(alpha: 0.7),
        fontSize: 12,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppColors.darkGoldBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppColors.darkGoldGold, width: 1.3),
      ),
    );
  }

  Future<void> _openMemberActions(Map<String, dynamic> member) async {
    final user = _userData(member);
    final id = _memberId(member);
    if (id.isEmpty) return;
    final role = member['role']?.toString() ?? 'member';
    final canManage =
        _isAdmin && role != 'main_admin' && id != widget.currentUserId;
    final canChangeRole = _isMainAdmin && role != 'main_admin';
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.darkGoldSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.darkGoldBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 18),
              _MemberAvatar(user: user, radius: 30),
              const SizedBox(height: 10),
              Text(
                '@${user['username'] ?? 'member'}',
                style: const TextStyle(
                  color: AppColors.darkGoldTextPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                role.replaceAll('_', ' ').toUpperCase(),
                style: const TextStyle(
                  color: AppColors.darkGoldGold,
                  fontSize: 10,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              _MemberActionTile(
                icon: Icons.person_outline_rounded,
                title: 'View profile',
                onTap: () {
                  Navigator.pop(sheetContext);
                  widget.onOpenProfile(id);
                },
              ),
              if (id != widget.currentUserId)
                _MemberActionTile(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: 'Message privately',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    widget.onMessageMember(member);
                  },
                ),
              if (canChangeRole && role != 'acting_admin')
                _MemberActionTile(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'Make acting admin',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    unawaited(_applyMemberAction(member, 'acting_admin'));
                  },
                ),
              if (canChangeRole && role == 'acting_admin')
                _MemberActionTile(
                  icon: Icons.person_outline_rounded,
                  title: 'Remove admin role',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    unawaited(_applyMemberAction(member, 'member'));
                  },
                ),
              if (canManage)
                _MemberActionTile(
                  icon: Icons.person_remove_outlined,
                  title: 'Remove member',
                  destructive: true,
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final confirmed = await _confirm(
                      title: 'Remove member?',
                      body:
                          'This person will no longer be able to access the group.',
                      confirmLabel: 'Remove',
                    );
                    if (confirmed) {
                      await widget.onMemberAction(member, 'remove');
                      await _loadGroup();
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _applyMemberAction(
    Map<String, dynamic> member,
    String action,
  ) async {
    await widget.onMemberAction(member, action);
    await _loadGroup();
  }

  Future<void> _reviewJoinRequest(
    Map<String, dynamic> request,
    String action,
  ) async {
    final user = request['userId'];
    final userId = user is Map
        ? user['_id']?.toString() ?? ''
        : user?.toString() ?? '';
    if (userId.isEmpty) return;
    final result = await _service.reviewGroupJoinRequest(
      widget.groupId,
      userId,
      action,
    );
    if (!mounted) return;
    if (!result.success) {
      _showMessage(result.error ?? 'Unable to review this request.');
      return;
    }
    await _loadGroup();
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: AppColors.darkGoldSurfaceLight,
            title: Text(
              title,
              style: const TextStyle(color: AppColors.darkGoldTextPrimary),
            ),
            content: Text(
              body,
              style: const TextStyle(color: AppColors.darkGoldTextSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(confirmLabel),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final members = _members;
    final query = _searchController.text.trim().toLowerCase();
    final visibleMembers = members.where((member) {
      final user = _userData(member);
      final username = user['username']?.toString().toLowerCase() ?? '';
      final fullName = user['fullName']?.toString().toLowerCase() ?? '';
      return query.isEmpty ||
          username.contains(query) ||
          fullName.contains(query);
    }).toList();
    final groupName = _group['groupName']?.toString() ?? widget.groupName;
    final image = _group['groupImage']?.toString() ?? '';
    final description = _group['groupDescription']?.toString().trim() ?? '';

    return Scaffold(
      backgroundColor: AppColors.darkGoldBackground,
      body: SafeArea(
        child: _loading && _group.isEmpty
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.darkGoldGold),
              )
            : _error != null && _group.isEmpty
            ? _PageError(message: _error!, onRetry: _loadGroup)
            : RefreshIndicator(
                color: AppColors.darkGoldGold,
                onRefresh: _loadGroup,
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: _buildGroupHeader(
                        name: groupName,
                        image: image,
                        memberCount: members.length,
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
                        child: Column(
                          children: [
                            if (_error != null)
                              _InlineError(
                                message: _error!,
                                onRetry: _loadGroup,
                              ),
                            _InfoCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (description.isNotEmpty)
                                    Text(
                                      description,
                                      style: const TextStyle(
                                        color: AppColors.darkGoldTextPrimary,
                                        height: 1.45,
                                      ),
                                    )
                                  else
                                    const Text(
                                      'No group description yet.',
                                      style: TextStyle(
                                        color: AppColors.darkGoldTextSecondary,
                                      ),
                                    ),
                                  const SizedBox(height: 12),
                                  _creationDetails(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            _quickActions(),
                            const SizedBox(height: 20),
                            _tabs(),
                            const SizedBox(height: 12),
                            if (_activeTab == 'Members') ...[
                              if (_canApproveJoinRequests) ...[
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'PENDING JOIN REQUESTS · ${_joinRequests.length}',
                                    style: const TextStyle(
                                      color: AppColors.darkGoldGold,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (_joinRequests.isEmpty)
                                  const _InfoCard(
                                    child: Text(
                                      'No pending join requests.',
                                      style: TextStyle(
                                        color: AppColors.darkGoldTextSecondary,
                                      ),
                                    ),
                                  )
                                else
                                  ..._joinRequests.map(_joinRequestTile),
                                const SizedBox(height: 14),
                              ],
                              TextField(
                                controller: _searchController,
                                onChanged: (_) => setState(() {}),
                                style: const TextStyle(
                                  color: AppColors.darkGoldTextPrimary,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Search members',
                                  prefixIcon: const Icon(Icons.search_rounded),
                                  filled: true,
                                  fillColor: AppColors.darkGoldSurface,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              if (visibleMembers.isEmpty)
                                const _EmptyState(
                                  icon: Icons.people_outline_rounded,
                                  title: 'No members found',
                                  message: 'Try a different search.',
                                )
                              else
                                ...visibleMembers.map(_memberTile),
                            ] else
                              _mediaSection(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildGroupHeader({
    required String name,
    required String image,
    required int memberCount,
  }) {
    final settings = _group['groupSettings'];
    final canEditInfo =
        _isAdmin ||
        (settings is Map && settings['whoCanEditInfo'] == 'members');
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.darkGoldSurfaceLight.withValues(alpha: 0.97),
            AppColors.darkGoldSurface.withValues(alpha: 0.95),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.darkGoldGold.withValues(alpha: 0.18),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Row(
        children: [
          _groupHeaderButton(
            icon: Icons.arrow_back_ios_new_rounded,
            tooltip: 'Back',
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [AppColors.darkGoldGold, AppColors.darkGoldGoldLight],
              ),
            ),
            child: CircleAvatar(
              radius: 21,
              backgroundColor: AppColors.darkGoldSurfaceLight,
              backgroundImage: image.isNotEmpty
                  ? NetworkImage(getAbsoluteImageUrl(image))
                  : null,
              child: image.isEmpty
                  ? const Icon(
                      Icons.groups_rounded,
                      color: AppColors.darkGoldGold,
                      size: 25,
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.darkGoldTextPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(
                      Icons.people_alt_outlined,
                      size: 14,
                      color: AppColors.darkGoldGold,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '$memberCount members',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.darkGoldTextSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    TextButton.icon(
                      onPressed: _muteGroup,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.darkGoldGold,
                        minimumSize: const Size(0, 30),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: BorderSide(
                          color: AppColors.darkGoldGold.withValues(alpha: 0.28),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(
                        Icons.notifications_off_outlined,
                        size: 14,
                      ),
                      label: const Text(
                        'Mute',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (canEditInfo) ...[
            const SizedBox(width: 4),
            _groupHeaderButton(
              icon: Icons.edit_outlined,
              tooltip: 'Edit group details',
              onPressed: _editGroupDetails,
            ),
          ],
        ],
      ),
    );
  }

  Widget _groupHeaderButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.darkGoldBackground.withValues(alpha: 0.48),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.darkGoldBorder),
      ),
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 17, color: AppColors.darkGoldTextPrimary),
      ),
    );
  }

  Widget _creationDetails() {
    final rawDate = _group['createdAt'];
    final date = rawDate == null ? null : DateTime.tryParse(rawDate.toString());
    final creatorId = _group['groupCreator']?.toString() ?? '';
    final creator = _members.cast<Map<String, dynamic>?>().firstWhere(
      (member) => member != null && _memberId(member) == creatorId,
      orElse: () => null,
    );
    final creatorName = creator == null
        ? null
        : _userData(creator)['username']?.toString();
    final details = <String>[
      if (date != null) 'Created ${DateFormat.yMMMd().format(date.toLocal())}',
      if (creatorName != null && creatorName.isNotEmpty) 'by @$creatorName',
    ];
    return Row(
      children: [
        const Icon(
          Icons.calendar_month_outlined,
          size: 16,
          color: AppColors.darkGoldGold,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            details.isEmpty
                ? 'Group creation details unavailable'
                : details.join(' · '),
            style: const TextStyle(
              color: AppColors.darkGoldTextSecondary,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _quickActions() {
    final actions = <Widget>[
      if (_canAddMembers)
        _QuickAction(
          icon: Icons.person_add_alt_1_rounded,
          label: 'Add members',
          onTap: () async {
            await widget.onAddMembers(false);
            await _loadGroup();
          },
        ),
      if (_canAddMembers)
        _QuickAction(
          icon: Icons.mark_email_unread_outlined,
          label: 'Invite',
          onTap: () async {
            await widget.onAddMembers(true);
            await _loadGroup();
          },
        ),
      if (_canAddMembers)
        _QuickAction(
          icon: Icons.link_rounded,
          label: 'Copy link',
          onTap: _copyInviteLink,
        ),
      if (_isAdmin)
        _QuickAction(
          icon: Icons.settings_outlined,
          label: 'Settings',
          onTap: _openSettings,
        ),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.darkGoldSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.darkGoldBorder),
      ),
      child: Row(
        children: [
          for (var index = 0; index < actions.length; index++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  left: index == 0 ? 0 : 3,
                  right: index == actions.length - 1 ? 0 : 3,
                ),
                child: actions[index],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => GroupSettingsPage(
          groupId: widget.groupId,
          initialGroup: _group,
          currentUserId: widget.currentUserId,
        ),
      ),
    );
    if (mounted) await _loadGroup();
  }

  Widget _tabs() {
    return Row(
      children: [
        _TabButton(
          label: 'Members',
          count: _members.length,
          selected: _activeTab == 'Members',
          onTap: () => setState(() => _activeTab = 'Members'),
        ),
        const SizedBox(width: 10),
        _TabButton(
          label: 'Shared media',
          count: _sharedMedia.length,
          selected: _activeTab == 'Shared media',
          onTap: () => setState(() => _activeTab = 'Shared media'),
        ),
      ],
    );
  }

  Widget _memberTile(Map<String, dynamic> member) {
    final user = _userData(member);
    final role = member['role']?.toString() ?? 'member';
    final accountStatus = user['accountStatus']?.toString();
    final statusLabel = accountStatus == 'deactivated'
        ? 'Account deactivated'
        : 'Online status unavailable';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _InfoCard(
        onTap: () => _openMemberActions(member),
        child: Row(
          children: [
            _MemberAvatar(user: user, radius: 23),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '@${user['username'] ?? 'member'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.darkGoldTextPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (user['fullName']?.toString().trim().isNotEmpty ==
                          true)
                        user['fullName'].toString(),
                      statusLabel,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.darkGoldTextSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            _RoleBadge(role: role),
            const SizedBox(width: 5),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.darkGoldTextSecondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _joinRequestTile(Map<String, dynamic> request) {
    final user = request['userId'];
    final userData = user is Map
        ? Map<String, dynamic>.from(user)
        : const <String, dynamic>{};
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _InfoCard(
        child: Row(
          children: [
            _MemberAvatar(user: userData, radius: 21),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '@${userData['username'] ?? 'Member'}',
                    style: const TextStyle(
                      color: AppColors.darkGoldTextPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Text(
                    'Requested to join',
                    style: TextStyle(
                      color: AppColors.darkGoldTextSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Decline request',
              onPressed: () => _reviewJoinRequest(request, 'reject'),
              icon: const Icon(
                Icons.close_rounded,
                color: AppColors.darkGoldTextSecondary,
              ),
            ),
            IconButton(
              tooltip: 'Approve request',
              onPressed: () => _reviewJoinRequest(request, 'approve'),
              icon: const Icon(
                Icons.check_rounded,
                color: AppColors.darkGoldGold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mediaSection() {
    final filtered = _sharedMedia.where((message) {
      final type = message['messageType']?.toString().toLowerCase();
      return _mediaFilter == 'All' ||
          (_mediaFilter == 'Photos' && type == 'image') ||
          (_mediaFilter == 'Videos' && type == 'video') ||
          (_mediaFilter == 'Audio' && type == 'audio') ||
          (_mediaFilter == 'Files' && type == 'file');
    }).toList();
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['All', 'Photos', 'Videos', 'Audio', 'Files']
                .map(
                  (label) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _mediaFilter == label,
                      onSelected: (_) => setState(() => _mediaFilter = label),
                      selectedColor: AppColors.darkGoldGold.withValues(
                        alpha: 0.18,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        if (filtered.isEmpty)
          const _EmptyState(
            icon: Icons.perm_media_outlined,
            title: 'No shared media yet',
            message: 'Photos, videos, audio and files will appear here.',
          )
        else
          ...filtered.map((message) {
            final type = message['messageType']?.toString().toLowerCase() ?? '';
            final attachment = Map<String, dynamic>.from(
              message['attachment'] as Map,
            );
            final sender = message['senderId'];
            final senderName = sender is Map
                ? sender['username']?.toString() ?? 'Member'
                : 'Member';
            final title = attachment['name']?.toString().trim();
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _InfoCard(
                onTap: () => widget.onOpenMedia(message),
                child: Row(
                  children: [
                    const Icon(
                      Icons.attach_file_rounded,
                      color: AppColors.darkGoldGold,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title != null && title.isNotEmpty
                                ? title
                                : type[0].toUpperCase() + type.substring(1),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.darkGoldTextPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '$senderName · ${type.toUpperCase()}',
                            style: const TextStyle(
                              color: AppColors.darkGoldTextSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.open_in_new_rounded,
                      size: 17,
                      color: AppColors.darkGoldTextSecondary,
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class GroupSettingsPage extends StatefulWidget {
  const GroupSettingsPage({
    super.key,
    required this.groupId,
    required this.initialGroup,
    required this.currentUserId,
  });

  final String groupId;
  final Map<String, dynamic> initialGroup;
  final String? currentUserId;

  @override
  State<GroupSettingsPage> createState() => _GroupSettingsPageState();
}

class _GroupSettingsPageState extends State<GroupSettingsPage> {
  final MessageService _service = MessageService();
  late Map<String, dynamic> _group;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _group = Map<String, dynamic>.from(widget.initialGroup);
  }

  List<Map<String, dynamic>> get _members =>
      (_group['groupMembers'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  Map<String, dynamic> get _settings => _group['groupSettings'] is Map
      ? Map<String, dynamic>.from(_group['groupSettings'] as Map)
      : <String, dynamic>{};

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final response = await _service.getGroupConversation(widget.groupId);
    if (!mounted) return;
    if (!response.success || response.data?['group'] is! Map) {
      setState(() {
        _loading = false;
        _error = response.error ?? 'Could not load group settings.';
      });
      return;
    }
    setState(() {
      _group = Map<String, dynamic>.from(response.data!['group'] as Map);
      _loading = false;
    });
  }

  String _memberId(Map member) {
    final user = member['userId'];
    return user is Map ? user['_id']?.toString() ?? '' : user?.toString() ?? '';
  }

  String _username(Map member) {
    final user = member['userId'];
    return user is Map ? user['username']?.toString() ?? 'Member' : 'Member';
  }

  Future<void> _saveSetting(String key, dynamic value) async {
    final result = await _service.updateGroup(
      groupId: widget.groupId,
      settings: {key: value},
    );
    if (!mounted) return;
    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error ?? 'Could not change setting.')),
      );
      return;
    }
    await _refresh();
  }

  Future<void> _setRole(Map<String, dynamic> member, String role) async {
    final result = await _service.setGroupMemberRole(
      widget.groupId,
      _memberId(member),
      role,
    );
    if (!mounted) return;
    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error ?? 'Could not update admin role.')),
      );
      return;
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    var role = 'member';
    for (final member in _members) {
      if (_memberId(member) == widget.currentUserId) {
        role = member['role']?.toString() ?? 'member';
        break;
      }
    }
    final canManageSettings = role == 'main_admin' || role == 'acting_admin';
    final mainAdmin = _members.where(
      (member) => member['role'] == 'main_admin',
    );
    final actingAdmins = _members.where(
      (member) => member['role'] == 'acting_admin',
    );
    return Scaffold(
      backgroundColor: AppColors.darkGoldBackground,
      appBar: AppBar(
        backgroundColor: AppColors.darkGoldBackground,
        title: const Text(
          'Group settings',
          style: TextStyle(color: AppColors.darkGoldTextPrimary),
        ),
        leading: IconButton(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: _loading && _group.isEmpty
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.darkGoldGold),
            )
          : _error != null && _group.isEmpty
          ? _PageError(message: _error!, onRetry: _refresh)
          : RefreshIndicator(
              color: AppColors.darkGoldGold,
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                children: [
                  if (_error != null)
                    _InlineError(message: _error!, onRetry: _refresh),
                  _SettingsSection(
                    title: 'Messaging permissions',
                    subtitle: 'Who can send messages to the group.',
                    children: [
                      _PermissionTile(
                        title: 'Send messages',
                        subtitle: 'Allow all members to write in chat',
                        value: _settings['whoCanSendMessages'] != 'admins',
                        enabled: canManageSettings,
                        onChanged: (value) => _saveSetting(
                          'whoCanSendMessages',
                          value ? 'everyone' : 'admins',
                        ),
                      ),
                    ],
                  ),
                  _SettingsSection(
                    title: 'Media permissions',
                    subtitle: 'Control sharing of photos, videos and files.',
                    children: [
                      _PermissionTile(
                        title: 'Share media',
                        subtitle: 'Allow all members to share attachments',
                        value: _settings['whoCanShareMedia'] != 'admins',
                        enabled: canManageSettings,
                        onChanged: (value) => _saveSetting(
                          'whoCanShareMedia',
                          value ? 'everyone' : 'admins',
                        ),
                      ),
                    ],
                  ),
                  _SettingsSection(
                    title: 'Member permissions',
                    subtitle: 'Manage adding members and group information.',
                    children: [
                      _PermissionTile(
                        title: 'Add members',
                        subtitle: 'Let members add or invite people',
                        value: _settings['whoCanAddMembers'] == 'members',
                        enabled: canManageSettings,
                        onChanged: (value) => _saveSetting(
                          'whoCanAddMembers',
                          value ? 'members' : 'admins',
                        ),
                      ),
                      _PermissionTile(
                        title: 'Edit group information',
                        subtitle: 'Let members update the name and description',
                        value: _settings['whoCanEditInfo'] == 'members',
                        enabled: canManageSettings,
                        onChanged: (value) => _saveSetting(
                          'whoCanEditInfo',
                          value ? 'members' : 'admins',
                        ),
                      ),
                    ],
                  ),
                  _SettingsSection(
                    title: 'Join approval',
                    subtitle: 'Choose who reviews requests to join.',
                    children: [
                      _PermissionTile(
                        title: 'Members can approve requests',
                        subtitle: 'Otherwise approval is limited to admins',
                        value:
                            _settings['whoCanApproveJoinRequests'] == 'members',
                        enabled: canManageSettings,
                        onChanged: (value) => _saveSetting(
                          'whoCanApproveJoinRequests',
                          value ? 'members' : 'admins',
                        ),
                      ),
                    ],
                  ),
                  _SettingsSection(
                    title: 'Group privacy',
                    subtitle:
                        'Private groups require an invitation or approval.',
                    children: [
                      _PermissionTile(
                        title: 'Private group',
                        subtitle: 'Require approval for people joining',
                        value: _settings['isPrivate'] != false,
                        enabled: canManageSettings,
                        onChanged: (value) => _saveSetting('isPrivate', value),
                      ),
                    ],
                  ),
                  _SettingsSection(
                    title: 'Admins',
                    subtitle: 'Main and acting admin roles for this group.',
                    children: [
                      ...mainAdmin.map(
                        (member) => _AdminMemberTile(
                          username: _username(member),
                          role: 'Main admin',
                        ),
                      ),
                      ...actingAdmins.map(
                        (member) => _AdminMemberTile(
                          username: _username(member),
                          role: 'Acting admin',
                          trailing: role == 'main_admin'
                              ? PopupMenuButton<String>(
                                  onSelected: (value) =>
                                      _setRole(member, value),
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'member',
                                      child: Text('Remove admin role'),
                                    ),
                                  ],
                                )
                              : null,
                        ),
                      ),
                      if (role == 'main_admin')
                        ..._members
                            .where((member) => member['role'] == 'member')
                            .map(
                              (member) => _AdminMemberTile(
                                username: _username(member),
                                role: 'Member',
                                trailing: PopupMenuButton<String>(
                                  onSelected: (value) =>
                                      _setRole(member, value),
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'acting_admin',
                                      child: Text('Make acting admin'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ],
                  ),
                  if (!canManageSettings)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Only group admins can change these settings.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.darkGoldTextSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _MemberAvatar extends StatelessWidget {
  const _MemberAvatar({required this.user, required this.radius});

  final Map<String, dynamic> user;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final image = user['profilePicture']?.toString() ?? '';
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.darkGoldSurfaceLight,
      backgroundImage: image.isEmpty
          ? null
          : NetworkImage(getAbsoluteImageUrl(image)),
      child: image.isEmpty
          ? const Icon(
              Icons.person_outline_rounded,
              color: AppColors.darkGoldGold,
            )
          : null,
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.darkGoldSurface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.darkGoldBorder),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.darkGoldSurfaceLight,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: AppColors.darkGoldGold.withValues(alpha: 0.18),
                  ),
                ),
                child: Icon(icon, color: AppColors.darkGoldGold, size: 19),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.darkGoldTextSecondary,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: selected
              ? AppColors.darkGoldGold.withValues(alpha: 0.12)
              : AppColors.darkGoldSurface,
          side: BorderSide(
            color: selected ? AppColors.darkGoldGold : AppColors.darkGoldBorder,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          padding: const EdgeInsets.symmetric(vertical: 13),
        ),
        child: Text(
          '$label · $count',
          style: TextStyle(
            color: selected
                ? AppColors.darkGoldGold
                : AppColors.darkGoldTextSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.role});

  final String role;

  @override
  Widget build(BuildContext context) {
    final label = switch (role) {
      'main_admin' => 'MAIN ADMIN',
      'acting_admin' => 'ADMIN',
      _ => 'MEMBER',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: role == 'member'
            ? AppColors.darkGoldSurfaceLight
            : AppColors.darkGoldGold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: role == 'member'
              ? AppColors.darkGoldBorder
              : AppColors.darkGoldGold.withValues(alpha: 0.3),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: role == 'member'
              ? AppColors.darkGoldTextSecondary
              : AppColors.darkGoldGold,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _MemberActionTile extends StatelessWidget {
  const _MemberActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive
        ? AppColors.darkGoldDanger
        : AppColors.darkGoldTextPrimary;
    return ListTile(
      leading: Icon(icon, color: destructive ? color : AppColors.darkGoldGold),
      title: Text(title, style: TextStyle(color: color)),
      onTap: onTap,
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Column(
        children: [
          Icon(icon, size: 34, color: AppColors.darkGoldGold),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.darkGoldTextPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.darkGoldTextSecondary),
          ),
        ],
      ),
    );
  }
}

class _PageError extends StatelessWidget {
  const _PageError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 36,
              color: AppColors.darkGoldGold,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.darkGoldTextSecondary),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.error_outline, color: AppColors.darkGoldDanger),
      title: Text(
        message,
        style: const TextStyle(color: AppColors.darkGoldTextSecondary),
      ),
      trailing: TextButton(onPressed: onRetry, child: const Text('Retry')),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: _InfoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppColors.darkGoldTextPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                color: AppColors.darkGoldTextSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  const _PermissionTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      activeTrackColor: AppColors.darkGoldGold,
      value: value,
      onChanged: enabled ? onChanged : null,
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.darkGoldTextPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          color: AppColors.darkGoldTextSecondary,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _AdminMemberTile extends StatelessWidget {
  const _AdminMemberTile({
    required this.username,
    required this.role,
    this.trailing,
  });

  final String username;
  final String role;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.shield_outlined, color: AppColors.darkGoldGold),
      title: Text(
        '@$username',
        style: const TextStyle(color: AppColors.darkGoldTextPrimary),
      ),
      subtitle: Text(
        role,
        style: const TextStyle(color: AppColors.darkGoldTextSecondary),
      ),
      trailing: trailing,
    );
  }
}
