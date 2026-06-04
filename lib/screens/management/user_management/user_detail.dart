import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/screens/management/contract_management/contract_management.dart';
import 'user_edit.dart';

class UserDetailScreen extends StatefulWidget {
  final DocumentSnapshot userDoc;
  final bool isCurrentUserAdmin;

  const UserDetailScreen({
    super.key,
    required this.userDoc,
    required this.isCurrentUserAdmin,
  });

  @override
  State<UserDetailScreen> createState() => UserDetailScreenState();
}

class UserDetailScreenState extends State<UserDetailScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  bool isLoading = false;
  bool showPersonalInfo = true;
  bool showLocationInfo = true;
  bool showSystemInfo = true;

  String branchName = 'Đang tải...';
  String roomName = 'Đang tải...';
  String bedName = 'Đang tải...';

  late AnimationController animationController;
  late Animation<double> fadeAnimation;
  late Stream<DocumentSnapshot> userStream;

  @override
  void initState() {
    super.initState();
    animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    fadeAnimation = CurvedAnimation(
      parent: animationController,
      curve: Curves.easeInOut,
    );
    animationController.forward();

    userStream = firestore.collection('user').doc(widget.userDoc.id).snapshots();
    loadLocationNames();
  }

  @override
  void dispose() {
    animationController.dispose();
    super.dispose();
  }

  Future<void> loadLocationNames() async {
    final userData = widget.userDoc.data() as Map<String, dynamic>;
    final branchId = userData['branchId'];
    final roomId = userData['roomId'];
    final bedId = userData['bedId'];

    String loadedBranchName = 'Chưa có';
    String loadedRoomName = 'Chưa có';
    String loadedBedName = 'Chưa có';

    try {
      if (branchId != null && branchId.toString().trim().isNotEmpty) {
        final branchDoc =
            await firestore.collection('branches').doc(branchId).get();
        loadedBranchName =
            branchDoc.exists ? (branchDoc.data()?['name'] ?? 'N/A') : 'N/A';
      }

      if (roomId != null && roomId.toString().trim().isNotEmpty) {
        final roomDoc = await firestore.collection('rooms').doc(roomId).get();
        loadedRoomName =
            roomDoc.exists ? (roomDoc.data()?['name'] ?? 'N/A') : 'N/A';
      }

      if (bedId != null && bedId.toString().trim().isNotEmpty) {
        final bedDoc = await firestore.collection('beds').doc(bedId).get();
        loadedBedName =
            bedDoc.exists ? (bedDoc.data()?['name'] ?? 'N/A') : 'N/A';
      }

      if (!mounted) return;
      setState(() {
        branchName = loadedBranchName;
        roomName = loadedRoomName;
        bedName = loadedBedName;
      });
    } catch (e) {
      debugPrint('Error loading location names: $e');
      if (!mounted) return;
      setState(() {
        branchName = loadedBranchName;
        roomName = loadedRoomName;
        bedName = loadedBedName;
      });
    }
  }

  Future<void> toggleAccountStatus() async {
    final userData = widget.userDoc.data() as Map<String, dynamic>;
    final currentStatus = userData['isDisabled'] ?? false;
    final newStatus = !currentStatus;

    final confirmed = await showConfirmDialog(
      title: newStatus ? 'Khóa tài khoản' : 'Mở khóa tài khoản',
      content: newStatus
          ? 'Bạn có chắc chắn muốn khóa tài khoản này không?'
          : 'Bạn có chắc chắn muốn mở khóa tài khoản này không?',
      icon: newStatus ? Icons.lock_outline_rounded : Icons.lock_open_rounded,
      color: newStatus ? AppColors.error : AppColors.success,
    );

    if (confirmed != true) return;

    setState(() => isLoading = true);

    try {
      final userRef = firestore.collection('user').doc(widget.userDoc.id);
      final String? bedId = userData['bedId']?.toString();

      if (newStatus && bedId != null && bedId.trim().isNotEmpty) {
        final bedRef = firestore.collection('beds').doc(bedId);
        final batch = firestore.batch();

        batch.update(bedRef, {'status': 'Trống'});
        batch.update(userRef, {
          'isDisabled': newStatus,
          'branchId': null,
          'roomId': null,
          'bedId': null,
        });

        await batch.commit();
      } else {
        await userRef.update({'isDisabled': newStatus});
      }

      if (!mounted) return;
      showSnackBar(
        newStatus ? 'Đã khóa tài khoản' : 'Đã mở khóa tài khoản',
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      showSnackBar('Có lỗi xảy ra: $e', isError: true);
    } finally {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  Future<void> toggleAdminStatus() async {
    final userData = widget.userDoc.data() as Map<String, dynamic>;
    final currentStatus = userData['isAdmin'] ?? false;
    final newStatus = !currentStatus;

    final confirmed = await showConfirmDialog(
      title: newStatus ? 'Cấp quyền Admin' : 'Bỏ quyền Admin',
      content: newStatus
          ? 'Bạn có chắc chắn muốn cấp quyền Admin cho tài khoản này?'
          : 'Bạn có chắc chắn muốn bỏ quyền Admin của tài khoản này?',
      icon: Icons.admin_panel_settings_outlined,
      color: AppColors.warning,
    );

    if (confirmed != true) return;

    setState(() => isLoading = true);

    try {
      await firestore.collection('user').doc(widget.userDoc.id).update({
        'isAdmin': newStatus,
      });

      if (!mounted) return;
      showSnackBar(newStatus ? 'Đã cấp quyền Admin' : 'Đã bỏ quyền Admin');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      showSnackBar('Có lỗi xảy ra: $e', isError: true);
    } finally {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  Future<void> toggleStaffStatus() async {
    final userData = widget.userDoc.data() as Map<String, dynamic>;
    final currentStatus = userData['isStaff'] ?? false;
    final newStatus = !currentStatus;

    final confirmed = await showConfirmDialog(
      title: newStatus ? 'Cấp quyền Staff' : 'Bỏ quyền Staff',
      content: newStatus
          ? 'Bạn có chắc chắn muốn cấp quyền Staff cho tài khoản này?'
          : 'Bạn có chắc chắn muốn bỏ quyền Staff của tài khoản này? Họ sẽ trở thành người dùng thường.',
      icon: newStatus ? Icons.badge_outlined : Icons.person_outline_rounded,
      color: newStatus ? AppColors.info : AppColors.warning,
    );

    if (confirmed != true) return;

    setState(() => isLoading = true);

    try {
      await firestore.collection('user').doc(widget.userDoc.id).update({
        'isStaff': newStatus,
      });

      if (!mounted) return;
      showSnackBar(
        newStatus ? 'Đã cấp quyền Staff' : 'Đã bỏ quyền Staff',
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      showSnackBar('Có lỗi xảy ra: $e', isError: true);
    } finally {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  Future<void> navigateToEditUser() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UserEditScreen(userDoc: widget.userDoc),
      ),
    );

    if (!mounted) return;
    if (result == true) {
      Navigator.pop(context, true);
    }
  }

  Future<void> navigateToContract() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ContractManagementScreen(
          userId: widget.userDoc.id,
          isCurrentUserAdmin: widget.isCurrentUserAdmin,
        ),
      ),
    );

    if (!mounted) return;
    if (result == true) {
      showSnackBar('Đã cập nhật hợp đồng');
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
                isError ? Icons.error_outline_rounded : Icons.check_circle_outline,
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

  void copyToClipboard(String? text, String fieldName) {
    if (text == null || text.trim().isEmpty || text == 'Chưa có') {
      showSnackBar('Không có dữ liệu để sao chép', isError: true);
      return;
    }

    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    showSnackBar('Đã sao chép $fieldName');
  }

  void copyUserInfo(Map<String, dynamic> data) {
    final text = '''
Thông tin người dùng
Tên: ${getValue(data['name'])}
Email: ${getValue(data['email'])}
SĐT: ${getValue(data['phone'])}
CCCD: ${getValue(data['cccd'])}
Địa chỉ: ${getValue(data['address'])}
Tỉnh/Thành: ${getValue(data['province'])}
Cơ sở: ${getLocationValue(branchName)}
Phòng: ${getLocationValue(roomName)}
Giường: ${getLocationValue(bedName)}
'''.trim();

    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.mediumImpact();
    showSnackBar('Đã sao chép toàn bộ thông tin');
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
      return '${dateTime.day.toString().padLeft(2, '0')}/'
          '${dateTime.month.toString().padLeft(2, '0')}/'
          '${dateTime.year} '
          '${dateTime.hour.toString().padLeft(2, '0')}:'
          '${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return 'Không rõ';
    }
  }

  String getValue(dynamic value) {
    if (value == null) return 'Chưa có';
    final str = value.toString().trim();
    return str.isEmpty ? 'Chưa có' : str;
  }

  String getLocationValue(String currentValue) {
    if (currentValue == 'Đang tải...' || currentValue == 'N/A') return 'Chưa có';
    return currentValue;
  }

  Color getStatusColor(Map<String, dynamic> data) {
    final isDisabled = data['isDisabled'] ?? false;
    final isAdmin = data['isAdmin'] ?? false;
    final isStaff = data['isStaff'] ?? false;

    if (isDisabled) return AppColors.error;
    if (isAdmin) return AppColors.warning;
    if (isStaff) return AppColors.info;
    return AppColors.success;
  }

  String getStatusText(Map<String, dynamic> data) {
    final isDisabled = data['isDisabled'] ?? false;
    final isAdmin = data['isAdmin'] ?? false;
    final isStaff = data['isStaff'] ?? false;

    if (isDisabled) return 'Bị khóa';
    if (isAdmin) return 'Admin';
    if (isStaff) return 'Staff';
    return 'Hoạt động';
  }

  IconData getStatusIcon(Map<String, dynamic> data) {
    final isDisabled = data['isDisabled'] ?? false;
    final isAdmin = data['isAdmin'] ?? false;
    final isStaff = data['isStaff'] ?? false;

    if (isDisabled) return Icons.block_rounded;
    if (isAdmin) return Icons.admin_panel_settings_rounded;
    if (isStaff) return Icons.badge_rounded;
    return Icons.check_circle_rounded;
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
      stream: userStream,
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
            ? snapshot.data!.data() as Map<String, dynamic>
            : widget.userDoc.data() as Map<String, dynamic>;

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
                              title: 'Thông tin cá nhân',
                              icon: Icons.person_outline_rounded,
                              iconColor: AppColors.primary,
                              isExpanded: showPersonalInfo,
                              onToggle: () => setState(() {
                                showPersonalInfo = !showPersonalInfo;
                              }),
                              children: [
                                buildDetailRow(
                                  Icons.email_outlined,
                                  'Email',
                                  getValue(data['email']),
                                  AppColors.info,
                                  onLongPress: () => copyToClipboard(
                                    getValue(data['email']),
                                    'email',
                                  ),
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.phone_outlined,
                                  'Số điện thoại',
                                  getValue(data['phone']),
                                  AppColors.success,
                                  onLongPress: () => copyToClipboard(
                                    getValue(data['phone']),
                                    'số điện thoại',
                                  ),
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.badge_outlined,
                                  'CCCD',
                                  getValue(data['cccd']),
                                  AppColors.warning,
                                  onLongPress: () => copyToClipboard(
                                    getValue(data['cccd']),
                                    'CCCD',
                                  ),
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.cake_outlined,
                                  'Ngày sinh',
                                  getValue(data['birthDate']),
                                  const Color(0xFF9B59B6),
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.home_outlined,
                                  'Địa chỉ',
                                  getValue(data['address']),
                                  AppColors.error,
                                  onLongPress: () => copyToClipboard(
                                    getValue(data['address']),
                                    'địa chỉ',
                                  ),
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.map_outlined,
                                  'Tỉnh/Thành phố',
                                  getValue(data['province']),
                                  AppColors.textSecondary,
                                ),
                              ],
                            ),
                            SizedBox(height: 8.h),
                            buildExpandableSection(
                              title: 'Thông tin chỗ ở',
                              icon: Icons.meeting_room_outlined,
                              iconColor: AppColors.warning,
                              isExpanded: showLocationInfo,
                              onToggle: () => setState(() {
                                showLocationInfo = !showLocationInfo;
                              }),
                              children: [
                                buildDetailRow(
                                  Icons.business_outlined,
                                  'Cơ sở',
                                  getLocationValue(branchName),
                                  AppColors.warning,
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.meeting_room_outlined,
                                  'Phòng',
                                  getLocationValue(roomName),
                                  AppColors.info,
                                ),
                                SizedBox(height: 10.h),
                                buildDetailRow(
                                  Icons.king_bed_outlined,
                                  'Giường',
                                  getLocationValue(bedName),
                                  AppColors.success,
                                ),
                              ],
                            ),
                            SizedBox(height: 8.h),
                            buildExpandableSection(
                              title: 'Thông tin hệ thống',
                              icon: Icons.settings_outlined,
                              iconColor: AppColors.textSecondary,
                              isExpanded: showSystemInfo,
                              onToggle: () => setState(() {
                                showSystemInfo = !showSystemInfo;
                              }),
                              children: [
                                buildDetailRow(
                                  Icons.warning_amber_rounded,
                                  'Số cảnh báo',
                                  '${data['warningCount'] ?? 0}',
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
              widget.isCurrentUserAdmin ? buildFABStack(data) : null,
          floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        );
      },
    );
  }

  Widget buildSliverAppBar(Map<String, dynamic> data) {
    final avatarUrl = data['avatarUrl']?.toString() ?? '';
    final name = getValue(data['name']);
    final statusColor = getStatusColor(data);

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
            icon: Icons.copy_rounded,
            onTap: () => copyUserInfo(data),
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
                if (value == 'copy') {
                  copyUserInfo(data);
                }
                if (value == 'refresh') {
                  showSnackBar('Đã làm mới dữ liệu');
                }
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
        titlePadding: EdgeInsets.only(left: 56.w, bottom: 16.h, right: 16.w),
        background: Stack(
          fit: StackFit.expand,
          children: [
            avatarUrl.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: avatarUrl,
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
                    errorWidget: (_, __, ___) => buildFallbackAvatar(),
                  )
                : buildFallbackAvatar(),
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
                icon: getStatusIcon(data),
                label: getStatusText(data),
                color: statusColor,
              ),
            ),
            Positioned(
              left: 16.w,
              bottom: 16.h,
              child: Text(
                name,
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

  Widget buildFallbackAvatar() {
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
            Icons.person_rounded,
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
    final warningCount = data['warningCount'] ?? 0;
    final isDisabled = data['isDisabled'] ?? false;
    final hasAssignedBed = getLocationValue(bedName) != 'Chưa có';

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
                  Icons.warning_amber_rounded,
                  'Cảnh báo',
                  '$warningCount',
                  AppColors.warning,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: buildStatCard(
                  isDisabled
                      ? Icons.lock_outline_rounded
                      : Icons.check_circle_rounded,
                  'Tài khoản',
                  isDisabled ? 'Khóa' : 'Mở',
                  isDisabled ? AppColors.error : AppColors.success,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: buildStatCard(
                  hasAssignedBed
                      ? Icons.king_bed_outlined
                      : Icons.person_outline_rounded,
                  'Lưu trú',
                  hasAssignedBed ? 'Có' : 'Chưa',
                  hasAssignedBed ? AppColors.primary : AppColors.textSecondary,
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
              fontSize: 16.sp,
              fontWeight: FontWeight.w800,
              color: color,
            ),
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
    final isAdmin = data['isAdmin'] ?? false;
    final isStaff = data['isStaff'] ?? false;
    final isDisabled = data['isDisabled'] ?? false;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        FloatingActionButton(
          heroTag: 'lockuserdetail',
          backgroundColor: isDisabled ? AppColors.success : AppColors.error,
          foregroundColor: Colors.white,
          elevation: 4,
          onPressed: () {
            HapticFeedback.mediumImpact();
            toggleAccountStatus();
          },
          child: Icon(
            isDisabled ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
            size: 24.sp,
          ),
        ),
        SizedBox(height: 12.h),
        FloatingActionButton(
          heroTag: 'staffuserdetail',
          backgroundColor: AppColors.info,
          foregroundColor: Colors.white,
          elevation: 4,
          onPressed: () {
            HapticFeedback.selectionClick();
            toggleStaffStatus();
          },
          child: Icon(
            isStaff ? Icons.person_remove_alt_1_rounded : Icons.badge_rounded,
            size: 24.sp,
          ),
        ),
        SizedBox(height: 12.h),
        FloatingActionButton(
          heroTag: 'adminuserdetail',
          backgroundColor: AppColors.warning,
          foregroundColor: Colors.white,
          elevation: 4,
          onPressed: () {
            HapticFeedback.selectionClick();
            toggleAdminStatus();
          },
          child: Icon(
            isAdmin
                ? Icons.remove_moderator_rounded
                : Icons.admin_panel_settings_rounded,
            size: 24.sp,
          ),
        ),
        SizedBox(height: 12.h),
        FloatingActionButton(
          heroTag: 'edituserdetail',
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 4,
          onPressed: navigateToEditUser,
          child: Icon(Icons.edit_outlined, size: 24.sp),
        ),
        SizedBox(height: 12.h),
        FloatingActionButton(
          heroTag: 'contractuserdetail',
          backgroundColor: AppColors.success,
          foregroundColor: Colors.white,
          elevation: 4,
          onPressed: navigateToContract,
          child: Icon(Icons.note_add_outlined, size: 24.sp),
        ),
      ],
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