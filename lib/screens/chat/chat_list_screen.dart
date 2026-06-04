import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';

import 'package:homestay/core/responsive/responsive_extension.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/models/conversation.dart';
import 'package:homestay/screens/chat/chat_room_screen.dart';
import 'package:homestay/screens/chat/create_group_screen.dart';
import 'package:homestay/services/chat_service.dart';
import 'package:homestay/services/user_services.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final ChatService _service = ChatService();

  Map<String, dynamic>? _currentUser;
  bool _loadingUser = true;
  bool _openingBranchAdminChat = false;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      final doc = await UserServices().getUserDoc();
      if (!mounted) return;

      setState(() {
        _currentUser = doc?.data() as Map<String, dynamic>?;
        _loadingUser = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingUser = false;
      });
    }
  }

  String get _uid => (_currentUser?['uid'] ?? '').toString();

  String get _name =>
      (_currentUser?['name'] ??
              _currentUser?['fullname'] ??
              _currentUser?['fullName'] ??
              _currentUser?['displayName'] ??
              _currentUser?['email'] ??
              '')
          .toString();

  bool get _isAdmin => _currentUser?['isAdmin'] == true;
  bool get _isStaff => _currentUser?['isStaff'] == true;
  String get _branchId => (_currentUser?['branchId'] ?? '').toString();

  String get _role {
    if (_isAdmin) return 'admin';
    if (_isStaff) return 'staff';
    return 'user';
  }

  bool get _showBranchAdminButton => !_isAdmin;

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.error : AppColors.textPrimary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _openBranchAdminChat() async {
    if (_openingBranchAdminChat) return;

    if (_uid.isEmpty) {
      _showSnack('Không thể xác định người dùng hiện tại', isError: true);
      return;
    }

    if (_name.trim().isEmpty) {
      _showSnack('Không thể xác định tên người dùng', isError: true);
      return;
    }

    setState(() {
      _openingBranchAdminChat = true;
    });

    try {
      final result = await _service.createOrGetBranchAdminConversation(
        currentUserId: _uid,
        currentUserName: _name,
      );

      if (!mounted) return;

      final error = (result['error'] ?? '').toString();
      final convId = (result['convId'] ?? '').toString();

      if (error.isNotEmpty) {
        _showSnack(error, isError: true);
        return;
      }

      if (convId.isEmpty) {
        _showSnack('Không thể mở cuộc trò chuyện với admin', isError: true);
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            conversationId: convId,
            currentUserId: _uid,
            currentUserName: _name,
            currentUserRole: _role,
            initialClearedAt: null,
          ),
        ),
      );
    } catch (e) {
      _showSnack('Lỗi: $e', isError: true);
    } finally {
      if (!mounted) return;
      setState(() {
        _openingBranchAdminChat = false;
      });
    }
  }

  void _openRoom(Conversation conv) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          conversationId: conv.id,
          currentUserId: _uid,
          currentUserName: _name,
          currentUserRole: _role,
          initialClearedAt: conv.clearedAt(_uid),
        ),
      ),
    );
  }

  void _openCreateGroup() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateGroupScreen(
          creatorId: _uid,
          creatorName: _name,
          defaultBranchId: _branchId,
        ),
      ),
    );
  }

  Future<void> _clearChat(Conversation conv) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa lịch sử chat'),
        content: const Text(
          'Bạn sẽ không còn thấy các tin nhắn cũ. Điều này chỉ ảnh hưởng phía bạn, không ảnh hưởng người khác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Xóa',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final result = await _service.clearConversationForUser(
      conversationId: conv.id,
      userId: _uid,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result)),
    );
  }

  void _showOptions(Conversation conv) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28.r),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withOpacity(0.92),
                        AppColors.elevatedCard.withOpacity(0.88),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(28.r),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.78),
                      width: 1.1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.shadow.withOpacity(0.10),
                        blurRadius: 24.r,
                        offset: Offset(0, 12.h),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(height: 10.h),
                      Container(
                        width: 42.w,
                        height: 5.h,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(99.r),
                        ),
                      ),
                      SizedBox(height: 10.h),
                      Padding(
                        padding: EdgeInsets.fromLTRB(16.w, 6.h, 16.w, 18.h),
                        child: _SheetActionTile(
                          icon: Icons.delete_sweep_rounded,
                          iconColor: AppColors.error,
                          title: 'Xóa lịch sử chat',
                          subtitle: 'Chỉ xóa phía bạn, không ảnh hưởng người khác',
                          onTap: () {
                            Navigator.pop(ctx);
                            _clearChat(conv);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _previewText(Conversation conv) {
    if (conv.lastMessageText.isEmpty) return 'Chưa có tin nhắn';

    final t = conv.lastMessageType;

    if (t == 'image') return 'Hình ảnh';
    if (t == 'file') return 'Tệp đính kèm';
    if (t == 'system') return conv.lastMessageText;

    if (conv.isGroup()) {
      if (conv.lastMessageSenderId == _uid) {
        return 'Bạn: ${conv.lastMessageText}';
      }

      final senderName = conv.memberNames[conv.lastMessageSenderId] ?? '';
      return senderName.isNotEmpty
          ? '$senderName: ${conv.lastMessageText}'
          : conv.lastMessageText;
    }

    return conv.lastMessageText;
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inDays == 0) return DateFormat('HH:mm').format(dt);
    if (diff.inDays < 7) return DateFormat('E', 'vi').format(dt);
    return DateFormat('dd/MM').format(dt);
  }

  String _getPeerId(Conversation c) {
    if (c.isGroup()) return '';
    final members = List<String>.from(c.memberIds);
    if (members.isEmpty) return '';
    return members.firstWhere(
      (id) => id != _uid,
      orElse: () => '',
    );
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = context.horizontalPadding.w;
    final maxWidth = context.contentMaxWidth;
    final topGap = context.isTablet ? 16.h : 12.h;
    final sectionGap = context.isTablet ? 20.h : 16.h;

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      floatingActionButton: (!_loadingUser && _isAdmin)
          ? FloatingActionButton(
              onPressed: _openCreateGroup,
              backgroundColor: Colors.transparent,
              elevation: 0,
              child: Container(
                width: 60.w,
                height: 60.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.primaryGlowGradient,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withOpacity(0.24),
                      blurRadius: 18.r,
                      offset: Offset(0, 8.h),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.group_add_rounded,
                  color: Colors.white,
                  size: 26.sp,
                ),
              ),
            )
          : null,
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
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      topGap,
                      horizontalPadding,
                      0,
                    ),
                    child: _ChatHeroHeader(
                      isAdmin: _isAdmin,
                      isStaff: _isStaff,
                    ),
                  ),
                  SizedBox(height: sectionGap),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                      child: _buildBody(),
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

  Widget _buildBody() {
    if (_loadingUser) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_uid.isEmpty) {
      return const _EmptyStateCard(
        icon: Icons.person_off_rounded,
        accent: AppColors.error,
        title: 'Không thể tải thông tin người dùng',
        message: 'Hãy kiểm tra dữ liệu tài khoản hoặc đăng nhập lại.',
      );
    }

    return StreamBuilder<List<Conversation>>(
      stream: _service.getConversationsStreamForUser(_uid),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        final convs = snap.data ?? [];

        return Column(
          children: [
            if (_showBranchAdminButton) ...[
              _BranchAdminQuickCard(
                opening: _openingBranchAdminChat,
                branchId: _branchId,
                onTap: _openingBranchAdminChat ? null : _openBranchAdminChat,
              ),
              SizedBox(height: 14.h),
            ],
            Expanded(
              child: convs.isEmpty
                  ? _EmptyStateCard(
                      icon: Icons.mark_chat_read_outlined,
                      accent: AppColors.accentPink,
                      title: _showBranchAdminButton
                          ? 'Chưa có cuộc trò chuyện nào'
                          : 'Chưa có tin nhắn nào',
                      message:
                          'Khi có cuộc trò chuyện mới, danh sách sẽ xuất hiện tại đây.',
                    )
                  : ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.only(bottom: 100.h),
                      itemCount: convs.length,
                      itemBuilder: (_, i) {
                        final conv = convs[i];
                        return Padding(
                          padding: EdgeInsets.only(bottom: 12.h),
                          child: _ConversationCard(
                            service: _service,
                            conversation: conv,
                            currentUserId: _uid,
                            peerId: _getPeerId(conv),
                            previewText: _previewText(conv),
                            formattedTime: conv.lastMessageAt != null
                                ? _formatTime(conv.lastMessageAt!)
                                : null,
                            onTap: () => _openRoom(conv),
                            onLongPress: () => _showOptions(conv),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _ChatHeroHeader extends StatelessWidget {
  final bool isAdmin;
  final bool isStaff;

  const _ChatHeroHeader({
    required this.isAdmin,
    required this.isStaff,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final role = isAdmin
        ? 'Admin'
        : isStaff
            ? 'Nhân viên'
            : 'Người dùng';

    final lottieHeight = context.isDesktop
        ? 210.h
        : context.isTablet
            ? 190.h
            : 155.h;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32.r),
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
            color: AppColors.primary.withOpacity(0.10),
            blurRadius: 26.r,
            offset: Offset(0, 14.h),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32.r),
        child: Stack(
          children: [
            Positioned(
              top: -20.w,
              left: -12.w,
              child: _BlurOrb(
                size: 96.w,
                color: AppColors.secondary.withOpacity(0.18),
              ),
            ),
            Positioned(
              top: 16.h,
              right: -16.w,
              child: _BlurOrb(
                size: 100.w,
                color: AppColors.accentPink.withOpacity(0.18),
              ),
            ),
            Positioned(
              bottom: -28.h,
              right: 30.w,
              child: _BlurOrb(
                size: 120.w,
                color: AppColors.primary.withOpacity(0.14),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(18.w, 18.h, 18.w, 18.h),
              child: Column(
                children: [
                  Row(
                    children: [
                      _RolePill(role: role),
                      const Spacer(),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 8.h,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.66),
                          borderRadius: BorderRadius.circular(999.r),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          DateFormat('dd/MM/yyyy').format(now),
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 14.h),
                  SizedBox(
                    height: lottieHeight,
                    child: Lottie.network(
                      'https://lottie.host/4be03d61-24f0-4592-95bc-ca5ed6e33aeb/090iH9iLfj.json',
                      fit: BoxFit.contain,
                      frameRate: FrameRate.max,
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    'Không gian trò chuyện',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: context.isTablet ? 24.sp : 20.sp,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.1,
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    'Theo dõi trò chuyện và kết nối admin cơ sở.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.8.sp,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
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

class _BranchAdminQuickCard extends StatelessWidget {
  final bool opening;
  final String branchId;
  final VoidCallback? onTap;

  const _BranchAdminQuickCard({
    required this.opening,
    required this.branchId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasBranch = branchId.trim().isNotEmpty;

    return GestureDetector(
      onTap: hasBranch ? onTap : null,
      child: Opacity(
        opacity: hasBranch ? 1 : 0.92,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28.r),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withOpacity(0.86),
                AppColors.secondaryBg.withOpacity(0.92),
                AppColors.tertiaryBg.withOpacity(0.92),
              ],
            ),
            border: Border.all(
              color: hasBranch
                  ? AppColors.secondary.withOpacity(0.25)
                  : AppColors.error.withOpacity(0.20),
            ),
            boxShadow: [
              BoxShadow(
                color: (hasBranch ? AppColors.secondary : AppColors.error)
                    .withOpacity(0.10),
                blurRadius: 22.r,
                offset: Offset(0, 10.h),
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Row(
              children: [
                Container(
                  width: 54.w,
                  height: 54.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: hasBranch
                        ? AppColors.mintGlowGradient
                        : const LinearGradient(
                            colors: [
                              AppColors.error,
                              AppColors.accentPink,
                            ],
                          ),
                    boxShadow: [
                      BoxShadow(
                        color: (hasBranch ? AppColors.secondary : AppColors.error)
                            .withOpacity(0.24),
                        blurRadius: 18.r,
                        offset: Offset(0, 8.h),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: opening
                      ? SizedBox(
                          width: 22.w,
                          height: 22.w,
                          child: const CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.3,
                          ),
                        )
                      : Icon(
                          Icons.support_agent_rounded,
                          color: Colors.white,
                          size: 24.sp,
                        ),
                ),
                SizedBox(width: 14.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Chat với admin cơ sở',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 5.h),
                      Text(
                        hasBranch
                            ? 'Liên hệ nhanh admin đang phụ trách cơ sở của bạn.'
                            : 'Bạn chưa được gán cơ sở, nên chưa thể mở chat admin.',
                        style: TextStyle(
                          color: hasBranch
                              ? AppColors.textSecondary
                              : AppColors.error,
                          fontSize: 12.sp,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: AppColors.textTertiary,
                  size: 16.sp,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ConversationCard extends StatelessWidget {
  final ChatService service;
  final Conversation conversation;
  final String currentUserId;
  final String peerId;
  final String previewText;
  final String? formattedTime;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _ConversationCard({
    required this.service,
    required this.conversation,
    required this.currentUserId,
    required this.peerId,
    required this.previewText,
    required this.formattedTime,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final unread = conversation.unreadCount(currentUserId);
    final isGroup = conversation.isGroup();
    final title = conversation.displayTitle(currentUserId);
    final accent = isGroup ? AppColors.secondary : AppColors.primary;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26.r),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: unread > 0
                ? [
                    Colors.white.withOpacity(0.94),
                    accent.withOpacity(0.08),
                  ]
                : [
                    Colors.white.withOpacity(0.90),
                    AppColors.elevatedCard.withOpacity(0.92),
                  ],
          ),
          border: Border.all(
            color: unread > 0
                ? accent.withOpacity(0.22)
                : AppColors.border,
          ),
          boxShadow: [
            BoxShadow(
              color: unread > 0
                  ? accent.withOpacity(0.10)
                  : AppColors.shadow.withOpacity(0.08),
              blurRadius: 20.r,
              offset: Offset(0, 10.h),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(14.w),
          child: Row(
            children: [
              isGroup
                  ? _ConversationAvatar(isGroup: true, unread: unread)
                  : _DirectAvatar(
                      service: service,
                      peerId: peerId,
                      unread: unread,
                    ),
              SizedBox(width: 14.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 14.5.sp,
                              fontWeight: unread > 0
                                  ? FontWeight.w800
                                  : FontWeight.w700,
                            ),
                          ),
                        ),
                        if (formattedTime != null) ...[
                          SizedBox(width: 10.w),
                          Text(
                            formattedTime!,
                            style: TextStyle(
                              color: unread > 0
                                  ? accent
                                  : AppColors.textTertiary,
                              fontSize: 11.sp,
                              fontWeight: unread > 0
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: 6.h),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            previewText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: unread > 0
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                              fontSize: 12.4.sp,
                              fontWeight: unread > 0
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              height: 1.35,
                            ),
                          ),
                        ),
                        if (unread > 0) ...[
                          SizedBox(width: 10.w),
                          Container(
                            constraints: BoxConstraints(minWidth: 24.w),
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 4.h,
                            ),
                            decoration: BoxDecoration(
                              gradient: isGroup
                                  ? AppColors.mintGlowGradient
                                  : AppColors.primaryGlowGradient,
                              borderRadius: BorderRadius.circular(999.r),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withOpacity(0.22),
                                  blurRadius: 14.r,
                                  offset: Offset(0, 6.h),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              unread > 99 ? '99+' : '$unread',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.5.sp,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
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
}

class _DirectAvatar extends StatelessWidget {
  final ChatService service;
  final String peerId;
  final int unread;

  const _DirectAvatar({
    required this.service,
    required this.peerId,
    required this.unread,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: service.getUserAvatarUrl(peerId),
      builder: (context, snapshot) {
        final avatarUrl = snapshot.data?.trim() ?? '';

        if (avatarUrl.isNotEmpty) {
          return Container(
            width: 56.w,
            height: 56.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(unread > 0 ? 0.24 : 0.14),
                  blurRadius: unread > 0 ? 18.r : 12.r,
                  offset: Offset(0, 7.h),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withOpacity(0.95),
                        width: 2,
                      ),
                    ),
                    child: ClipOval(
                      child: Image.network(
                        avatarUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) {
                          return const _AvatarFallback();
                        },
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: AppColors.primaryGlowGradient,
                            ),
                            child: const Center(
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                if (unread > 0)
                  Positioned(
                    right: 2.w,
                    top: 2.h,
                    child: Container(
                      width: 12.w,
                      height: 12.w,
                      decoration: BoxDecoration(
                        color: AppColors.accentPink,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }

        return _ConversationAvatar(isGroup: false, unread: unread);
      },
    );
  }
}

class _AvatarFallback extends StatelessWidget {
  const _AvatarFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.primaryGlowGradient,
      ),
      child: Center(
        child: Icon(
          Icons.person_rounded,
          color: Colors.white,
          size: 24.sp,
        ),
      ),
    );
  }
}

class _ConversationAvatar extends StatelessWidget {
  final bool isGroup;
  final int unread;

  const _ConversationAvatar({
    required this.isGroup,
    required this.unread,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = isGroup
        ? AppColors.mintGlowGradient
        : AppColors.primaryGlowGradient;

    final glowColor = isGroup ? AppColors.secondary : AppColors.primary;

    return Container(
      width: 56.w,
      height: 56.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: gradient,
        boxShadow: [
          BoxShadow(
            color: glowColor.withOpacity(unread > 0 ? 0.26 : 0.16),
            blurRadius: unread > 0 ? 18.r : 12.r,
            offset: Offset(0, 7.h),
          ),
        ],
      ),
      child: Stack(
        children: [
          Center(
            child: Icon(
              isGroup ? Icons.groups_rounded : Icons.person_rounded,
              color: Colors.white,
              size: 26.sp,
            ),
          ),
          if (unread > 0)
            Positioned(
              right: 2.w,
              top: 2.h,
              child: Container(
                width: 12.w,
                height: 12.w,
                decoration: BoxDecoration(
                  color: AppColors.accentPink,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white,
                    width: 1.5,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RolePill extends StatelessWidget {
  final String role;

  const _RolePill({
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.65),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            size: 15.sp,
            color: AppColors.primary,
          ),
          SizedBox(width: 8.w),
          Text(
            role,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 12.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String message;

  const _EmptyStateCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 26.h),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30.r),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withOpacity(0.92),
              AppColors.elevatedCard.withOpacity(0.96),
              accent.withOpacity(0.06),
            ],
          ),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: accent.withOpacity(0.10),
              blurRadius: 24.r,
              offset: Offset(0, 12.h),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68.w,
              height: 68.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withOpacity(0.12),
              ),
              child: Icon(
                icon,
                size: 30.sp,
                color: accent,
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.8.sp,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetActionTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SheetActionTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22.r),
      onTap: onTap,
      child: Ink(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.68),
          borderRadius: BorderRadius.circular(22.r),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 46.w,
              height: 46.w,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: iconColor,
                size: 22.sp,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 3.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5.sp,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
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

class _BlurOrb extends StatelessWidget {
  final double size;
  final Color color;

  const _BlurOrb({
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
          ),
        ),
      ),
    );
  }
}