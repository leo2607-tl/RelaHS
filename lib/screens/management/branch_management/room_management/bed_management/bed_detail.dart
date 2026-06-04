import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/screens/management/branch_management/room_management/bed_management/bed_edit.dart';
import 'package:homestay/services/bed_services.dart';
import 'package:share_plus/share_plus.dart';

class BedDetailScreen extends StatefulWidget {
  final DocumentSnapshot bed;
  final String bedId;
  final String roomId;
  final String branchId;

  const BedDetailScreen({
    super.key,
    required this.bed,
    required this.bedId,
    required this.roomId,
    required this.branchId,
  });

  @override
  State<BedDetailScreen> createState() => _BedDetailScreenState();
}

class _BedDetailScreenState extends State<BedDetailScreen>
    with SingleTickerProviderStateMixin {
  bool isLoading = false;

  bool showBasicInfo = true;
  bool showPriceInfo = true;
  bool showMetadata = true;

  bool checkingPermission = true;
  bool isAdmin = false;

  late AnimationController animationController;
  late Animation<double> fadeAnimation;
  late Stream<DocumentSnapshot> bedStream;

  void safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  Future<void> loadPermission() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        safeSetState(() {
          checkingPermission = false;
          isAdmin = false;
        });
        return;
      }

      final userDoc = await FirebaseFirestore.instance
          .collection('user')
          .doc(currentUser.uid)
          .get();

      bool admin = false;
      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>;
        admin = data['isAdmin'] == true;
      }

      safeSetState(() {
        checkingPermission = false;
        isAdmin = admin;
      });
    } catch (_) {
      safeSetState(() {
        checkingPermission = false;
        isAdmin = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    loadPermission();

    animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    fadeAnimation = CurvedAnimation(
      parent: animationController,
      curve: Curves.easeInOut,
    );

    animationController.forward();

    bedStream = FirebaseFirestore.instance
        .collection('beds')
        .doc(widget.bedId)
        .snapshots();
  }

  @override
  void dispose() {
    animationController.dispose();
    super.dispose();
  }

  void copyToClipboard(String? text, String fieldName) {
    if (text == null || text.isEmpty) {
      showSnackBar('Không có dữ liệu sao chép', isError: true);
      return;
    }
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    showSnackBar('Đã sao chép $fieldName');
  }

  void copyBedInfo(Map<String, dynamic> data) {
    final price = ((data['price'] ?? 0) as num).toDouble();
    final text = '''
Tên: ${data['name'] ?? 'N/A'}
Mã giường: ${data['bedCode'] ?? 'N/A'}
Giá thuê: ${_formatPrice(price)}
Trạng thái: ${data['status'] ?? 'Trống'}
Mô tả: ${(data['description']?.toString().trim().isNotEmpty ?? false) ? data['description'] : 'Không có mô tả'}
Người tạo: ${data['createdBy'] ?? 'N/A'}
'''.trim();

    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.mediumImpact();
    showSnackBar('Đã sao chép toàn bộ thông tin');
  }

  void shareBedInfo(Map<String, dynamic> data) {
    final price = ((data['price'] ?? 0) as num).toDouble();
    final text = '''
Thông tin giường

Tên: ${data['name'] ?? 'N/A'}
Mã giường: ${data['bedCode'] ?? 'N/A'}
Giá thuê: ${_formatPrice(price)}
Trạng thái: ${data['status'] ?? 'Trống'}
Mô tả: ${(data['description']?.toString().trim().isNotEmpty ?? false) ? data['description'] : 'Không có mô tả'}
Người tạo: ${data['createdBy'] ?? 'N/A'}
'''.trim();

    Share.share(text, subject: 'Thông tin giường - ${data['name'] ?? ''}');
    HapticFeedback.mediumImpact();
  }

  bool _isRentedStatus(String? status) {
    final normalized = (status ?? '').trim().toLowerCase();
    return normalized == 'đã thuê' || normalized == 'da thue';
  }

  Color _statusColor(String? status) {
    if (_isRentedStatus(status)) return AppColors.error;
    if ((status ?? '').trim().toLowerCase() == 'trống') return AppColors.success;
    return AppColors.warning;
  }

  IconData _statusIcon(String? status) {
    if (_isRentedStatus(status)) return Icons.person_rounded;
    if ((status ?? '').trim().toLowerCase() == 'trống') {
      return Icons.check_circle_rounded;
    }
    return Icons.build_circle_rounded;
  }

  String _statusLabel(String? status) {
    if ((status ?? '').trim().isEmpty) return 'Không rõ';
    return status!;
  }

  String _formatPrice(double price) {
    if (price <= 0) return '0 VNĐ/tháng';

    if (price >= 1000000) {
      return '${(price / 1000000).toStringAsFixed(price % 1000000 == 0 ? 0 : 1)} triệu VNĐ/tháng';
    }

    if (price >= 1000) {
      return '${(price / 1000).toStringAsFixed(price % 1000 == 0 ? 0 : 1)} nghìn VNĐ/tháng';
    }

    return '${price.toStringAsFixed(price % 1 == 0 ? 0 : 1)} VNĐ/tháng';
  }

  Future<void> showDeleteDialog(Map<String, dynamic> data) async {
    if (!isAdmin) return;

    final isRented = _isRentedStatus(data['status']?.toString());
    bool deleteConfirmed = false;

    await showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.7),
      barrierLabel: '',
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (ctx, anim, _, child) => FadeTransition(
        opacity: anim,
        child: Transform.scale(
          scale: Curves.easeOutBack.transform(anim.value),
          child: child,
        ),
      ),
      pageBuilder: (ctx, _, __) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28.r),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.error.withOpacity(0.18),
                    blurRadius: 32,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(vertical: 24.h),
                    decoration: BoxDecoration(
                      color: AppColors.error.withOpacity(0.06),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(28.r),
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 60.w,
                          height: 60.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.error.withOpacity(0.12),
                          ),
                          child: Icon(
                            isRented
                                ? Icons.block_rounded
                                : Icons.warning_amber_rounded,
                            color: AppColors.error,
                            size: 30.sp,
                          ),
                        ),
                        SizedBox(height: 12.h),
                        Text(
                          isRented ? 'KHÔNG THỂ XÓA' : 'XÁC NHẬN XÓA',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(20.w),
                    child: Column(
                      children: [
                        Text(
                          isRented
                              ? 'Giường này đã được thuê nên không thể xóa.'
                              : 'Bạn có chắc chắn muốn xóa giường này không?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5.sp,
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                        SizedBox(height: 14.h),
                        Container(
                          padding: EdgeInsets.all(14.w),
                          decoration: BoxDecoration(
                            color: AppColors.error.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(16.r),
                            border: Border.all(
                              color: AppColors.error.withOpacity(0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(8.w),
                                decoration: BoxDecoration(
                                  color: AppColors.error.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10.r),
                                ),
                                child: Icon(
                                  Icons.king_bed_rounded,
                                  color: AppColors.error,
                                  size: 18.sp,
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'GIƯỜNG',
                                      style: TextStyle(
                                        fontSize: 10.sp,
                                        color: AppColors.textTertiary,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    SizedBox(height: 2.h),
                                    Text(
                                      data['name'] ?? '',
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.error,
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
                        SizedBox(height: 12.h),
                        Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: (isRented
                                    ? AppColors.error
                                    : AppColors.warning)
                                .withOpacity(0.08),
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(
                              color: (isRented
                                      ? AppColors.error
                                      : AppColors.warning)
                                  .withOpacity(0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: isRented
                                    ? AppColors.error
                                    : AppColors.warning,
                                size: 17.sp,
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Text(
                                  isRented
                                      ? 'Giường đang có người thuê, vui lòng xử lý trả giường trước khi xóa.'
                                      : 'Hành động này không thể hoàn tác!',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: isRented
                                        ? AppColors.error
                                        : AppColors.warning,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isRented) ...[
                          SizedBox(height: 14.h),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.secondaryBg,
                              borderRadius: BorderRadius.circular(14.r),
                              border: Border.all(
                                color: deleteConfirmed
                                    ? AppColors.error.withOpacity(0.4)
                                    : AppColors.border,
                              ),
                            ),
                            child: CheckboxListTile(
                              title: Text(
                                'Tôi hiểu và muốn xóa giường này',
                                style: TextStyle(
                                  fontSize: 12.5.sp,
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              value: deleteConfirmed,
                              onChanged: (v) {
                                setDialogState(() {
                                  deleteConfirmed = v ?? false;
                                });
                                HapticFeedback.selectionClick();
                              },
                              activeColor: AppColors.error,
                              checkColor: Colors.white,
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12.w,
                                vertical: 4.h,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 20.h),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              Navigator.pop(ctx);
                            },
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.r),
                              ),
                              padding: EdgeInsets.symmetric(vertical: 14.h),
                            ),
                            child: Text(
                              isRented ? 'Đóng' : 'Hủy',
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        if (!isRented) ...[
                          SizedBox(width: 12.w),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: deleteConfirmed
                                  ? () {
                                      Navigator.pop(ctx);
                                      HapticFeedback.heavyImpact();
                                      deleteBed(data);
                                    }
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.error,
                                disabledBackgroundColor: AppColors.inactive,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16.r),
                                ),
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                              ),
                              child: Text(
                                'Xóa',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> deleteBed(Map<String, dynamic> data) async {
    if (_isRentedStatus(data['status']?.toString())) {
      showSnackBar(
        'Giường đã được thuê nên không thể xóa',
        isError: true,
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      final bedService = BedService();
      final result = await bedService.deleteBed(widget.bed.id);

      if (!mounted) return;

      setState(() => isLoading = false);

      showSnackBar(
        result,
        isError: !result.contains('thành công'),
      );

      if (result.contains('thành công')) {
        await Future.delayed(const Duration(milliseconds: 500));
        if (mounted) Navigator.pop(context, true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      showSnackBar('Lỗi: $e', isError: true);
    }
  }

  Future<void> navigateToEdit() async {
    if (!isAdmin) return;

    HapticFeedback.selectionClick();

    final latestBedDoc = await FirebaseFirestore.instance
        .collection('beds')
        .doc(widget.bedId)
        .get();

    if (!mounted) return;

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BedEditScreen(
          bed: latestBedDoc,
          roomId: widget.roomId,
          branchId: widget.branchId,
        ),
      ),
    );

    if (result == true && mounted) {
      showSnackBar('Đã cập nhật thông tin giường');
    }
  }

  void showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isError ? Icons.error_outline : Icons.check_circle_outline,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 15,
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
          borderRadius: BorderRadius.circular(12),
        ),
        margin: EdgeInsets.all(16.w),
      ),
    );
  }

  String formatDate(dynamic timestamp) {
    if (timestamp == null) return 'Không rõ';
    try {
      if (timestamp is Timestamp) {
        final d = timestamp.toDate();
        return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
      }
    } catch (_) {}
    return 'Không rõ';
  }

  Widget buildCircleShadowButton({
    required IconData icon,
    required VoidCallback onTap,
    Color backgroundColor = Colors.white,
    Color? iconColor,
    double size = 42,
  }) {
    final ic = iconColor ?? AppColors.textPrimary;
    return Container(
      width: size.w,
      height: size.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Icon(icon, size: 20.sp, color: ic),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: bedStream,
      builder: (context, bedSnapshot) {
        if (bedSnapshot.connectionState == ConnectionState.waiting &&
            !bedSnapshot.hasData) {
          return Scaffold(
            backgroundColor: AppColors.primaryBg,
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: AppColors.primary),
                  SizedBox(height: 16.h),
                  Text(
                    'Đang tải dữ liệu...',
                    style: TextStyle(
                      fontSize: 15.sp,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (bedSnapshot.hasError) {
          return Scaffold(
            backgroundColor: AppColors.primaryBg,
            body: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 72.w,
                      height: 72.w,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.error.withOpacity(0.10),
                      ),
                      child: Icon(
                        Icons.error_outline_rounded,
                        size: 32.sp,
                        color: AppColors.error,
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      'Có lỗi xảy ra',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      '${bedSnapshot.error}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    SizedBox(height: 20.h),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999.r),
                        ),
                      ),
                      icon: const Icon(Icons.arrow_back),
                      label: Text(
                        'Quay lại',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final data = bedSnapshot.hasData && bedSnapshot.data!.exists
            ? bedSnapshot.data!.data() as Map<String, dynamic>
            : widget.bed.data() as Map<String, dynamic>;

        return Scaffold(
          backgroundColor: AppColors.primaryBg,
          body: Stack(
            children: [
              Container(
                decoration: const BoxDecoration(
                  gradient: AppColors.pageGradient,
                ),
                child: CustomScrollView(
                  slivers: [
                    buildSliverAppBar(data),
                    SliverToBoxAdapter(
                      child: FadeTransition(
                        opacity: fadeAnimation,
                        child: Column(
                          children: [
                            buildHeaderSection(data),
                            SizedBox(height: 8.h),
                            buildStatusCard(data),
                            SizedBox(height: 8.h),
                            buildExpandableSection(
                              title: 'Thông tin cơ bản',
                              icon: Icons.info_outline_rounded,
                              iconColor: AppColors.primary,
                              isExpanded: showBasicInfo,
                              onToggle: () => setState(
                                () => showBasicInfo = !showBasicInfo,
                              ),
                              children: [
                                buildDetailRow(
                                  Icons.qr_code_rounded,
                                  'Mã giường',
                                  data['bedCode'] ?? 'Không rõ',
                                  AppColors.info,
                                  onLongPress: () => copyToClipboard(
                                    data['bedCode']?.toString(),
                                    'mã giường',
                                  ),
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.description_rounded,
                                  'Mô tả',
                                  (data['description']?.toString().trim().isNotEmpty ??
                                          false)
                                      ? data['description']
                                      : 'Không có mô tả',
                                  AppColors.warning,
                                  onLongPress: () => copyToClipboard(
                                    data['description']?.toString(),
                                    'mô tả',
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 8.h),
                            buildExpandableSection(
                              title: 'Thông tin giá',
                              icon: Icons.payments_outlined,
                              iconColor: AppColors.success,
                              isExpanded: showPriceInfo,
                              onToggle: () => setState(
                                () => showPriceInfo = !showPriceInfo,
                              ),
                              children: [
                                buildDetailRow(
                                  Icons.attach_money_rounded,
                                  'Giá thuê',
                                  _formatPrice(
                                    ((data['price'] ?? 0) as num).toDouble(),
                                  ),
                                  AppColors.success,
                                  onLongPress: () => copyToClipboard(
                                    data['price']?.toString(),
                                    'giá',
                                  ),
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  _statusIcon(data['status']?.toString()),
                                  'Trạng thái',
                                  _statusLabel(data['status']?.toString()),
                                  _statusColor(data['status']?.toString()),
                                ),
                              ],
                            ),
                            SizedBox(height: 8.h),
                            buildExpandableSection(
                              title: 'Thông tin khác',
                              icon: Icons.manage_accounts_rounded,
                              iconColor: AppColors.textSecondary,
                              isExpanded: showMetadata,
                              onToggle: () => setState(
                                () => showMetadata = !showMetadata,
                              ),
                              children: [
                                buildDetailRow(
                                  Icons.person_rounded,
                                  'Người tạo',
                                  data['createdBy'] ?? 'Không rõ',
                                  AppColors.textSecondary,
                                ),
                                if (data['createdAt'] != null) ...[
                                  SizedBox(height: 10.h),
                                  buildDetailRow(
                                    Icons.calendar_today_rounded,
                                    'Ngày tạo',
                                    formatDate(data['createdAt']),
                                    AppColors.info,
                                  ),
                                ],
                              ],
                            ),
                            SizedBox(height: 120.h),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (isLoading)
                Container(
                  color: Colors.black54,
                  child: Center(
                    child: Container(
                      padding: EdgeInsets.all(32.w),
                      margin: EdgeInsets.symmetric(horizontal: 40.w),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24.r),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withOpacity(0.15),
                            blurRadius: 32,
                            offset: const Offset(0, 12),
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
                              color: AppColors.primary.withOpacity(0.12),
                            ),
                            child: Center(
                              child: SizedBox(
                                width: 28.w,
                                height: 28.w,
                                child: const CircularProgressIndicator(
                                  color: AppColors.primary,
                                  strokeWidth: 3,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 16.h),
                          Text(
                            'Đang xử lý...',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            'Vui lòng chờ trong giây lát',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          floatingActionButton: buildFABStack(data),
          floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        );
      },
    );
  }

  Widget buildSliverAppBar(Map<String, dynamic> data) {
    final imageUrl = (data['imgUrl'] ?? '').toString();
    final statusColor = _statusColor(data['status']?.toString());

    return SliverAppBar(
      expandedHeight: 260.h,
      pinned: true,
      backgroundColor: AppColors.primaryBg,
      elevation: 0,
      automaticallyImplyLeading: false,
      leading: Padding(
        padding: EdgeInsets.all(8.w),
        child: buildCircleShadowButton(
          icon: Icons.arrow_back_rounded,
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.pop(context);
          },
        ),
      ),
      actions: [
        Padding(
          padding: EdgeInsets.all(8.w),
          child: buildCircleShadowButton(
            icon: Icons.share_rounded,
            onTap: () => shareBedInfo(data),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(right: 8.w, top: 8.w, bottom: 8.w),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert_rounded,
                size: 20.sp,
                color: AppColors.textPrimary,
              ),
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
                side: const BorderSide(color: AppColors.border),
              ),
              onSelected: (value) {
                if (value == 'copy') copyBedInfo(data);
                if (value == 'refresh') showSnackBar('Đã làm mới dữ liệu');
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'copy',
                  child: Row(
                    children: [
                      Icon(Icons.copy_rounded,
                          size: 18.sp, color: AppColors.primary),
                      SizedBox(width: 10.w),
                      Text(
                        'Sao chép thông tin',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'refresh',
                  child: Row(
                    children: [
                      Icon(Icons.refresh_rounded,
                          size: 18.sp, color: AppColors.info),
                      SizedBox(width: 10.w),
                      Text(
                        'Làm mới',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (imageUrl.isNotEmpty)
              CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(
                  color: AppColors.secondaryBg,
                  child: const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primary,
                      strokeWidth: 2.5,
                    ),
                  ),
                ),
                errorWidget: (_, __, ___) => buildFallbackImage(),
              )
            else
              buildFallbackImage(),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.18),
                    Colors.black.withOpacity(0.50),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 16.h,
              right: 14.w,
              child: buildImageBadge(
                icon: _statusIcon(data['status']?.toString()),
                label: _statusLabel(data['status']?.toString()),
                color: statusColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildFallbackImage() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.secondary.withOpacity(0.12),
            AppColors.tertiaryBg,
            AppColors.elevatedCard,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Container(
          width: 68.w,
          height: 68.w,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.85),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.king_bed_rounded,
            size: 32.sp,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }

  Widget buildImageBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999.r),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.28),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.sp, color: Colors.white),
          SizedBox(width: 5.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildHeaderSection(Map<String, dynamic> data) {
    final status = data['status']?.toString();
    final statusColor = _statusColor(status);

    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data['name'] ?? 'Không có tên',
            style: TextStyle(
              fontSize: 22.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 12.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              buildBadge(
                icon: _statusIcon(status),
                label: _statusLabel(status),
                color: statusColor,
              ),
              buildBadge(
                icon: Icons.qr_code_rounded,
                label: data['bedCode'] ?? 'Không rõ',
                color: AppColors.info,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget buildBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.sp, color: color),
          SizedBox(width: 6.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.sp,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildStatusCard(Map<String, dynamic> data) {
    final status = data['status']?.toString();
    final statusColor = _statusColor(status);
    final price = ((data['price'] ?? 0) as num).toDouble();

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TÌNH TRẠNG GIƯỜNG',
            style: TextStyle(
              fontSize: 11.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.textTertiary,
              letterSpacing: 0.8,
            ),
          ),
          SizedBox(height: 14.h),
          Row(
            children: [
              Expanded(
                child: buildStatCard(
                  _statusIcon(status),
                  'Trạng thái',
                  _statusLabel(status),
                  statusColor,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: buildStatCard(
                  Icons.payments_rounded,
                  'Giá thuê',
                  price <= 0 ? '0' : '${(price / 1000).toStringAsFixed(0)}k',
                  AppColors.success,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget buildStatCard(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 8.w),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: color.withOpacity(0.20)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20.sp),
          SizedBox(height: 6.h),
          Text(
            value,
            style: TextStyle(
              fontSize: 15.sp,
              fontWeight: FontWeight.w800,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: 2.h),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.sp,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget buildExpandableSection({
    required String title,
    required IconData icon,
    required Color iconColor,
    required bool isExpanded,
    required VoidCallback onToggle,
    required List<Widget> children,
  }) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: isExpanded
                ? BorderRadius.vertical(top: Radius.circular(24.r))
                : BorderRadius.circular(24.r),
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: Row(
                children: [
                  Container(
                    width: 38.w,
                    height: 38.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: iconColor.withOpacity(0.12),
                    ),
                    child: Icon(icon, size: 18.sp, color: iconColor),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      title.toUpperCase(),
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppColors.textSecondary,
                    size: 22.sp,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            Divider(
              height: 1,
              color: AppColors.divider,
              indent: 16.w,
              endIndent: 16.w,
            ),
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(children: children),
            ),
          ],
        ],
      ),
    );
  }

  Widget buildDetailRow(
    IconData icon,
    String label,
    String value,
    Color color, {
    VoidCallback? onLongPress,
  }) {
    return GestureDetector(
      onLongPress: onLongPress,
      child: Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: AppColors.secondaryBg,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 36.w,
              height: 36.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withOpacity(0.12),
              ),
              child: Icon(icon, size: 17.sp, color: color),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: AppColors.textTertiary,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  SizedBox(height: 3.h),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (onLongPress != null)
              Icon(
                Icons.touch_app_rounded,
                size: 14.sp,
                color: color.withOpacity(0.5),
              ),
          ],
        ),
      ),
    );
  }

  Widget buildFABStack(Map<String, dynamic> data) {
    final isRented = _isRentedStatus(data['status']?.toString());

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!checkingPermission && isAdmin) ...[
          FloatingActionButton(
            heroTag: 'deletebeddetail',
            backgroundColor:
                isRented ? AppColors.inactive : AppColors.error,
            foregroundColor: Colors.white,
            elevation: 4,
            onPressed: isRented
                ? () {
                    HapticFeedback.mediumImpact();
                    showSnackBar(
                      'Giường đã được thuê nên không thể xóa',
                      isError: true,
                    );
                  }
                : () {
                    HapticFeedback.mediumImpact();
                    showDeleteDialog(data);
                  },
            child: Icon(Icons.delete_outline_rounded, size: 24.sp),
          ),
          SizedBox(height: 12.h),
          FloatingActionButton(
            heroTag: 'editbeddetail',
            backgroundColor: AppColors.warning,
            foregroundColor: Colors.white,
            elevation: 4,
            onPressed: navigateToEdit,
            child: Icon(Icons.edit_outlined, size: 24.sp),
          ),
          SizedBox(height: 12.h),
        ],
      ],
    );
  }
}