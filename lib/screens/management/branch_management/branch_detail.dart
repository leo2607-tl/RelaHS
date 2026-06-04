import 'dart:async';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/responsive/responsive_extension.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/screens/management/branch_management/branch_edit.dart';
import 'package:homestay/screens/management/branch_management/room_management/room_management.dart';
import 'package:homestay/services/branch_services.dart';
import 'package:photo_view/photo_view.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

class BranchDetailScreen extends StatefulWidget {
  final DocumentSnapshot branch;

  const BranchDetailScreen({
    super.key,
    required this.branch,
  });

  @override
  State<BranchDetailScreen> createState() => _BranchDetailScreenState();
}

class _BranchDetailScreenState extends State<BranchDetailScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = false;
  bool _showBasicInfo = true;
  bool _showRoomInfo = true;
  bool _showMetadata = true;

  bool _checkingPermission = true;
  bool _canManageBranch = false;

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Stream<DocumentSnapshot> _branchStream;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );

    _animationController.forward();

    _branchStream = FirebaseFirestore.instance
        .collection('branches')
        .doc(widget.branch.id)
        .snapshots();

    _loadPermission();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  Future<void> _loadPermission() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        _safeSetState(() {
          _checkingPermission = false;
          _canManageBranch = false;
        });
        return;
      }

      final userDoc = await FirebaseFirestore.instance
          .collection('user')
          .doc(currentUser.uid)
          .get();

      bool isAdmin = false;

      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>;
        isAdmin = data['isAdmin'] == true;
      }

      _safeSetState(() {
        _checkingPermission = false;
        _canManageBranch = isAdmin;
      });
    } catch (_) {
      _safeSetState(() {
        _checkingPermission = false;
        _canManageBranch = false;
      });
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Container(
                width: 28.w,
                height: 28.w,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isError
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  color: Colors.white,
                  size: 16.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: isError ? AppColors.error : AppColors.success,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          margin: EdgeInsets.all(16.w),
        ),
      );
  }

  void _guardAdminAction(VoidCallback action) {
    if (_checkingPermission) {
      _showSnackBar('Đang kiểm tra quyền truy cập...');
      return;
    }

    if (!_canManageBranch) {
      _showSnackBar(
        'Bạn không có quyền chỉnh sửa hoặc xóa chi nhánh này',
        isError: true,
      );
      return;
    }

    action();
  }

  void _openImageViewer(String? imageUrl) {
    if (imageUrl == null || imageUrl.isEmpty || !mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (viewerContext) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: Icon(
                Icons.close_rounded,
                color: Colors.white,
                size: 24.sp,
              ),
              onPressed: () => Navigator.of(viewerContext).pop(),
            ),
            actions: [
              IconButton(
                icon: Icon(
                  Icons.share_rounded,
                  color: Colors.white,
                  size: 22.sp,
                ),
                onPressed: () => _shareImage(imageUrl),
              ),
            ],
          ),
          body: PhotoView(
            imageProvider: CachedNetworkImageProvider(imageUrl),
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.covered * 3,
            heroAttributes: PhotoViewHeroAttributes(
              tag: 'branch_${widget.branch.id}',
            ),
            backgroundDecoration: const BoxDecoration(color: Colors.black),
            loadingBuilder: (context, event) => Center(
              child: SizedBox(
                width: 34.w,
                height: 34.w,
                child: CircularProgressIndicator(
                  value: event == null
                      ? null
                      : event.cumulativeBytesLoaded /
                          ((event.expectedTotalBytes ?? 1) == 0
                              ? 1
                              : (event.expectedTotalBytes ?? 1)),
                  color: AppColors.primary,
                  strokeWidth: 2.8.w,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _shareImage(String imageUrl) {
    Share.share(
      'Xem ảnh chi nhánh: $imageUrl',
      subject: 'Ảnh chi nhánh',
    );
  }

  Future<void> _makePhoneCall(String? phone) async {
    if (phone == null || phone.trim().isEmpty) {
      _showSnackBar('Không có số điện thoại', isError: true);
      return;
    }

    final uri = Uri.parse('tel:${phone.replaceAll(RegExp(r'\s+'), '')}');

    try {
      final launched = await launchUrl(uri);
      if (!mounted) return;

      if (!launched) {
        _showSnackBar('Không thể gọi điện', isError: true);
        return;
      }

      HapticFeedback.mediumImpact();
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Lỗi: $e', isError: true);
    }
  }

  Future<void> _sendSMS(String? phone) async {
    if (phone == null || phone.trim().isEmpty) {
      _showSnackBar('Không có số điện thoại', isError: true);
      return;
    }

    final uri = Uri.parse('sms:${phone.trim()}');

    try {
      final launched = await launchUrl(uri);
      if (!mounted) return;

      if (!launched) {
        _showSnackBar('Không thể mở SMS', isError: true);
        return;
      }

      HapticFeedback.mediumImpact();
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Lỗi: $e', isError: true);
    }
  }

  Future<void> _openMap(String? address) async {
    if (address == null || address.trim().isEmpty) {
      _showSnackBar('Không có địa chỉ', isError: true);
      return;
    }

    final encodedAddress = Uri.encodeComponent(address.trim());
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$encodedAddress',
    );

    try {
      if (await canLaunchUrl(uri)) {
        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );

        if (!mounted) return;

        if (!launched) {
          _showSnackBar('Không thể mở bản đồ', isError: true);
          return;
        }

        HapticFeedback.mediumImpact();
      } else {
        if (!mounted) return;
        _showSnackBar('Không thể mở bản đồ', isError: true);
      }
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Lỗi: $e', isError: true);
    }
  }

  void _copyToClipboard(String? text, String fieldName) {
    if (text == null || text.trim().isEmpty) {
      _showSnackBar('Không có dữ liệu để sao chép', isError: true);
      return;
    }

    Clipboard.setData(ClipboardData(text: text.trim()));
    HapticFeedback.lightImpact();
    _showSnackBar('Đã sao chép $fieldName');
  }

  void _copyBranchInfo(Map<String, dynamic> data) {
    final text = '''
🏢 ${data['name'] ?? 'N/A'}
📍 ${data['address'] ?? 'N/A'}
📞 ${data['phone'] ?? 'N/A'}
🏠 ${data['roomType'] ?? 'N/A'}
🛏️ ${data['roomQuantity'] ?? 0} phòng
📊 ${data['status'] ?? 'N/A'}
👤 Admin phụ trách: ${data['currentAdminName'] ?? 'Chưa gán'}
🆔 Admin ID: ${data['currentAdminId'] ?? 'Chưa có'}
'''
        .trim();

    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.mediumImpact();
    _showSnackBar('Đã sao chép toàn bộ thông tin');
  }

  void _shareBranchInfo(Map<String, dynamic> data) {
    final text = '''
🏢 Thông tin chi nhánh
Tên: ${data['name'] ?? 'N/A'}
Địa chỉ: ${data['address'] ?? 'N/A'}
Điện thoại: ${data['phone'] ?? 'N/A'}
Loại phòng: ${data['roomType'] ?? 'N/A'}
Số lượng phòng: ${data['roomQuantity'] ?? 0}
Trạng thái: ${data['status'] ?? 'N/A'}
Admin phụ trách: ${data['currentAdminName'] ?? 'Chưa gán'}
Admin ID: ${data['currentAdminId'] ?? 'Chưa có'}
'''
        .trim();

    Share.share(
      text,
      subject: 'Thông tin chi nhánh - ${data['name']}',
    );
    HapticFeedback.mediumImpact();
  }

  Future<void> _showDeleteDialog(Map<String, dynamic> data) async {
    if (!mounted) return;

    if (!_canManageBranch) {
      _showSnackBar(
        'Bạn không có quyền xóa chi nhánh này',
        isError: true,
      );
      return;
    }

    bool tempDeleteConfirmed = false;
    bool localDeleting = false;

    await showGeneralDialog<void>(
      context: context,
      barrierLabel: 'delete_branch',
      barrierDismissible: !localDeleting,
      barrierColor: Colors.black.withOpacity(0.62),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => const SizedBox.shrink(),
      transitionBuilder: (context, animation, _, __) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );

        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> handleDelete() async {
              if (localDeleting) return;

              setDialogState(() {
                localDeleting = true;
              });

              HapticFeedback.heavyImpact();

              try {
                final branchService = BranchService();
                final result = await branchService.deleteBranch(widget.branch.id);

                if (!mounted) return;

                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }

                _showSnackBar(
                  result,
                  isError: !result.toLowerCase().contains('thành công'),
                );

                if (result.toLowerCase().contains('thành công')) {
                  await Future.delayed(const Duration(milliseconds: 350));
                  if (!mounted) return;
                  Navigator.pop(this.context, true);
                }
              } catch (e) {
                if (!mounted) return;

                setDialogState(() {
                  localDeleting = false;
                });

                _showSnackBar('Lỗi: $e', isError: true);
              }
            }

            return FadeTransition(
              opacity: curved,
              child: Transform.scale(
                scale: Tween<double>(begin: 0.94, end: 1).evaluate(curved),
                child: Center(
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      width: context.isDesktop
                          ? 460.w
                          : context.isTablet
                              ? 420.w
                              : double.infinity,
                      margin: EdgeInsets.symmetric(horizontal: 20.w),
                      decoration: BoxDecoration(
                        color: AppColors.cardBg,
                        borderRadius: BorderRadius.circular(28.r),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.20),
                            blurRadius: 30.r,
                            offset: Offset(0, 16.h),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.fromLTRB(22.w, 22.h, 22.w, 18.h),
                            child: Column(
                              children: [
                                Container(
                                  width: localDeleting ? 66.w : 72.w,
                                  height: localDeleting ? 66.w : 72.w,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppColors.error.withOpacity(0.10),
                                  ),
                                  child: Center(
                                    child: AnimatedSwitcher(
                                      duration:
                                          const Duration(milliseconds: 200),
                                      child: localDeleting
                                          ? SizedBox(
                                              key: const ValueKey('loader'),
                                              width: 28.w,
                                              height: 28.w,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.8.w,
                                                valueColor:
                                                    const AlwaysStoppedAnimation(
                                                  AppColors.error,
                                                ),
                                              ),
                                            )
                                          : Icon(
                                              Icons.delete_sweep_rounded,
                                              key: const ValueKey('icon'),
                                              color: AppColors.error,
                                              size: 34.sp,
                                            ),
                                    ),
                                  ),
                                ),
                                SizedBox(height: 16.h),
                                Text(
                                  localDeleting
                                      ? 'Đang xóa cơ sở...'
                                      : 'Xác nhận xóa cơ sở',
                                  style: TextStyle(
                                    fontSize: 19.sp,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                    height: 1.2,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                SizedBox(height: 8.h),
                                Text(
                                  localDeleting
                                      ? 'Vui lòng chờ trong giây lát, hệ thống đang xử lý dữ liệu.'
                                      : 'Hành động này sẽ xóa cơ sở khỏi hệ thống và không thể hoàn tác.',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    color: AppColors.textSecondary,
                                    height: 1.45,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(22.w, 4.h, 22.w, 0),
                            child: Container(
                              padding: EdgeInsets.all(14.w),
                              decoration: BoxDecoration(
                                color: AppColors.secondaryBg,
                                borderRadius: BorderRadius.circular(18.r),
                                border: Border.all(
                                  color: AppColors.border,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 38.w,
                                    height: 38.w,
                                    decoration: BoxDecoration(
                                      color: AppColors.error.withOpacity(0.10),
                                      borderRadius:
                                          BorderRadius.circular(12.r),
                                    ),
                                    child: Icon(
                                      Icons.apartment_rounded,
                                      color: AppColors.error,
                                      size: 20.sp,
                                    ),
                                  ),
                                  SizedBox(width: 12.w),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'CƠ SỞ',
                                          style: TextStyle(
                                            fontSize: 10.sp,
                                            color: AppColors.textTertiary,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1.1,
                                          ),
                                        ),
                                        SizedBox(height: 4.h),
                                        Text(
                                          (data['name'] ?? '').toString(),
                                          style: TextStyle(
                                            fontSize: 15.sp,
                                            color: AppColors.textPrimary,
                                            fontWeight: FontWeight.w800,
                                            height: 1.25,
                                          ),
                                        ),
                                        SizedBox(height: 6.h),
                                        Text(
                                          (data['address'] ?? 'Chưa có địa chỉ')
                                              .toString(),
                                          style: TextStyle(
                                            fontSize: 12.sp,
                                            color: AppColors.textSecondary,
                                            height: 1.35,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(22.w, 14.h, 22.w, 0),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOut,
                              decoration: BoxDecoration(
                                color: tempDeleteConfirmed
                                    ? AppColors.error.withOpacity(0.05)
                                    : AppColors.elevatedCard,
                                borderRadius: BorderRadius.circular(16.r),
                                border: Border.all(
                                  color: tempDeleteConfirmed
                                      ? AppColors.error.withOpacity(0.28)
                                      : AppColors.border,
                                ),
                              ),
                              child: CheckboxListTile(
                                value: tempDeleteConfirmed,
                                onChanged: localDeleting
                                    ? null
                                    : (value) {
                                        setDialogState(() {
                                          tempDeleteConfirmed = value ?? false;
                                        });
                                        HapticFeedback.selectionClick();
                                      },
                                activeColor: AppColors.error,
                                checkColor: Colors.white,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12.w,
                                  vertical: 2.h,
                                ),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                title: Text(
                                  'Tôi hiểu rủi ro và xác nhận xóa cơ sở này',
                                  style: TextStyle(
                                    fontSize: 12.5.sp,
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(22.w, 18.h, 22.w, 22.h),
                            child: Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 48.h,
                                    child: OutlinedButton(
                                      onPressed: localDeleting
                                          ? null
                                          : () {
                                              Navigator.of(context).pop();
                                              HapticFeedback.lightImpact();
                                            },
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(
                                          color: AppColors.border,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(999.r),
                                        ),
                                      ),
                                      child: Text(
                                        'Hủy',
                                        style: TextStyle(
                                          fontSize: 13.sp,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: SizedBox(
                                    height: 48.h,
                                    child: ElevatedButton(
                                      onPressed: (!tempDeleteConfirmed ||
                                              localDeleting)
                                          ? null
                                          : handleDelete,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.error,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(999.r),
                                        ),
                                      ),
                                      child: AnimatedSwitcher(
                                        duration:
                                            const Duration(milliseconds: 180),
                                        child: localDeleting
                                            ? SizedBox(
                                                key: const ValueKey('deleting'),
                                                width: 20.w,
                                                height: 20.w,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2.4.w,
                                                  valueColor:
                                                      const AlwaysStoppedAnimation(
                                                    Colors.white,
                                                  ),
                                                ),
                                              )
                                            : Text(
                                                'Xóa cơ sở',
                                                key: const ValueKey('idle'),
                                                style: TextStyle(
                                                  fontSize: 13.sp,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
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
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _navigateToEdit(DocumentSnapshot currentBranch) async {
    if (!_canManageBranch) {
      _showSnackBar(
        'Bạn không có quyền chỉnh sửa chi nhánh này',
        isError: true,
      );
      return;
    }

    HapticFeedback.selectionClick();

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BranchEditScreen(branch: currentBranch),
      ),
    );

    if (!mounted) return;

    if (result == true) {
      _showSnackBar('Đã cập nhật thông tin chi nhánh');
    }
  }

  Future<void> _navigateToRoomManagement() async {
    HapticFeedback.selectionClick();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomManagementScreen(branchId: widget.branch.id),
      ),
    );

    if (!mounted) return;
  }

  String _formatDate(dynamic timestamp) {
    if (timestamp == null) return 'Không rõ';

    try {
      DateTime date;
      if (timestamp is Timestamp) {
        date = timestamp.toDate();
      } else {
        return 'Không rõ';
      }

      return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    } catch (_) {
      return 'Không rõ';
    }
  }

  Color _statusColor(String? status) {
    switch ((status ?? '').toLowerCase()) {
      case 'đang hoạt động':
        return AppColors.success;
      case 'đang bảo trì':
        return AppColors.warning;
      default:
        return AppColors.inactive;
    }
  }

  IconData _statusIcon(String? status) {
    switch ((status ?? '').toLowerCase()) {
      case 'đang hoạt động':
        return Icons.check_circle_rounded;
      case 'đang bảo trì':
        return Icons.build_circle_rounded;
      default:
        return Icons.cancel_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: _branchStream,
      builder: (context, branchSnapshot) {
        if (branchSnapshot.connectionState == ConnectionState.waiting &&
            !branchSnapshot.hasData) {
          return Scaffold(
            backgroundColor: AppColors.primaryBg,
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 34.w,
                    height: 34.w,
                    child: CircularProgressIndicator(
                      valueColor:
                          const AlwaysStoppedAnimation(AppColors.primary),
                      strokeWidth: 3.w,
                    ),
                  ),
                  SizedBox(height: 14.h),
                  Text(
                    'Đang tải dữ liệu...',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (branchSnapshot.hasError) {
          return Scaffold(
            backgroundColor: AppColors.primaryBg,
            body: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 60.sp,
                      color: AppColors.error,
                    ),
                    SizedBox(height: 14.h),
                    Text(
                      'Có lỗi xảy ra',
                      style: TextStyle(
                        fontSize: 18.sp,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      '${branchSnapshot.error}',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 20.h),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('Quay lại'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.primaryBg,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final data = branchSnapshot.hasData && branchSnapshot.data!.exists
            ? branchSnapshot.data!.data() as Map<String, dynamic>
            : widget.branch.data() as Map<String, dynamic>;

        final currentBranch =
            branchSnapshot.hasData && branchSnapshot.data!.exists
                ? branchSnapshot.data!
                : widget.branch;

        return GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: Scaffold(
            backgroundColor: AppColors.primaryBg,
            body: Container(
              decoration: const BoxDecoration(
                gradient: AppColors.pageGradient,
              ),
              child: Stack(
                children: [
                  CustomScrollView(
                    slivers: [
                      _buildManagementSliverAppBar(data, currentBranch),
                      SliverToBoxAdapter(
                        child: FadeTransition(
                          opacity: _fadeAnimation,
                          child: Column(
                            children: [
                              _buildOverviewSection(data),
                              _buildQuickActions(data),
                              _buildRoomStatistics(),
                              _buildExpandableSection(
                                title: 'Thông tin cơ bản',
                                icon: Icons.info_outline_rounded,
                                isExpanded: _showBasicInfo,
                                onToggle: () {
                                  _safeSetState(() {
                                    _showBasicInfo = !_showBasicInfo;
                                  });
                                },
                                children: [
                                  _buildClickableDetailRow(
                                    Icons.location_on_rounded,
                                    'Địa chỉ',
                                    data['address']?.toString() ??
                                        'Chưa có thông tin',
                                    AppColors.error,
                                    onTap: () =>
                                        _openMap(data['address']?.toString()),
                                    onLongPress: () => _copyToClipboard(
                                      data['address']?.toString(),
                                      'địa chỉ',
                                    ),
                                  ),
                                  SizedBox(height: 10.h),
                                  _buildClickableDetailRow(
                                    Icons.phone_rounded,
                                    'Số điện thoại',
                                    data['phone']?.toString() ?? 'Chưa có SĐT',
                                    AppColors.success,
                                    onTap: () =>
                                        _makePhoneCall(data['phone']?.toString()),
                                    onLongPress: () => _copyToClipboard(
                                      data['phone']?.toString(),
                                      'số điện thoại',
                                    ),
                                  ),
                                  SizedBox(height: 10.h),
                                  _buildDetailRow(
                                    Icons.admin_panel_settings_rounded,
                                    'Admin phụ trách',
                                    data['currentAdminName']
                                                    ?.toString()
                                                    .trim()
                                                    .isNotEmpty ==
                                                true
                                        ? data['currentAdminName'].toString()
                                        : 'Chưa gán admin',
                                    AppColors.warning,
                                  ),
                                  SizedBox(height: 10.h),
                                  _buildDetailRow(
                                    Icons.badge_outlined,
                                    'Admin ID',
                                    data['currentAdminId']
                                                    ?.toString()
                                                    .trim()
                                                    .isNotEmpty ==
                                                true
                                        ? data['currentAdminId'].toString()
                                        : 'Chưa có',
                                    AppColors.info,
                                  ),
                                ],
                              ),
                              _buildExpandableSection(
                                title: 'Thông tin phòng',
                                icon: Icons.hotel_rounded,
                                isExpanded: _showRoomInfo,
                                onToggle: () {
                                  _safeSetState(() {
                                    _showRoomInfo = !_showRoomInfo;
                                  });
                                },
                                children: [
                                  _buildDetailRow(
                                    Icons.meeting_room_rounded,
                                    'Loại phòng',
                                    data['roomType']?.toString() ??
                                        'Chưa có thông tin',
                                    AppColors.info,
                                  ),
                                  SizedBox(height: 10.h),
                                  _buildDetailRow(
                                    Icons.king_bed_rounded,
                                    'Số lượng phòng',
                                    '${data['roomQuantity'] ?? 0} phòng',
                                    AppColors.secondary,
                                  ),
                                ],
                              ),
                              _buildExpandableSection(
                                title: 'Thông tin khác',
                                icon: Icons.manage_accounts_rounded,
                                isExpanded: _showMetadata,
                                onToggle: () {
                                  _safeSetState(() {
                                    _showMetadata = !_showMetadata;
                                  });
                                },
                                children: [
                                  _buildDetailRow(
                                    Icons.person_rounded,
                                    'Người tạo',
                                    data['createdBy']?.toString() ?? 'Không rõ',
                                    AppColors.textSecondary,
                                  ),
                                  if (data['createdAt'] != null) ...[
                                    SizedBox(height: 10.h),
                                    _buildDetailRow(
                                      Icons.calendar_today_rounded,
                                      'Ngày tạo',
                                      _formatDate(data['createdAt']),
                                      AppColors.warning,
                                    ),
                                  ],
                                  if (data['updatedAt'] != null) ...[
                                    SizedBox(height: 10.h),
                                    _buildDetailRow(
                                      Icons.update_rounded,
                                      'Cập nhật lần cuối',
                                      _formatDate(data['updatedAt']),
                                      AppColors.info,
                                    ),
                                  ],
                                ],
                              ),
                              SizedBox(height: _canManageBranch ? 130.h : 96.h),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_isLoading) _buildLoadingOverlay(),
                ],
              ),
            ),
            floatingActionButton: _buildFloatingActions(data, currentBranch),
            floatingActionButtonLocation:
                FloatingActionButtonLocation.endFloat,
          ),
        );
      },
    );
  }

  Widget _buildManagementSliverAppBar(
    Map<String, dynamic> data,
    DocumentSnapshot currentBranch,
  ) {
    final imageUrl = data['imgUrl'] as String?;
    final expandedHeight = context.isDesktop
        ? 320.0
        : context.isTablet
            ? 280.0
            : 240.0;

    return SliverAppBar(
      expandedHeight: expandedHeight,
      pinned: true,
      stretch: true,
      backgroundColor: AppColors.primaryBg,
      leading: Padding(
        padding: EdgeInsets.all(8.r),
        child: _buildCircleShadowButton(
          icon: Icons.arrow_back_rounded,
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.pop(context);
          },
          backgroundColor: Colors.white.withOpacity(0.96),
          iconColor: AppColors.textPrimary,
        ),
      ),
      actions: [
        Padding(
          padding: EdgeInsets.all(8.r),
          child: _buildCircleShadowButton(
            icon: Icons.share_rounded,
            onTap: () => _shareBranchInfo(data),
            backgroundColor: Colors.white.withOpacity(0.96),
            iconColor: AppColors.textPrimary,
          ),
        ),
        Padding(
          padding: EdgeInsets.only(right: 8.w, top: 8.h, bottom: 8.h),
          child: PopupMenuButton<String>(
            color: AppColors.cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18.r),
              side: const BorderSide(color: AppColors.border),
            ),
            onSelected: (value) {
              switch (value) {
                case 'copy':
                  _copyBranchInfo(data);
                  break;
                case 'edit':
                  _guardAdminAction(() => _navigateToEdit(currentBranch));
                  break;
                case 'refresh':
                  _showSnackBar('Đã làm mới dữ liệu');
                  break;
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'copy',
                child: Text('Sao chép thông tin'),
              ),
              const PopupMenuItem(
                value: 'refresh',
                child: Text('Làm mới'),
              ),
              if (_canManageBranch)
                const PopupMenuItem(
                  value: 'edit',
                  child: Text('Chỉnh sửa'),
                ),
            ],
            child: _buildCircleShadowButton(
              icon: Icons.more_vert_rounded,
              onTap: () {},
              backgroundColor: Colors.white.withOpacity(0.96),
              iconColor: AppColors.textPrimary,
              ignoreTap: true,
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: GestureDetector(
          onTap: () => _openImageViewer(imageUrl),
          child: Hero(
            tag: 'branch_${widget.branch.id}',
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (imageUrl != null && imageUrl.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => _buildImagePlaceholder(),
                    errorWidget: (context, url, error) => _buildImageError(),
                  )
                else
                  _buildImageError(),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.06),
                        Colors.black.withOpacity(0.68),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 18.w,
                  right: 18.w,
                  bottom: 22.h,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data['name']?.toString() ?? 'Không có tên',
                        style: TextStyle(
                          fontSize: context.isDesktop ? 28.sp : 22.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.12,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 10.h),
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: [
                          _buildStatusBadge(data['status']?.toString()),
                          _buildHeroMiniBadge(
                            icon: Icons.admin_panel_settings_rounded,
                            text: data['currentAdminName']
                                            ?.toString()
                                            .trim()
                                            .isNotEmpty ==
                                        true
                                ? data['currentAdminName'].toString()
                                : 'Chưa gán admin',
                          ),
                          if (_canManageBranch)
                            _buildHeroMiniBadge(
                              icon: Icons.verified_user_rounded,
                              text: 'Toàn quyền quản lý',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImagePlaceholder() {
    return Shimmer.fromColors(
      baseColor: AppColors.cardBg,
      highlightColor: AppColors.elevatedCard,
      child: Container(color: AppColors.cardBg),
    );
  }

  Widget _buildImageError() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary.withOpacity(0.18),
            AppColors.secondary.withOpacity(0.32),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.apartment_rounded,
          size: 72.sp,
          color: AppColors.secondary.withOpacity(0.55),
        ),
      ),
    );
  }

  Widget _buildOverviewSection(Map<String, dynamic> data) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(
        context.horizontalPadding.w,
        16.h,
        context.horizontalPadding.w,
        0,
      ),
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18.r,
            offset: Offset(0, 8.h),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tổng quan',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 14.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              _buildMiniInfoBadge(
                icon: Icons.phone_rounded,
                label: data['phone']?.toString().trim().isNotEmpty == true
                    ? data['phone'].toString()
                    : 'Chưa có số điện thoại',
              ),
              _buildMiniInfoBadge(
                icon: Icons.meeting_room_rounded,
                label: data['roomType']?.toString().trim().isNotEmpty == true
                    ? data['roomType'].toString()
                    : 'Chưa có loại phòng',
              ),
              _buildMiniInfoBadge(
                icon: Icons.king_bed_rounded,
                label: '${data['roomQuantity'] ?? 0} phòng',
              ),
              _buildMiniInfoBadge(
                icon: Icons.verified_rounded,
                label: _canManageBranch ? 'Admin quản lý' : 'Chế độ xem',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniInfoBadge({
    required IconData icon,
    required String label,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14.sp,
            color: AppColors.secondary,
          ),
          SizedBox(width: 6.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.6.sp,
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String? status) {
    final color = _statusColor(status);
    final icon = _statusIcon(status);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999.r),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.22),
            blurRadius: 10.r,
            offset: Offset(0, 4.h),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16.sp),
          SizedBox(width: 6.w),
          Text(
            status ?? 'Không rõ',
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroMiniBadge({
    required IconData icon,
    required String text,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999.r),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.28),
            borderRadius: BorderRadius.circular(999.r),
            border: Border.all(
              color: Colors.white.withOpacity(0.14),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14.sp, color: Colors.white),
              SizedBox(width: 6.w),
              Text(
                text,
                style: TextStyle(
                  fontSize: 11.4.sp,
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActions(Map<String, dynamic> data) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(
        context.horizontalPadding.w,
        14.h,
        context.horizontalPadding.w,
        0,
      ),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18.r,
            offset: Offset(0, 8.h),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hành động nhanh',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 12.h),
          
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              _buildCompactActionChip(
                icon: Icons.phone_rounded,
                label: 'Gọi',
                color: AppColors.success,
                onTap: () => _makePhoneCall(data['phone']?.toString()),
              ),
              _buildCompactActionChip(
                icon: Icons.message_rounded,
                label: 'SMS',
                color: AppColors.info,
                onTap: () => _sendSMS(data['phone']?.toString()),
              ),
              _buildCompactActionChip(
                icon: Icons.directions_rounded,
                label: 'Bản đồ',
                color: AppColors.error,
                onTap: () => _openMap(data['address']?.toString()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompactActionChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required Color color,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(999.r),
        child: Ink(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
          decoration: BoxDecoration(
            color: color.withOpacity(0.10),
            borderRadius: BorderRadius.circular(999.r),
            border: Border.all(
              color: color.withOpacity(0.18),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 15.sp),
              SizedBox(width: 6.w),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoomStatistics() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('rooms')
          .where('branchId', isEqualTo: widget.branch.id)
          .snapshots(),
      builder: (context, snapshot) {
        int totalRooms = 0;
        int availableRooms = 0;

        if (snapshot.hasData) {
          final rooms = snapshot.data!.docs;
          totalRooms = rooms.length;
          availableRooms = rooms.where((doc) {
            final roomData = doc.data() as Map<String, dynamic>;
            final availableBeds = roomData['availableBeds'] ?? 0;
            return availableBeds > 0;
          }).length;
        }

        return Container(
          width: double.infinity,
          margin: EdgeInsets.fromLTRB(
            context.horizontalPadding.w,
            14.h,
            context.horizontalPadding.w,
            0,
          ),
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.96),
            borderRadius: BorderRadius.circular(24.r),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 18.r,
                offset: Offset(0, 8.h),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Thống kê phòng',
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 12.h),
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      Icons.hotel_rounded,
                      'Tổng số',
                      '$totalRooms',
                      AppColors.secondary,
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: _buildStatCard(
                      Icons.door_front_door_outlined,
                      'Còn trống',
                      '$availableRooms',
                      AppColors.success,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatCard(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: color.withOpacity(0.16),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 42.w,
            height: 42.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withOpacity(0.12),
            ),
            child: Icon(icon, color: color, size: 20.sp),
          ),
          SizedBox(height: 8.h),
          Text(
            value,
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5.sp,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildExpandableSection({
    required String title,
    required IconData icon,
    required bool isExpanded,
    required VoidCallback onToggle,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(
        context.horizontalPadding.w,
        14.h,
        context.horizontalPadding.w,
        0,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18.r,
            offset: Offset(0, 8.h),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(24.r),
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: Row(
                children: [
                  Container(
                    width: 40.w,
                    height: 40.w,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      color: AppColors.primary,
                      size: 19.sp,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.textSecondary,
                      size: 22.sp,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
              child: Column(
                children: [
                  const Divider(height: 1, color: AppColors.border),
                  SizedBox(height: 14.h),
                  ...children,
                ],
              ),
            ),
            crossFadeState: isExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 220),
          ),
        ],
      ),
    );
  }

  Widget _buildClickableDetailRow(
    IconData icon,
    String label,
    String value,
    Color color, {
    VoidCallback? onTap,
    VoidCallback? onLongPress,
  }) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(18.r),
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: AppColors.secondaryBg,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40.w,
              height: 40.w,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18.sp, color: color),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: AppColors.textTertiary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(
                Icons.chevron_right_rounded,
                size: 18.sp,
                color: AppColors.textSecondary,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40.w,
            height: 40.w,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18.sp, color: color),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: AppColors.textTertiary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingActions(
    Map<String, dynamic> data,
    DocumentSnapshot currentBranch,
  ) {
    final items = <Widget>[
      _buildFloatingActionShell(
        heroTag: 'room_branch_fab',
        backgroundColor: AppColors.primary,
        shadowColor: AppColors.primary,
        icon: Icons.king_bed_rounded,
        iconColor: Colors.white,
        onPressed: _navigateToRoomManagement,
      ),
    ];

    if (_canManageBranch) {
      items.insertAll(
        0,
        [
          _buildFloatingActionShell(
            heroTag: 'delete_branch_fab',
            backgroundColor: AppColors.error,
            shadowColor: AppColors.error,
            icon: Icons.delete_outline_rounded,
            iconColor: Colors.white,
            onPressed: () {
              HapticFeedback.mediumImpact();
              _showDeleteDialog(data);
            },
          ),
          SizedBox(height: 10.h),
          _buildFloatingActionShell(
            heroTag: 'edit_branch_fab',
            backgroundColor: AppColors.warning,
            shadowColor: AppColors.warning,
            icon: Icons.edit_outlined,
            iconColor: Colors.white,
            onPressed: () => _navigateToEdit(currentBranch),
          ),
          SizedBox(height: 10.h),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: items,
    );
  }

  Widget _buildFloatingActionShell({
    required String heroTag,
    required Color backgroundColor,
    required Color shadowColor,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onPressed,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: shadowColor.withOpacity(0.26),
            blurRadius: 18.r,
            offset: Offset(0, 8.h),
          ),
        ],
      ),
      child: FloatingActionButton(
        heroTag: heroTag,
        backgroundColor: Colors.transparent,
        elevation: 0,
        onPressed: onPressed,
        child: Icon(
          icon,
          size: 24.sp,
          color: iconColor,
        ),
      ),
    );
  }

  Widget _buildCircleShadowButton({
    required IconData icon,
    required VoidCallback onTap,
    required Color backgroundColor,
    required Color iconColor,
    bool ignoreTap = false,
  }) {
    return Container(
      width: 44.w,
      height: 44.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.10),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: backgroundColor,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: ignoreTap ? null : onTap,
          child: Center(
            child: Icon(
              icon,
              size: 20.sp,
              color: iconColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.48),
      child: Center(
        child: Container(
          padding: EdgeInsets.all(24.w),
          margin: EdgeInsets.symmetric(horizontal: 36.w),
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(24.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.14),
                blurRadius: 24.r,
                offset: Offset(0, 12.h),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56.w,
                height: 56.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withOpacity(0.10),
                ),
                child: Center(
                  child: SizedBox(
                    width: 28.w,
                    height: 28.w,
                    child: CircularProgressIndicator(
                      valueColor:
                          const AlwaysStoppedAnimation(AppColors.primary),
                      strokeWidth: 2.8.w,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                'Đang xử lý...',
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                'Vui lòng chờ trong giây lát',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}