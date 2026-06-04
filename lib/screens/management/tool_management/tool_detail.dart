import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:intl/intl.dart';

import 'package:homestay/services/tool_services.dart';
import 'tool_edit.dart';

class ToolDetailScreen extends StatefulWidget {
  final DocumentSnapshot<Map<String, dynamic>> toolDoc;
  final bool isCurrentUserAdmin;

  const ToolDetailScreen({
    super.key,
    required this.toolDoc,
    required this.isCurrentUserAdmin,
  });

  @override
  State<ToolDetailScreen> createState() => _ToolDetailScreenState();
}

class _ToolDetailScreenState extends State<ToolDetailScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseAuth auth = FirebaseAuth.instance;
  final ToolServices toolServices = ToolServices();
  final TextEditingController reportController = TextEditingController();

  bool isLoading = false;
  bool showBasicInfo = true;
  bool showLocationInfo = true;
  bool showReportInfo = true;

  String branchName = 'Đang tải...';
  String roomName = 'Đang tải...';
  String bedCode = 'Đang tải...';
  String deviceScopeLabel = 'Đang tải...';

  late DocumentSnapshot<Map<String, dynamic>> currentToolDoc;
  late AnimationController animationController;
  late Animation<double> fadeAnimation;
  late Stream<DocumentSnapshot<Map<String, dynamic>>> toolStream;

  @override
  void initState() {
    super.initState();
    currentToolDoc = widget.toolDoc;

    animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    fadeAnimation = CurvedAnimation(
      parent: animationController,
      curve: Curves.easeInOut,
    );

    animationController.forward();

    toolStream =
        firestore.collection('tools').doc(widget.toolDoc.id).snapshots();

    loadLocationNames();
  }

  @override
  void dispose() {
    animationController.dispose();
    reportController.dispose();
    super.dispose();
  }

  void safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  String displayValue(dynamic value, {String fallback = 'Chưa có'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  String? normalizeId(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return null;
    return text;
  }

  bool get isBranchLevel {
    final data = currentToolDoc.data() ?? {};
    final roomId = normalizeId(data['roomId']);
    final bedId = normalizeId(data['bedId']);
    return roomId == null && bedId == null;
  }

  bool get isRoomLevel {
    final data = currentToolDoc.data() ?? {};
    final roomId = normalizeId(data['roomId']);
    final bedId = normalizeId(data['bedId']);
    return roomId != null && bedId == null;
  }

  bool get isBedLevel {
    final data = currentToolDoc.data() ?? {};
    final roomId = normalizeId(data['roomId']);
    final bedId = normalizeId(data['bedId']);
    return roomId != null && bedId != null;
  }

  Future<void> reloadToolDoc() async {
    try {
      final latest =
          await firestore.collection('tools').doc(currentToolDoc.id).get();
      if (!latest.exists) return;

      safeSetState(() {
        currentToolDoc = latest;
      });

      await loadLocationNames();
    } catch (e) {
      debugPrint('Reload tool failed: $e');
    }
  }

  Future<void> loadLocationNames() async {
    final toolData = currentToolDoc.data() ?? {};
    final branchId = normalizeId(toolData['branchId']);
    final roomId = normalizeId(toolData['roomId']);
    final bedId = normalizeId(toolData['bedId']);

    String loadedBranchName = 'Chưa có';
    String loadedRoomName = 'Không có';
    String loadedBedCode = 'Không có';
    String loadedScope = 'Không xác định';

    try {
      if (branchId != null) {
        final branchDoc =
            await firestore.collection('branches').doc(branchId).get();
        loadedBranchName = branchDoc.exists
            ? displayValue(branchDoc.data()?['name'], fallback: 'N/A')
            : 'N/A';
      }

      if (roomId != null) {
        final roomDoc = await firestore.collection('rooms').doc(roomId).get();
        loadedRoomName = roomDoc.exists
            ? displayValue(roomDoc.data()?['name'], fallback: 'N/A')
            : 'N/A';
      }

      if (bedId != null) {
        final bedDoc = await firestore.collection('beds').doc(bedId).get();
        loadedBedCode = bedDoc.exists
            ? displayValue(bedDoc.data()?['bedCode'], fallback: 'N/A')
            : 'N/A';
      }

      if (roomId == null && bedId == null) {
        loadedScope = 'Thiết bị chung của chi nhánh';
      } else if (roomId != null && bedId == null) {
        loadedScope = 'Thiết bị chung của phòng';
      } else if (roomId != null && bedId != null) {
        loadedScope = 'Thiết bị riêng của giường';
      }

      if (!mounted) return;
      setState(() {
        branchName = loadedBranchName;
        roomName = loadedRoomName;
        bedCode = loadedBedCode;
        deviceScopeLabel = loadedScope;
      });
    } catch (e) {
      debugPrint('Error loading location names: $e');
      if (!mounted) return;
      setState(() {
        branchName = loadedBranchName;
        roomName = loadedRoomName;
        bedCode = loadedBedCode;
        deviceScopeLabel = isBranchLevel
            ? 'Thiết bị chung của chi nhánh'
            : isRoomLevel
                ? 'Thiết bị chung của phòng'
                : isBedLevel
                    ? 'Thiết bị riêng của giường'
                    : 'Không xác định';
      });
    }
  }

  Future<void> navigateToEditTool() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ToolEditScreen(toolDoc: currentToolDoc),
      ),
    );

    if (!mounted) return;
    if (result == true) {
      await reloadToolDoc();
    }
  }

  Future<void> deleteTool() async {
    final confirmed = await showConfirmDialog(
      title: 'Xóa thiết bị',
      content: 'Bạn có chắc chắn muốn xóa thiết bị này không? Hành động này không thể hoàn tác.',
      icon: Icons.delete_forever_rounded,
      color: AppColors.error,
    );

    if (confirmed != true) return;

    setState(() => isLoading = true);

    try {
      await firestore.collection('tools').doc(currentToolDoc.id).delete();

      if (!mounted) return;
      showSnackBar('Đã xóa thiết bị');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      showSnackBar('Có lỗi xảy ra: $e', isError: true);
    } finally {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  Future<void> showReportDialog() async {
    reportController.clear();

    final confirmed = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierLabel: '',
      barrierColor: Colors.black.withOpacity(0.7),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (ctx, anim, _, child) {
        return FadeTransition(
          opacity: anim,
          child: Transform.scale(
            scale: Curves.easeOutBack.transform(anim.value),
            child: child,
          ),
        );
      },
      pageBuilder: (ctx, _, __) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28.r),
              boxShadow: [
                BoxShadow(
                  color: AppColors.warning.withOpacity(0.18),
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
                    color: AppColors.warning.withOpacity(0.06),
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
                          color: AppColors.warning.withOpacity(0.12),
                        ),
                        child: Icon(
                          Icons.report_problem_outlined,
                          color: AppColors.warning,
                          size: 30.sp,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        'BÁO CÁO THIẾT BỊ',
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
                        'Nhập mô tả tình trạng để bộ phận phụ trách kiểm tra và xử lý nhanh hơn.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5.sp,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                      SizedBox(height: 16.h),
                      TextField(
                        controller: reportController,
                        maxLines: 4,
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: AppColors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Mô tả chi tiết tình trạng thiết bị...',
                          hintStyle: TextStyle(
                            fontSize: 13.sp,
                            color: AppColors.textTertiary,
                          ),
                          filled: true,
                          fillColor: AppColors.secondaryBg,
                          contentPadding: EdgeInsets.all(16.w),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16.r),
                            borderSide:
                                const BorderSide(color: AppColors.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16.r),
                            borderSide:
                                const BorderSide(color: AppColors.border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16.r),
                            borderSide: const BorderSide(
                              color: AppColors.warning,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 18.h),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: AppColors.border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16.r),
                                ),
                                padding: EdgeInsets.symmetric(vertical: 14.h),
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
                          SizedBox(width: 12.w),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                if (reportController.text.trim().isEmpty) {
                                  showSnackBar(
                                    'Vui lòng nhập mô tả',
                                    isError: true,
                                  );
                                  return;
                                }
                                Navigator.pop(ctx, true);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.warning,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16.r),
                                ),
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                              ),
                              child: Text(
                                'Xác nhận',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed == true) {
      await submitReport();
    }
  }

  Future<void> submitReport() async {
    final description = reportController.text.trim();
    if (description.isEmpty) {
      showSnackBar('Vui lòng nhập mô tả', isError: true);
      return;
    }

    setState(() => isLoading = true);

    try {
      final currentUser = auth.currentUser;
      if (currentUser == null) {
        showSnackBar('Vui lòng đăng nhập', isError: true);
        return;
      }

      final userDoc =
          await firestore.collection('user').doc(currentUser.uid).get();

      final userName = displayValue(
        userDoc.data()?['name'],
        fallback: 'Anonymous',
      );

      final result = await toolServices.reportTool(
        toolId: currentToolDoc.id,
        userId: currentUser.uid,
        userName: userName,
        reportDescription: description,
      );

      if (!mounted) return;

      if (result.startsWith('Lỗi:')) {
        showSnackBar(result, isError: true);
        return;
      }

      reportController.clear();
      await reloadToolDoc();

      if (!mounted) return;
      showSnackBar(result);
    } catch (e) {
      if (!mounted) return;
      showSnackBar('Có lỗi xảy ra: $e', isError: true);
    } finally {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  Future<bool?> showConfirmDialog({
    required String title,
    required String content,
    required IconData icon,
    required Color color,
  }) {
    return showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierLabel: '',
      barrierColor: Colors.black.withOpacity(0.7),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (ctx, anim, _, child) {
        return FadeTransition(
          opacity: anim,
          child: Transform.scale(
            scale: Curves.easeOutBack.transform(anim.value),
            child: child,
          ),
        );
      },
      pageBuilder: (ctx, _, __) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28.r),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.18),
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
                    color: color.withOpacity(0.06),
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
                          color: color.withOpacity(0.12),
                        ),
                        child: Icon(icon, color: color, size: 30.sp),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        title.toUpperCase(),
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
                        content,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5.sp,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                      SizedBox(height: 18.h),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: AppColors.border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16.r),
                                ),
                                padding: EdgeInsets.symmetric(vertical: 14.h),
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
                          SizedBox(width: 12.w),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: color,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16.r),
                                ),
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                              ),
                              child: Text(
                                'Xác nhận',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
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
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline,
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

  String formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return 'Không rõ';
    try {
      DateTime dateTime;
      if (timestamp is Timestamp) {
        dateTime = timestamp.toDate();
      } else if (timestamp is String) {
        dateTime = DateTime.parse(timestamp);
      } else {
        return 'Không rõ';
      }

      return DateFormat('dd/MM/yyyy HH:mm').format(dateTime);
    } catch (_) {
      return 'Không rõ';
    }
  }

  Color getStatusColor(String status) {
    switch (status) {
      case 'Hoạt động':
        return AppColors.success;
      case 'Đang chờ sửa':
        return AppColors.warning;
      case 'Đang sửa':
        return AppColors.info;
      case 'Hỏng':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  String getStatusText(String status) {
    switch (status) {
      case 'Hoạt động':
        return 'Hoạt động';
      case 'Đang chờ sửa':
        return 'Chờ sửa';
      case 'Đang sửa':
        return 'Đang sửa';
      case 'Hỏng':
        return 'Hỏng';
      default:
        return 'Không rõ';
    }
  }

  IconData getStatusIcon(String status) {
    switch (status) {
      case 'Hoạt động':
        return Icons.check_circle_rounded;
      case 'Đang chờ sửa':
        return Icons.schedule_rounded;
      case 'Đang sửa':
        return Icons.build_circle_rounded;
      case 'Hỏng':
        return Icons.cancel_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  Color getScopeColor() {
    if (isBranchLevel) return AppColors.warning;
    if (isRoomLevel) return AppColors.info;
    if (isBedLevel) return AppColors.success;
    return AppColors.textSecondary;
  }

  IconData getScopeIcon() {
    if (isBranchLevel) return Icons.apartment_rounded;
    if (isRoomLevel) return Icons.meeting_room_outlined;
    if (isBedLevel) return Icons.king_bed_outlined;
    return Icons.device_unknown_rounded;
  }

  String getScopeShortText() {
    if (isBranchLevel) return 'Chi nhánh';
    if (isRoomLevel) return 'Phòng';
    if (isBedLevel) return 'Giường';
    return 'Khác';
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
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: toolStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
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

        if (snapshot.hasError) {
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
                      '${snapshot.error}',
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
                      icon: const Icon(Icons.arrow_back_rounded),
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

        final data = snapshot.hasData && snapshot.data!.exists
            ? (snapshot.data!.data() ?? <String, dynamic>{})
            : (widget.toolDoc.data() ?? <String, dynamic>{});

        if (snapshot.hasData && snapshot.data!.exists) {
          currentToolDoc = snapshot.data!;
        }

        displayValue(data['status'], fallback: 'Không rõ');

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
                            SizedBox(height: 8.h),
                            buildOverviewCard(data),
                            SizedBox(height: 8.h),
                            buildExpandableSection(
                              title: 'Thông tin thiết bị',
                              icon: Icons.handyman_outlined,
                              iconColor: AppColors.primary,
                              isExpanded: showBasicInfo,
                              onToggle: () => setState(() {
                                showBasicInfo = !showBasicInfo;
                              }),
                              children: [
                                buildDetailRow(
                                  Icons.label_outline_rounded,
                                  'Tên thiết bị',
                                  displayValue(
                                    data['name'],
                                    fallback: 'Không có tên',
                                  ),
                                  AppColors.primary,
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.description_outlined,
                                  'Mô tả',
                                  displayValue(
                                    data['description'],
                                    fallback: 'Không có mô tả',
                                  ),
                                  AppColors.info,
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.attach_money_rounded,
                                  'Giá',
                                  '${(data['price'] ?? 0).toString()} VNĐ',
                                  AppColors.warning,
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.calendar_today_rounded,
                                  'Ngày tạo',
                                  formatTimestamp(data['createdAt']),
                                  AppColors.info,
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.update_rounded,
                                  'Cập nhật lần cuối',
                                  formatTimestamp(data['updateAt']),
                                  AppColors.textSecondary,
                                ),
                              ],
                            ),
                            SizedBox(height: 8.h),
                            buildExpandableSection(
                              title: 'Thông tin vị trí',
                              icon: Icons.location_on_outlined,
                              iconColor: getScopeColor(),
                              isExpanded: showLocationInfo,
                              onToggle: () => setState(() {
                                showLocationInfo = !showLocationInfo;
                              }),
                              children: [
                                buildDetailRow(
                                  getScopeIcon(),
                                  'Phạm vi thiết bị',
                                  deviceScopeLabel,
                                  getScopeColor(),
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.business_outlined,
                                  'Chi nhánh',
                                  branchName,
                                  AppColors.warning,
                                ),
                                if (isRoomLevel || isBedLevel) ...[
                                  SizedBox(height: 10.h),
                                  buildDetailRow(
                                    Icons.meeting_room_outlined,
                                    'Phòng',
                                    roomName,
                                    AppColors.info,
                                  ),
                                ],
                                if (isBedLevel) ...[
                                  SizedBox(height: 10.h),
                                  buildDetailRow(
                                    Icons.king_bed_outlined,
                                    'Mã giường',
                                    bedCode,
                                    AppColors.success,
                                  ),
                                ],
                              ],
                            ),
                            if ((data['reports'] as List?)?.isNotEmpty ?? false) ...[
                              SizedBox(height: 8.h),
                              buildExpandableSection(
                                title:
                                    'Danh sách báo cáo (${(data['reports'] as List).length})',
                                icon: Icons.report_problem_outlined,
                                iconColor: AppColors.warning,
                                isExpanded: showReportInfo,
                                onToggle: () => setState(() {
                                  showReportInfo = !showReportInfo;
                                }),
                                children: buildReportChildren(data),
                              ),
                            ],
                            SizedBox(height: 120.h),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (isLoading) buildLoadingOverlay(),
            ],
          ),
          floatingActionButton:
              widget.isCurrentUserAdmin ? buildFABStack(data) : buildUserFAB(),
          floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        );
      },
    );
  }

  Widget buildSliverAppBar(Map<String, dynamic> data) {
    final imageUrl = data['imgUrl']?.toString() ?? '';
    final name = displayValue(data['name'], fallback: 'Không có tên');
    final status = displayValue(data['status'], fallback: 'Không rõ');
    final statusColor = getStatusColor(status);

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
            Navigator.pop(context, true);
          },
        ),
      ),
      actions: [
        Padding(
          padding: EdgeInsets.all(8.w),
          child: buildCircleShadowButton(
            icon: Icons.refresh_rounded,
            onTap: () async {
              HapticFeedback.lightImpact();
              await reloadToolDoc();
              showSnackBar('Đã làm mới dữ liệu');
            },
          ),
        ),
        if (widget.isCurrentUserAdmin)
          Padding(
            padding: EdgeInsets.only(right: 8.w, top: 8.w, bottom: 8.w),
            child: buildCircleShadowButton(
              icon: Icons.edit_outlined,
              onTap: () {
                HapticFeedback.selectionClick();
                navigateToEditTool();
              },
              backgroundColor: Colors.white,
              iconColor: AppColors.primary,
            ),
          ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: EdgeInsets.only(left: 56.w, bottom: 16.h, right: 16.w),
        background: Stack(
          fit: StackFit.expand,
          children: [
            imageUrl.isNotEmpty
                ? CachedNetworkImage(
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
                    errorWidget: (_, __, ___) => buildFallbackToolImage(),
                  )
                : buildFallbackToolImage(),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.18),
                    Colors.black.withOpacity(0.52),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 18.h,
              right: 14.w,
              child: buildImageBadge(
                icon: getStatusIcon(status),
                label: getStatusText(status),
                color: statusColor,
              ),
            ),
            Positioned(
              left: 16.w,
              bottom: 16.h,
              right: 90.w,
              child: Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  shadows: [
                    Shadow(
                      color: Colors.black.withOpacity(0.28),
                      blurRadius: 12,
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

  Widget buildFallbackToolImage() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.secondaryBg,
            AppColors.elevatedCard,
            AppColors.tertiaryBg,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Container(
          width: 72.w,
          height: 72.w,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.88),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.handyman_rounded,
            size: 34.sp,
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

  Widget buildOverviewCard(Map<String, dynamic> data) {
    final reports = List.from(data['reports'] ?? []);
    final status = displayValue(data['status'], fallback: 'Không rõ');
    final hasReport = data['reportStatus'] == true;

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
            'TỔNG QUAN',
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
                  getStatusIcon(status),
                  'Trạng thái',
                  getStatusText(status),
                  getStatusColor(status),
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: buildStatCard(
                  getScopeIcon(),
                  'Phạm vi',
                  getScopeShortText(),
                  getScopeColor(),
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: buildStatCard(
                  hasReport
                      ? Icons.report_problem_outlined
                      : Icons.check_circle_outline_rounded,
                  'Báo cáo',
                  reports.isEmpty ? '0' : '${reports.length}',
                  hasReport ? AppColors.warning : AppColors.success,
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              buildBadge(
                icon: getStatusIcon(status),
                label: getStatusText(status),
                color: getStatusColor(status),
              ),
              buildBadge(
                icon: getScopeIcon(),
                label: getScopeShortText(),
                color: getScopeColor(),
              ),
              if (hasReport)
                buildBadge(
                  icon: Icons.notifications_active_outlined,
                  label: 'Đã báo cáo',
                  color: AppColors.warning,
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w800,
              color: color,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 2.h),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.sp,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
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
    Color color,
  ) {
    return Container(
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
        ],
      ),
    );
  }

  List<Widget> buildReportChildren(Map<String, dynamic> data) {
    final reports = List.from(data['reports'] ?? []);

    return reports.map((report) {
      final reportData = Map<String, dynamic>.from(report as Map);
      final userName = displayValue(reportData['userName'], fallback: 'N/A');
      final description =
          displayValue(reportData['description'], fallback: 'N/A');
      final reportedAt = formatTimestamp(reportData['reportedAt']);
      final reportStatus =
          displayValue(reportData['status'], fallback: 'Chờ xử lý');

      return Padding(
        padding: EdgeInsets.only(bottom: 10.h),
        child: Container(
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: AppColors.secondaryBg,
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36.w,
                    height: 36.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.warning.withOpacity(0.12),
                    ),
                    child: Icon(
                      Icons.person_outline_rounded,
                      size: 17.sp,
                      color: AppColors.warning,
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Text(
                      userName,
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  buildBadge(
                    icon: Icons.schedule_rounded,
                    label: reportStatus,
                    color: AppColors.warning,
                  ),
                ],
              ),
              SizedBox(height: 10.h),
              Text(
                description,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                reportedAt,
                style: TextStyle(
                  fontSize: 11.sp,
                  color: AppColors.textTertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }

  Widget buildFABStack(Map<String, dynamic> data) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        FloatingActionButton(
          heroTag: 'reporttooldetail',
          backgroundColor: AppColors.warning,
          foregroundColor: Colors.white,
          elevation: 4,
          onPressed: () {
            HapticFeedback.mediumImpact();
            showReportDialog();
          },
          child: Icon(Icons.report_problem_outlined, size: 24.sp),
        ),
        SizedBox(height: 12.h),
        FloatingActionButton(
          heroTag: 'edittooldetail',
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 4,
          onPressed: () {
            HapticFeedback.selectionClick();
            navigateToEditTool();
          },
          child: Icon(Icons.edit_outlined, size: 24.sp),
        ),
        SizedBox(height: 12.h),
        FloatingActionButton(
          heroTag: 'deletetooldetail',
          backgroundColor: AppColors.error,
          foregroundColor: Colors.white,
          elevation: 4,
          onPressed: () {
            HapticFeedback.mediumImpact();
            deleteTool();
          },
          child: Icon(Icons.delete_outline_rounded, size: 24.sp),
        ),
      ],
    );
  }

  Widget buildUserFAB() {
    return FloatingActionButton(
      heroTag: 'reporttooluserdetail',
      backgroundColor: AppColors.warning,
      foregroundColor: Colors.white,
      elevation: 4,
      onPressed: () {
        HapticFeedback.mediumImpact();
        showReportDialog();
      },
      child: Icon(Icons.report_problem_outlined, size: 24.sp),
    );
  }

  Widget buildLoadingOverlay() {
    return Container(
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
    );
  }
}