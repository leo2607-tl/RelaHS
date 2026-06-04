import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import 'package:homestay/core/responsive/responsive_extension.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/models/chat_message.dart';
import 'package:homestay/models/conversation.dart';
import 'package:homestay/screens/chat/group_info_screen.dart';
import 'package:homestay/services/chat_service.dart';

enum PendingUploadType { text, image, file }

class PendingUploadItem {
  final String id;
  final PendingUploadType type;
  final String name;
  final String? localPath;
  final String? text;
  final bool isMe;
  final DateTime createdAt;
  final double progress;
  final bool isError;

  const PendingUploadItem({
    required this.id,
    required this.type,
    required this.name,
    required this.createdAt,
    required this.progress,
    required this.isMe,
    this.localPath,
    this.text,
    this.isError = false,
  });

  PendingUploadItem copyWith({
    double? progress,
    bool? isError,
  }) {
    return PendingUploadItem(
      id: id,
      type: type,
      name: name,
      localPath: localPath,
      text: text,
      isMe: isMe,
      createdAt: createdAt,
      progress: progress ?? this.progress,
      isError: isError ?? this.isError,
    );
  }
}

class ChatRoomScreen extends StatefulWidget {
  final String conversationId;
  final String currentUserId;
  final String currentUserName;
  final String currentUserRole;
  final DateTime? initialClearedAt;

  const ChatRoomScreen({
    required this.conversationId,
    required this.currentUserId,
    required this.currentUserName,
    required this.currentUserRole,
    this.initialClearedAt,
    super.key,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final ChatService _service = ChatService();
  final TextEditingController _inputCtrl = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  bool _sending = false;
  bool _hasText = false;
  bool _isFocused = false;
  bool _sendingImage = false;
  bool _sendingFile = false;

  final List<PendingUploadItem> _pendingUploads = [];

  @override
  void initState() {
    super.initState();

    _service.markConversationAsRead(
      widget.conversationId,
      widget.currentUserId,
    );

    _inputCtrl.addListener(_handleInputChanged);
    _inputFocusNode.addListener(_handleFocusChanged);
  }

  @override
  void dispose() {
    _inputCtrl.removeListener(_handleInputChanged);
    _inputFocusNode.removeListener(_handleFocusChanged);
    _inputCtrl.dispose();
    _inputFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleInputChanged() {
    final next = _inputCtrl.text.trim().isNotEmpty;
    if (next != _hasText && mounted) {
      setState(() {
        _hasText = next;
      });
    }
  }

  void _handleFocusChanged() {
    if (!mounted) return;
    setState(() {
      _isFocused = _inputFocusNode.hasFocus;
    });
  }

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

  void _addPendingUpload(PendingUploadItem item) {
    if (!mounted) return;
    setState(() {
      _pendingUploads.add(item);
    });
  }

  void _updatePendingUpload(String id, double progress) {
    final index = _pendingUploads.indexWhere((e) => e.id == id);
    if (index == -1 || !mounted) return;

    setState(() {
      _pendingUploads[index] = _pendingUploads[index].copyWith(
        progress: progress,
      );
    });
  }

  void _markPendingUploadError(String id) {
    final index = _pendingUploads.indexWhere((e) => e.id == id);
    if (index == -1 || !mounted) return;

    setState(() {
      _pendingUploads[index] = _pendingUploads[index].copyWith(
        isError: true,
      );
    });
  }

  void _removePendingUpload(String id) {
    if (!mounted) return;
    setState(() {
      _pendingUploads.removeWhere((e) => e.id == id);
    });
  }

  Future<void> _sendMessage() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _sending) return;

    final pendingId = 'pending_text_${DateTime.now().microsecondsSinceEpoch}';

    _addPendingUpload(
      PendingUploadItem(
        id: pendingId,
        type: PendingUploadType.text,
        name: '',
        text: text,
        createdAt: DateTime.now(),
        progress: 1,
        isMe: true,
      ),
    );

    _inputCtrl.clear();

    setState(() {
      _sending = true;
      _hasText = false;
    });

    try {
      await _service.sendTextMessage(
        conversationId: widget.conversationId,
        senderId: widget.currentUserId,
        senderName: widget.currentUserName,
        senderRole: widget.currentUserRole,
        text: text,
      );

      _removePendingUpload(pendingId);

      _service.markConversationAsRead(
        widget.conversationId,
        widget.currentUserId,
      );
    } catch (e) {
      _markPendingUploadError(pendingId);
      _showSnack('Không gửi được tin nhắn: $e', isError: true);
    } finally {
      if (!mounted) return;
      setState(() {
        _sending = false;
      });
    }
  }

  Future<void> _pickAndSendImage() async {
    if (_sendingImage || _sendingFile || _sending) return;

    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );

      if (picked == null) return;

      final pendingId = 'pending_img_${DateTime.now().microsecondsSinceEpoch}';
      final file = File(picked.path);

      _addPendingUpload(
        PendingUploadItem(
          id: pendingId,
          type: PendingUploadType.image,
          name: p.basename(file.path),
          localPath: file.path,
          createdAt: DateTime.now(),
          progress: 0,
          isMe: true,
        ),
      );

      setState(() {
        _sendingImage = true;
      });

      await _service.sendImageMessage(
        conversationId: widget.conversationId,
        senderId: widget.currentUserId,
        senderName: widget.currentUserName,
        senderRole: widget.currentUserRole,
        imageFile: file,
        onProgress: (progress) {
          _updatePendingUpload(pendingId, progress);
        },
      );

      _removePendingUpload(pendingId);

      _service.markConversationAsRead(
        widget.conversationId,
        widget.currentUserId,
      );
    } catch (e) {
      _showSnack('Không gửi được ảnh: $e', isError: true);
    } finally {
      if (!mounted) return;
      setState(() {
        _sendingImage = false;
      });
    }
  }

  Future<void> _pickAndSendFile() async {
    if (_sendingImage || _sendingFile || _sending) return;

    try {
      final result = await FilePicker.pickFiles(
        allowMultiple: false,
        withData: false,
      );

      if (result == null || result.files.isEmpty) return;

      final picked = result.files.first;
      if (picked.path == null || picked.path!.trim().isEmpty) {
        _showSnack('Không thể đọc tệp đã chọn', isError: true);
        return;
      }

      final pendingId = 'pending_file_${DateTime.now().microsecondsSinceEpoch}';
      final file = File(picked.path!);

      _addPendingUpload(
        PendingUploadItem(
          id: pendingId,
          type: PendingUploadType.file,
          name: picked.name,
          localPath: file.path,
          createdAt: DateTime.now(),
          progress: 0,
          isMe: true,
        ),
      );

      setState(() {
        _sendingFile = true;
      });

      await _service.sendFileMessage(
        conversationId: widget.conversationId,
        senderId: widget.currentUserId,
        senderName: widget.currentUserName,
        senderRole: widget.currentUserRole,
        file: file,
        customFileName: picked.name,
        onProgress: (progress) {
          _updatePendingUpload(pendingId, progress);
        },
      );

      _removePendingUpload(pendingId);

      _service.markConversationAsRead(
        widget.conversationId,
        widget.currentUserId,
      );
    } catch (e) {
      _showSnack('Không gửi được tệp: $e', isError: true);
    } finally {
      if (!mounted) return;
      setState(() {
        _sendingFile = false;
      });
    }
  }

  void _openGroupInfo(Conversation conv) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GroupInfoScreen(
          conversation: conv,
          currentUserId: widget.currentUserId,
          currentUserName: widget.currentUserName,
        ),
      ),
    );
  }

  Future<void> _openFile(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      _showSnack('Link tệp không hợp lệ', isError: true);
      return;
    }

    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      _showSnack('Không thể mở tệp', isError: true);
    }
  }

  String? _getOtherUserId(Conversation? conv) {
    if (conv == null) return null;
    if (conv.isGroup()) return null;

    for (final userId in conv.memberIds) {
      if (userId != widget.currentUserId) {
        return userId;
      }
    }
    return null;
  }

  Widget _buildDefaultHeaderAvatar({required bool isGroup}) {
    return Container(
      width: 44.w,
      height: 44.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: isGroup
            ? AppColors.mintGlowGradient
            : AppColors.primaryGlowGradient,
      ),
      alignment: Alignment.center,
      child: Icon(
        isGroup ? Icons.groups_rounded : Icons.person_rounded,
        color: Colors.white,
        size: 22.sp,
      ),
    );
  }

  Widget _buildHeaderAvatar(Conversation? conv) {
    final isGroup = conv?.isGroup() ?? false;

    if (isGroup) {
      return _buildDefaultHeaderAvatar(isGroup: true);
    }

    final otherUserId = _getOtherUserId(conv);
    if (otherUserId == null || otherUserId.isEmpty) {
      return _buildDefaultHeaderAvatar(isGroup: false);
    }

    return FutureBuilder<String?>(
      future: _service.getUserAvatarUrl(otherUserId),
      builder: (context, snapshot) {
        final avatarUrl = snapshot.data?.trim();

        if (avatarUrl != null && avatarUrl.isNotEmpty) {
          return Container(
            width: 44.w,
            height: 44.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withOpacity(0.7),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadow.withOpacity(0.10),
                  blurRadius: 12.r,
                  offset: Offset(0, 6.h),
                ),
              ],
            ),
            child: ClipOval(
              child: Image.network(
                avatarUrl,
                width: 44.w,
                height: 44.w,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) {
                  return _buildDefaultHeaderAvatar(isGroup: false);
                },
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return _buildDefaultHeaderAvatar(isGroup: false);
                },
              ),
            ),
          );
        }

        return _buildDefaultHeaderAvatar(isGroup: false);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = context.horizontalPadding.w;
    final maxWidth = context.contentMaxWidth;

    return StreamBuilder<Conversation?>(
      stream: _service.getConversationStream(widget.conversationId),
      builder: (context, convSnap) {
        final conv = convSnap.data;

        return Scaffold(
          resizeToAvoidBottomInset: true,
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
              child: Align(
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
                        child: _buildTopBar(conv),
                      ),
                      SizedBox(height: 10.h),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                          ),
                          child: _buildMessagesPanel(conv),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          10.h,
                          horizontalPadding,
                          10.h,
                        ),
                        child: (conv == null || conv.isActive)
                            ? _buildComposer()
                            : _buildClosedNotice(),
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

  Widget _buildTopBar(Conversation? conv) {
    final isGroup = conv?.isGroup() ?? false;
    final title = conv?.displayTitle(widget.currentUserId) ?? 'Đang tải...';
    final subtitle = isGroup
        ? '${conv?.memberIds.length ?? 0} thành viên'
        : 'Cuộc trò chuyện trực tiếp';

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
          SizedBox(width: 10.w),
          _buildHeaderAvatar(conv),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14.6.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.4.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (conv != null && !conv.isActive)
            Container(
              margin: EdgeInsets.only(right: 8.w),
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: AppColors.error.withOpacity(0.10),
                borderRadius: BorderRadius.circular(999.r),
              ),
              child: Text(
                'Đã đóng',
                style: TextStyle(
                  color: AppColors.error,
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          if (isGroup && conv != null)
            _CircleGlassButton(
              icon: Icons.info_outline_rounded,
              onTap: () => _openGroupInfo(conv),
              iconColor: AppColors.primary,
            ),
        ],
      ),
    );
  }

  Widget _buildMessagesPanel(Conversation? conv) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.60),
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
          child: StreamBuilder<List<ChatMessage>>(
            stream: _service.getMessagesStream(
              widget.conversationId,
              clearedAt: widget.initialClearedAt,
            ),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting &&
                  !snap.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }

              final messages = snap.data ?? [];

              if (messages.isEmpty && _pendingUploads.isEmpty) {
                return Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.w),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 72.w,
                          height: 72.w,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: AppColors.primaryGlowGradient,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: Colors.white,
                            size: 30.sp,
                          ),
                        ),
                        SizedBox(height: 16.h),
                        Text(
                          'Chưa có tin nhắn',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Text(
                          'Hãy bắt đầu cuộc trò chuyện bằng một tin nhắn, hình ảnh hoặc tệp.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.6.sp,
                            fontWeight: FontWeight.w500,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              WidgetsBinding.instance.addPostFrameCallback((_) {
                _service.markConversationAsRead(
                  widget.conversationId,
                  widget.currentUserId,
                );
              });

              final displayItems = [
                ...messages,
                ..._pendingUploads,
              ];

              return ListView.builder(
                controller: _scrollController,
                reverse: true,
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(12.w, 16.h, 12.w, 18.h),
                itemCount: displayItems.length,
                itemBuilder: (_, i) {
                  final item = displayItems[displayItems.length - 1 - i];

                  if (item is PendingUploadItem) {
                    return _PendingUploadBubble(item: item);
                  }

                  final msg = item as ChatMessage;

                  ChatMessage? prev;
                  final originalIndex = displayItems.indexOf(item);
                  if (originalIndex > 0 &&
                      displayItems[originalIndex - 1] is ChatMessage) {
                    prev = displayItems[originalIndex - 1] as ChatMessage;
                  }

                  final showSenderName =
                      msg.senderId != widget.currentUserId &&
                      !(prev != null &&
                          prev.senderId == msg.senderId &&
                          !prev.isSystem &&
                          !msg.isSystem);

                  return _MessageBubble(
                    message: msg,
                    isMe: msg.senderId == widget.currentUserId,
                    showSenderName: showSenderName,
                    onOpenFile: _openFile,
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildComposer() {
    final busy = _sendingImage || _sendingFile;
    final canSend = _hasText && !_sending;

    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.all(8.w),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.92),
          borderRadius: BorderRadius.circular(28.r),
          border: Border.all(
            color: _isFocused
                ? AppColors.primary.withOpacity(0.22)
                : AppColors.border,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadow.withOpacity(0.08),
              blurRadius: 18.r,
              offset: Offset(0, 8.h),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _ComposerActionButton(
              icon: _sendingImage
                  ? Icons.hourglass_top_rounded
                  : Icons.image_outlined,
              color: AppColors.secondary,
              onTap: busy ? null : _pickAndSendImage,
            ),
            SizedBox(width: 6.w),
            _ComposerActionButton(
              icon: _sendingFile
                  ? Icons.hourglass_top_rounded
                  : Icons.attach_file_rounded,
              color: AppColors.accentPink,
              onTap: busy ? null : _pickAndSendFile,
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: Container(
                constraints: BoxConstraints(minHeight: 46.h),
                decoration: BoxDecoration(
                  color: AppColors.primaryBg,
                  borderRadius: BorderRadius.circular(22.r),
                ),
                child: TextField(
                  controller: _inputCtrl,
                  focusNode: _inputFocusNode,
                  maxLines: 5,
                  minLines: 1,
                  textCapitalization: TextCapitalization.sentences,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.8.sp,
                    fontWeight: FontWeight.w500,
                  ),
                  onSubmitted: (_) => _sendMessage(),
                  decoration: InputDecoration(
                    hintText: 'Nhập tin nhắn...',
                    hintStyle: TextStyle(
                      color: AppColors.textTertiary,
                      fontSize: 13.2.sp,
                      fontWeight: FontWeight.w500,
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 12.h,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                  ),
                ),
              ),
            ),
            SizedBox(width: 8.w),
            GestureDetector(
              onTap: canSend ? _sendMessage : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 46.w,
                height: 46.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: canSend
                      ? AppColors.primaryGlowGradient
                      : LinearGradient(
                          colors: [
                            AppColors.textTertiary.withOpacity(0.44),
                            AppColors.textTertiary.withOpacity(0.28),
                          ],
                        ),
                  boxShadow: canSend
                      ? [
                          BoxShadow(
                            color: AppColors.primary.withOpacity(0.22),
                            blurRadius: 14.r,
                            offset: Offset(0, 7.h),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: _sending
                    ? SizedBox(
                        width: 18.w,
                        height: 18.w,
                        child: const CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.1,
                        ),
                      )
                    : Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 19.sp,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClosedNotice() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.90),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(
          color: AppColors.error.withOpacity(0.14),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40.w,
            height: 40.w,
            decoration: BoxDecoration(
              color: AppColors.error.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.lock_outline_rounded,
              color: AppColors.error,
              size: 20.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              'Nhóm đã đóng — không thể gửi tin nhắn mới',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.6.sp,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingUploadBubble extends StatelessWidget {
  final PendingUploadItem item;

  const _PendingUploadBubble({
    required this.item,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (item.progress * 100).clamp(0, 100).toInt();

    return Padding(
      padding: EdgeInsets.only(
        bottom: 8.h,
        left: 46.w,
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(maxWidth: 280.w),
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            gradient: AppColors.primaryGlowGradient,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20.r),
              topRight: Radius.circular(20.r),
              bottomLeft: Radius.circular(20.r),
              bottomRight: Radius.circular(6.r),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withOpacity(0.18),
                blurRadius: 14.r,
                offset: Offset(0, 8.h),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.type == PendingUploadType.text && item.text != null)
                Text(
                  item.text!,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              if (item.type == PendingUploadType.image && item.localPath != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(14.r),
                  child: Image.file(
                    File(item.localPath!),
                    height: 160.h,
                    width: 220.w,
                    fit: BoxFit.cover,
                  ),
                ),
              if (item.type == PendingUploadType.file)
                Row(
                  children: [
                    Icon(
                      Icons.insert_drive_file_rounded,
                      color: Colors.white,
                      size: 22.sp,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              if (item.type != PendingUploadType.text) SizedBox(height: 10.h),
              if (item.type != PendingUploadType.text)
                ClipRRect(
                  borderRadius: BorderRadius.circular(99.r),
                  child: LinearProgressIndicator(
                    value: item.isError ? 0 : (item.progress <= 0 ? null : item.progress),
                    minHeight: 6.h,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
              SizedBox(height: 6.h),
              Text(
                item.isError
                    ? 'Gửi thất bại'
                    : item.type == PendingUploadType.text
                        ? 'Đang gửi...'
                        : 'Đang tải lên... $percent%',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.95),
                  fontSize: 11.sp,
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

class _ComposerActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _ComposerActionButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16.r),
      onTap: onTap,
      child: Container(
        width: 42.w,
        height: 42.w,
        decoration: BoxDecoration(
          color: color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(16.r),
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          color: color,
          size: 20.sp,
        ),
      ),
    );
  }
}

class _CircleGlassButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color? iconColor;

  const _CircleGlassButton({
    required this.icon,
    required this.onTap,
    this.iconColor,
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
          color: iconColor ?? AppColors.textPrimary,
          size: 18.sp,
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMe;
  final bool showSenderName;
  final Future<void> Function(String url) onOpenFile;

  const _MessageBubble({
    required this.message,
    required this.isMe,
    required this.showSenderName,
    required this.onOpenFile,
  });

  @override
  Widget build(BuildContext context) {
    if (message.isSystem) return _buildSystemMsg(context);
    if (message.isDeleted) return _buildDeleted(context);

    return Padding(
      padding: EdgeInsets.only(
        bottom: 8.h,
        left: isMe ? 46.w : 0,
        right: isMe ? 0 : 46.w,
      ),
      child: Column(
        crossAxisAlignment:
            isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (showSenderName && !isMe)
            Padding(
              padding: EdgeInsets.only(left: 8.w, bottom: 4.h),
              child: Text(
                message.senderName,
                style: TextStyle(
                  color: AppColors.secondary,
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          Align(
            alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              constraints: BoxConstraints(maxWidth: 290.w),
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
              decoration: BoxDecoration(
                gradient: isMe
                    ? AppColors.primaryGlowGradient
                    : LinearGradient(
                        colors: [
                          Colors.white.withOpacity(0.98),
                          AppColors.elevatedCard.withOpacity(0.98),
                        ],
                      ),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20.r),
                  topRight: Radius.circular(20.r),
                  bottomLeft: Radius.circular(isMe ? 20.r : 6.r),
                  bottomRight: Radius.circular(isMe ? 6.r : 20.r),
                ),
                border: isMe
                    ? null
                    : Border.all(color: AppColors.border.withOpacity(0.6)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (message.type == MessageType.image &&
                      (message.imageUrl?.isNotEmpty == true))
                    GestureDetector(
                      onTap: () => onOpenFile(message.imageUrl!),
                      child: Padding(
                        padding: EdgeInsets.only(
                          bottom: message.text.trim().isNotEmpty ? 8.h : 0,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14.r),
                          child: Image.network(
                            message.imageUrl!,
                            width: 220.w,
                            height: 170.h,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                  if (message.type == MessageType.file &&
                      (message.fileUrl?.isNotEmpty == true))
                    GestureDetector(
                      onTap: () => onOpenFile(message.fileUrl!),
                      child: Container(
                        padding: EdgeInsets.all(10.w),
                        margin: EdgeInsets.only(
                          bottom: message.text.trim().isNotEmpty ? 8.h : 0,
                        ),
                        decoration: BoxDecoration(
                          color: isMe
                              ? Colors.white.withOpacity(0.16)
                              : AppColors.primaryBg,
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.insert_drive_file_rounded,
                              color: isMe ? Colors.white : AppColors.primary,
                              size: 22.sp,
                            ),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: Text(
                                message.fileName?.trim().isNotEmpty == true
                                    ? message.fileName!
                                    : 'Tệp đính kèm',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isMe
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                  fontSize: 12.5.sp,
                                  fontWeight: FontWeight.w700,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (message.text.trim().isNotEmpty &&
                      message.type != MessageType.file)
                    Text(
                      message.text,
                      style: TextStyle(
                        color: isMe ? Colors.white : AppColors.textPrimary,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  if (message.text.trim().isNotEmpty &&
                      message.type == MessageType.file)
                    Text(
                      message.text,
                      style: TextStyle(
                        color: isMe
                            ? Colors.white.withOpacity(0.92)
                            : AppColors.textSecondary,
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                      ),
                    ),
                  SizedBox(height: 6.h),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      DateFormat('HH:mm').format(message.createdAt),
                      style: TextStyle(
                        color: isMe
                            ? Colors.white.withOpacity(0.85)
                            : AppColors.textTertiary,
                        fontSize: 10.5.sp,
                        fontWeight: FontWeight.w600,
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

  Widget _buildSystemMsg(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8.h),
      child: Center(
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.72),
            borderRadius: BorderRadius.circular(999.r),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
            message.text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11.4.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeleted(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          decoration: BoxDecoration(
            color: AppColors.textTertiary.withOpacity(0.10),
            borderRadius: BorderRadius.circular(16.r),
          ),
          child: Text(
            'Tin nhắn đã bị xóa',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.sp,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      ),
    );
  }
}