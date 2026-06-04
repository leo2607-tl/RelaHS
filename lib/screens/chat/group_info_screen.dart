import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:homestay/core/responsive/responsive_extension.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/models/conversation.dart';
import 'package:homestay/services/chat_service.dart';

class GroupInfoScreen extends StatefulWidget {
  final Conversation conversation;
  final String currentUserId;
  final String currentUserName;

  const GroupInfoScreen({
    super.key,
    required this.conversation,
    required this.currentUserId,
    required this.currentUserName,
  });

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  final ChatService _service = ChatService();

  late Conversation _conv;
  bool _processing = false;
  bool _loadingBranchName = false;
  String _branchName = '';

  @override
  void initState() {
    super.initState();
    _conv = widget.conversation;
    _loadBranchName();
  }

  bool get _isAdmin => _conv.isAdmin(widget.currentUserId);

  String _normalizeName(Map<String, dynamic> data, {String fallback = ''}) {
    return (data['name'] ??
            data['fullname'] ??
            data['fullName'] ??
            data['displayName'] ??
            data['email'] ??
            fallback)
        .toString()
        .trim();
  }

  String _normalizeAvatarUrl(Map<String, dynamic> data) {
    return (data['avatarUrl'] ??
            data['photoUrl'] ??
            data['imageUrl'] ??
            '')
        .toString()
        .trim();
  }

  String _normalizeBranchName(Map<String, dynamic> data) {
    return (data['name'] ?? data['branchName'] ?? '').toString().trim();
  }

  Future<void> _loadBranchName() async {
    final branchId = _conv.branchId.trim();
    if (branchId.isEmpty) return;

    setState(() => _loadingBranchName = true);

    try {
      final snap = await FirebaseFirestore.instance
          .collection(ChatService.branchCollection)
          .doc(branchId)
          .get();

      if (!mounted) return;

      final data = snap.data() ?? {};
      setState(() {
        _branchName = _normalizeBranchName(data);
        _loadingBranchName = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingBranchName = false);
    }
  }

  Future<void> _reload() async {
    final snap = await FirebaseFirestore.instance
        .collection('conversations')
        .doc(_conv.id)
        .get();

    if (!mounted || !snap.exists) return;

    setState(() {
      _conv = Conversation.fromDoc(snap);
    });

    await _loadBranchName();
  }

  void _setProcessing(bool value) {
    if (mounted) {
      setState(() => _processing = value);
    }
  }

  void _showSnack(String text, {bool isError = false}) {
    if (!mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? AppColors.error : AppColors.primary,
        ),
      );
  }

  Future<bool> _confirm({
    required String title,
    required String content,
    required String confirmLabel,
    bool isDestructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22.r),
        ),
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              confirmLabel,
              style: TextStyle(
                color: isDestructive ? AppColors.error : AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _removeMember(String targetId, String targetName) async {
    final confirmed = await _confirm(
      title: 'Xóa thành viên',
      content: 'Xóa "$targetName" khỏi nhóm?',
      confirmLabel: 'Xóa',
      isDestructive: true,
    );
    if (!confirmed) return;

    _setProcessing(true);

    final result = await _service.removeMemberFromGroup(
      conversationId: _conv.id,
      actorId: widget.currentUserId,
      actorName: widget.currentUserName,
      targetUserId: targetId,
      targetUserName: targetName,
    );

    _setProcessing(false);
    _showSnack(result, isError: result.startsWith('Lỗi'));

    if (!result.startsWith('Lỗi')) {
      await _reload();
    }
  }

  Future<void> _openAddMembers() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddMemberSheet(
        conversation: _conv,
        actorId: widget.currentUserId,
        actorName: widget.currentUserName,
        service: _service,
        onAdded: _reload,
      ),
    );
  }

  Future<void> _closeGroup() async {
    final confirmed = await _confirm(
      title: 'Đóng nhóm',
      content:
          'Nhóm sẽ bị đóng. Các thành viên không thể gửi tin nhắn mới. Hành động này không thể hoàn tác.',
      confirmLabel: 'Đóng nhóm',
      isDestructive: true,
    );
    if (!confirmed) return;

    _setProcessing(true);

    final result = await _service.closeConversation(
      conversationId: _conv.id,
      actorId: widget.currentUserId,
      actorName: widget.currentUserName,
    );

    _setProcessing(false);
    _showSnack(result, isError: result.startsWith('Lỗi'));

    if (!result.startsWith('Lỗi')) {
      await _reload();
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = context.horizontalPadding.w;
    final maxWidth = context.contentMaxWidth;

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.primaryBg,
              AppColors.secondaryBg,
              AppColors.tertiaryBg,
              AppColors.primaryBg,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          10.h,
                          horizontalPadding,
                          0,
                        ),
                        child: _buildTopBar(),
                      ),
                      SizedBox(height: 12.h),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                          ),
                          child: _buildBody(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_processing)
                Container(
                  color: Colors.black.withOpacity(0.18),
                  alignment: Alignment.center,
                  child: Container(
                    width: 84.w,
                    height: 84.w,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(24.r),
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.88),
        borderRadius: BorderRadius.circular(26.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withOpacity(0.08),
            blurRadius: 20.r,
            offset: Offset(0, 10.h),
          ),
        ],
      ),
      child: Row(
        children: [
          _CircleGlassButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () => Navigator.pop(context),
          ),
          SizedBox(width: 12.w),
          Container(
            width: 44.w,
            height: 44.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.primaryGlowGradient,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.info_outline_rounded,
              color: Colors.white,
              size: 22.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              'Thông tin nhóm',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.only(bottom: 18.h),
      children: [
        _buildHeroCard(),
        SizedBox(height: 12.h),
        _buildMembersPanel(),
        if (_isAdmin && _conv.isActive) ...[
          SizedBox(height: 12.h),
          _buildAdminPanel(),
        ],
      ],
    );
  }

  Widget _buildHeroCard() {
    final branchLabel = _branchName.trim().isNotEmpty
        ? _branchName.trim()
        : (_loadingBranchName ? 'Đang tải cơ sở...' : '');

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30.r),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFFFFF),
            AppColors.elevatedCard,
            AppColors.tertiaryBg,
          ],
        ),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.secondary.withOpacity(0.10),
            blurRadius: 24.r,
            offset: Offset(0, 12.h),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(18.w),
        child: Column(
          children: [
            Container(
              width: 78.w,
              height: 78.w,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    AppColors.secondary,
                    AppColors.primary,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.groups_rounded,
                color: Colors.white,
                size: 38.sp,
              ),
            ),
            SizedBox(height: 14.h),
            Text(
              _conv.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              '${_conv.memberIds.length} thành viên',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.8.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (branchLabel.isNotEmpty) ...[
              SizedBox(height: 8.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
                decoration: BoxDecoration(
                  color: AppColors.primaryBg,
                  borderRadius: BorderRadius.circular(999.r),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.business_outlined,
                      size: 14.sp,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 6.w),
                    Flexible(
                      child: Text(
                        branchLabel,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 11.6.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (!_conv.isActive) ...[
              SizedBox(height: 10.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999.r),
                ),
                child: Text(
                  'Nhóm đã đóng',
                  style: TextStyle(
                    color: AppColors.error,
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMembersPanel() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.64),
        borderRadius: BorderRadius.circular(30.r),
        border: Border.all(color: Colors.white.withOpacity(0.74)),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withOpacity(0.08),
            blurRadius: 24.r,
            offset: Offset(0, 12.h),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30.r),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 10.h),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Thành viên',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            '${_conv.memberIds.length} người trong nhóm hiện tại',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11.8.sp,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isAdmin && _conv.isActive)
                      GestureDetector(
                        onTap: _openAddMembers,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 8.h,
                          ),
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryGlowGradient,
                            borderRadius: BorderRadius.circular(999.r),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withOpacity(0.18),
                                blurRadius: 14.r,
                                offset: Offset(0, 6.h),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.person_add_alt_1_rounded,
                                color: Colors.white,
                                size: 16.sp,
                              ),
                              SizedBox(width: 6.w),
                              Text(
                                'Thêm',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Divider(height: 1, color: AppColors.border),
              ..._conv.memberIds.map(_buildMemberTile),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMemberTile(String uid) {
    final fallbackName = (_conv.memberNames[uid] ?? uid).trim();
    final isUidAdmin = _conv.isAdmin(uid);
    final isMe = uid == widget.currentUserId;
    final canRemove = _isAdmin && !isMe && _conv.isActive && !isUidAdmin;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(ChatService.userCollection)
          .doc(uid)
          .snapshots(),
      builder: (context, snap) {
        final data = snap.data?.data() ?? {};
        final name = _normalizeName(data, fallback: fallbackName);
        final email = (data['email'] ?? '').toString().trim();
        final avatarUrl = _normalizeAvatarUrl(data);

        return Column(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
              child: Row(
                children: [
                  _UserAvatar(
                    avatarUrl: avatarUrl,
                    name: name,
                    isAdmin: isUidAdmin,
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                isMe ? '$name (Bạn)' : name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13.6.sp,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (isUidAdmin) ...[
                              SizedBox(width: 6.w),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.w,
                                  vertical: 4.h,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondary.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(999.r),
                                ),
                                child: Text(
                                  'Admin',
                                  style: TextStyle(
                                    color: AppColors.secondary,
                                    fontSize: 10.2.sp,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (email.isNotEmpty) ...[
                          SizedBox(height: 4.h),
                          Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11.4.sp,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (canRemove) ...[
                    SizedBox(width: 8.w),
                    GestureDetector(
                      onTap: () => _removeMember(uid, name),
                      child: Container(
                        width: 34.w,
                        height: 34.w,
                        decoration: BoxDecoration(
                          color: AppColors.error.withOpacity(0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.remove_circle_outline_rounded,
                          color: AppColors.error,
                          size: 19.sp,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Divider(
              height: 1,
              color: AppColors.border,
              indent: 70.w,
              endIndent: 14.w,
            ),
          ],
        );
      },
    );
  }

  Widget _buildAdminPanel() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.86),
        borderRadius: BorderRadius.circular(28.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.error.withOpacity(0.06),
            blurRadius: 18.r,
            offset: Offset(0, 8.h),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(14.w),
        child: Row(
          children: [
            Container(
              width: 46.w,
              height: 46.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.error.withOpacity(0.12),
              ),
              child: Icon(
                Icons.lock_outline_rounded,
                color: AppColors.error,
                size: 22.sp,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Đóng nhóm',
                    style: TextStyle(
                      color: AppColors.error,
                      fontSize: 13.6.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    'Sau khi đóng, thành viên sẽ không thể gửi tin nhắn mới.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.8.sp,
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 10.w),
            GestureDetector(
              onTap: _closeGroup,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: AppColors.error,
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: Text(
                  'Đóng',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserAvatar extends StatelessWidget {
  final String avatarUrl;
  final String name;
  final bool isAdmin;

  const _UserAvatar({
    required this.avatarUrl,
    required this.name,
    required this.isAdmin,
  });

  @override
  Widget build(BuildContext context) {
    if (avatarUrl.trim().isNotEmpty) {
      return Container(
        width: 52.w,
        height: 52.w,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: isAdmin ? AppColors.secondary : Colors.white,
            width: 2,
          ),
          image: DecorationImage(
            image: NetworkImage(avatarUrl),
            fit: BoxFit.cover,
          ),
        ),
      );
    }

    return Container(
      width: 52.w,
      height: 52.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: isAdmin
            ? const LinearGradient(
                colors: [AppColors.secondary, AppColors.primary],
              )
            : AppColors.primaryGlowGradient,
      ),
      alignment: Alignment.center,
      child: Text(
        name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?',
        style: TextStyle(
          color: Colors.white,
          fontSize: 18.sp,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CircleGlassButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleGlassButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999.r),
      onTap: onTap,
      child: Ink(
        width: 40.w,
        height: 40.w,
        decoration: BoxDecoration(
          color: AppColors.glass,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(
          icon,
          color: AppColors.textPrimary,
          size: 18.sp,
        ),
      ),
    );
  }
}

class _AddMemberSheet extends StatefulWidget {
  final Conversation conversation;
  final String actorId;
  final String actorName;
  final ChatService service;
  final VoidCallback onAdded;

  const _AddMemberSheet({
    required this.conversation,
    required this.actorId,
    required this.actorName,
    required this.service,
    required this.onAdded,
  });

  @override
  State<_AddMemberSheet> createState() => _AddMemberSheetState();
}

class _AddMemberSheetState extends State<_AddMemberSheet> {
  List<_CandidateUser> _users = [];
  final Set<String> _selectedIds = {};
  bool _loading = true;
  bool _saving = false;

  String _normalizeName(Map<String, dynamic> data) {
    return (data['name'] ??
            data['fullname'] ??
            data['fullName'] ??
            data['displayName'] ??
            data['email'] ??
            '')
        .toString()
        .trim();
  }

  String _normalizeAvatarUrl(Map<String, dynamic> data) {
    return (data['avatarUrl'] ??
            data['photoUrl'] ??
            data['imageUrl'] ??
            '')
        .toString()
        .trim();
  }

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    try {
      final branchId = widget.conversation.branchId;
      Query<Map<String, dynamic>> q = FirebaseFirestore.instance
          .collection(ChatService.userCollection)
          .where('isDisabled', isEqualTo: false);

      if (branchId.isNotEmpty) {
        q = q.where('branchId', isEqualTo: branchId);
      }

      final snap = await q.get();
      final existing = widget.conversation.memberIds.toSet();

      final items = snap.docs
          .where((d) => !existing.contains(d.id))
          .map((d) {
            final data = d.data();
            return _CandidateUser(
              uid: d.id,
              name: _normalizeName(data).isNotEmpty
                  ? _normalizeName(data)
                  : d.id,
              avatarUrl: _normalizeAvatarUrl(data),
              email: (data['email'] ?? '').toString().trim(),
            );
          })
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

      if (!mounted) return;
      setState(() {
        _users = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_selectedIds.isEmpty) return;

    setState(() => _saving = true);

    final result = await widget.service.addMembersToGroup(
      conversationId: widget.conversation.id,
      actorId: widget.actorId,
      actorName: widget.actorName,
      newMemberIds: _selectedIds.toList(),
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result)),
      );
    }

    if (!result.startsWith('Lỗi')) {
      widget.onAdded();
      if (mounted) Navigator.pop(context);
    } else {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = context.horizontalPadding.w;
    final maxWidth = context.contentMaxWidth;

    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Container(
            margin: EdgeInsets.fromLTRB(
              horizontalPadding,
              0,
              horizontalPadding,
              12.h,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.96),
              borderRadius: BorderRadius.vertical(top: Radius.circular(30.r)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadow.withOpacity(0.12),
                  blurRadius: 28.r,
                  offset: Offset(0, -8.h),
                ),
              ],
            ),
            child: DraggableScrollableSheet(
              initialChildSize: 0.72,
              minChildSize: 0.42,
              maxChildSize: 0.92,
              expand: false,
              builder: (_, scrollCtrl) {
                return Column(
                  children: [
                    SizedBox(height: 10.h),
                    Container(
                      width: 40.w,
                      height: 4.h,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(999.r),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 8.h),
                      child: Row(
                        children: [
                          Text(
                            'Thêm thành viên',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          if (_selectedIds.isNotEmpty)
                            TextButton(
                              onPressed: _saving ? null : _save,
                              child: _saving
                                  ? SizedBox(
                                      width: 18.w,
                                      height: 18.w,
                                      child: const CircularProgressIndicator(
                                        color: AppColors.primary,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      'Thêm (${_selectedIds.length})',
                                      style: TextStyle(
                                        color: AppColors.primary,
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                            ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: AppColors.border),
                    Expanded(
                      child: _loading
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.primary,
                              ),
                            )
                          : _users.isEmpty
                              ? Center(
                                  child: Text(
                                    'Không có người dùng nào để thêm',
                                    style: TextStyle(
                                      color: AppColors.textTertiary,
                                      fontSize: 13.sp,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  controller: scrollCtrl,
                                  itemCount: _users.length,
                                  itemBuilder: (_, i) {
                                    final u = _users[i];
                                    final selected =
                                        _selectedIds.contains(u.uid);

                                    return CheckboxListTile(
                                      value: selected,
                                      activeColor: AppColors.primary,
                                      onChanged: (_) {
                                        setState(() {
                                          if (selected) {
                                            _selectedIds.remove(u.uid);
                                          } else {
                                            _selectedIds.add(u.uid);
                                          }
                                        });
                                      },
                                      title: Text(
                                        u.name,
                                        style: TextStyle(
                                          color: AppColors.textPrimary,
                                          fontSize: 14.sp,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      subtitle: u.email.isNotEmpty
                                          ? Text(
                                              u.email,
                                              style: TextStyle(
                                                color: AppColors.textSecondary,
                                                fontSize: 11.5.sp,
                                              ),
                                            )
                                          : null,
                                      secondary: _UserAvatar(
                                        avatarUrl: u.avatarUrl,
                                        name: u.name,
                                        isAdmin: false,
                                      ),
                                      controlAffinity:
                                          ListTileControlAffinity.trailing,
                                    );
                                  },
                                ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _CandidateUser {
  final String uid;
  final String name;
  final String avatarUrl;
  final String email;

  const _CandidateUser({
    required this.uid,
    required this.name,
    required this.avatarUrl,
    required this.email,
  });
}