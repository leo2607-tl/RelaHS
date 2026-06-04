// lib/screens/management/staff_task_management/staff_task_management.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/screens/management/staff_task_management/staff_task_complete.dart';
import 'package:homestay/screens/management/staff_task_management/staff_task_complete_history.dart';
import 'package:homestay/screens/management/task_management/task_detail.dart';
import 'package:homestay/services/task_services.dart';

class StaffTaskManagementScreen extends StatefulWidget {
  const StaffTaskManagementScreen({super.key});

  @override
  State<StaffTaskManagementScreen> createState() =>
      _StaffTaskManagementScreenState();
}

class _StaffTaskManagementScreenState extends State<StaffTaskManagementScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final TaskServices _taskServices = TaskServices();

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  final Map<String, String> _branchNameCache = {};

  String? get _staffId => _auth.currentUser?.uid;

  String _selectedFilter = 'all';

  String _displayValue(dynamic value, {String fallback = 'Chưa có'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  List<String> _readToolIds(Map<String, dynamic> data) {
    return List<String>.from(data['toolIds'] ?? []);
  }

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutCubic,
      ),
    );

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  String _getTaskTypeLabel(String rawType) {
    switch (rawType.trim()) {
      case 'fix_tool':
        return 'Fix tool';
      case 'free_task':
        return 'Task tự do';
      default:
        return 'Không xác định';
    }
  }

  Color _getTaskTypeColor(String rawType) {
    switch (rawType.trim()) {
      case 'fix_tool':
        return AppColors.warning;
      case 'free_task':
        return AppColors.info;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getTaskTypeIcon(String rawType) {
    switch (rawType.trim()) {
      case 'fix_tool':
        return Icons.build_circle_rounded;
      case 'free_task':
        return Icons.task_alt_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Mới tạo':
        return AppColors.warning;
      case 'Đang làm':
        return AppColors.info;
      case 'Tạm dừng':
        return const Color(0xFFF39C12);
      case 'Hoàn thành':
        return AppColors.success;
      case 'Hủy':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'Mới tạo':
        return Icons.fiber_new_rounded;
      case 'Đang làm':
        return Icons.autorenew_rounded;
      case 'Tạm dừng':
        return Icons.pause_circle_rounded;
      case 'Hoàn thành':
        return Icons.check_circle_rounded;
      case 'Hủy':
        return Icons.cancel_rounded;
      default:
        return Icons.info_outline_rounded;
    }
  }

  int _getStatusPriority(String status) {
    switch (status) {
      case 'Đang làm':
        return 0;
      case 'Mới tạo':
        return 1;
      case 'Tạm dừng':
        return 2;
      case 'Hoàn thành':
        return 3;
      case 'Hủy':
        return 4;
      default:
        return 5;
    }
  }

  DateTime _extractSortDate(Map<String, dynamic> data) {
    final updatedAt = data['updatedAt'];
    final createdAt = data['createdAt'];

    if (updatedAt is Timestamp) return updatedAt.toDate();
    if (createdAt is Timestamp) return createdAt.toDate();
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return 'N/A';

    try {
      DateTime dateTime;
      if (timestamp is Timestamp) {
        dateTime = timestamp.toDate();
      } else {
        return 'N/A';
      }

      final hh = dateTime.hour.toString().padLeft(2, '0');
      final mm = dateTime.minute.toString().padLeft(2, '0');
      final dd = dateTime.day.toString().padLeft(2, '0');
      final MM = dateTime.month.toString().padLeft(2, '0');
      final yyyy = dateTime.year.toString();
      return '$dd/$MM/$yyyy • $hh:$mm';
    } catch (_) {
      return 'N/A';
    }
  }

  Future<String> _getBranchName(String? branchId) async {
    if (branchId == null || branchId.trim().isEmpty) {
      return 'Chưa có chi nhánh';
    }

    if (_branchNameCache.containsKey(branchId)) {
      return _branchNameCache[branchId]!;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('branches')
          .doc(branchId)
          .get();

      if (!doc.exists) {
        _branchNameCache[branchId] = branchId;
        return branchId;
      }

      final data = doc.data() ?? {};
      final name = (data['name'] ?? '').toString().trim();
      final resolved = name.isEmpty ? branchId : name;
      _branchNameCache[branchId] = resolved;
      return resolved;
    } catch (_) {
      return branchId;
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: Colors.white,
                size: 18.sp,
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.r),
        ),
        margin: EdgeInsets.all(16.w),
      ),
    );
  }

  Future<void> _confirmTask(
    DocumentSnapshot<Map<String, dynamic>> taskDoc,
  ) async {
    if (_staffId == null) {
      _showSnackBar('Không tìm thấy người dùng đăng nhập', isError: true);
      return;
    }

    final data = taskDoc.data();
    if (data == null) {
      _showSnackBar('Không đọc được dữ liệu task', isError: true);
      return;
    }

    final status = (data['status'] ?? '').toString().trim();
    if (status != 'Mới tạo' && status != 'Tạm dừng') {
      _showSnackBar(
        'Chỉ có thể xác nhận task ở trạng thái Mới tạo hoặc Tạm dừng',
        isError: true,
      );
      return;
    }

    final toolIds = _readToolIds(data);
    final result = await _taskServices.confirmTask(
      taskId: taskDoc.id,
      staffId: _staffId!,
      toolIds: toolIds,
    );

    if (!mounted) return;
    _showSnackBar(result, isError: result.startsWith('Lỗi:'));
  }

  Future<void> _openCompleteTask(
    DocumentSnapshot<Map<String, dynamic>> taskDoc,
  ) async {
    final data = taskDoc.data();
    if (data == null) {
      _showSnackBar('Không đọc được dữ liệu task', isError: true);
      return;
    }

    final status = (data['status'] ?? '').toString().trim();
    if (status != 'Đang làm') {
      _showSnackBar(
        'Chỉ có thể hoàn thành task khi đang ở trạng thái Đang làm',
        isError: true,
      );
      return;
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StaffTaskCompleteScreen(taskDoc: taskDoc),
      ),
    );

    if (!mounted) return;

    if (result == true) {
      _showSnackBar('Đã gửi báo cáo hoàn thành task');
    }
  }

  Future<void> _openTaskDetail(
    DocumentSnapshot<Map<String, dynamic>> taskDoc,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskDetailScreen(
          taskDoc: taskDoc,
          isCurrentUserAdmin: false,
        ),
      ),
    );
  }

  Future<void> _openCompleteHistory() async {
    if (_staffId == null) {
      _showSnackBar('Không tìm thấy người dùng đăng nhập', isError: true);
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StaffTaskCompleteHistoryScreen(
          onlyCurrentStaff: true,
          staffId: _staffId!,
        ),
      ),
    );
  }

  List<DocumentSnapshot<Map<String, dynamic>>> _sortTasks(
    List<DocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final sorted = [...docs];
    sorted.sort((a, b) {
      final aData = a.data() ?? {};
      final bData = b.data() ?? {};

      final aStatus = _displayValue(aData['status'], fallback: 'Không xác định');
      final bStatus = _displayValue(bData['status'], fallback: 'Không xác định');

      final p = _getStatusPriority(aStatus).compareTo(_getStatusPriority(bStatus));
      if (p != 0) return p;

      final aDate = _extractSortDate(aData);
      final bDate = _extractSortDate(bData);
      return bDate.compareTo(aDate);
    });
    return sorted;
  }

  List<DocumentSnapshot<Map<String, dynamic>>> _applyFilter(
    List<DocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    if (_selectedFilter == 'all') return docs;

    return docs.where((doc) {
      final data = doc.data() ?? {};
      final status = _displayValue(data['status'], fallback: '');
      return status == _selectedFilter;
    }).toList();
  }

  Widget _buildCircleActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required Color backgroundColor,
    required Color iconColor,
    double size = 46,
  }) {
    return Container(
      width: size.w,
      height: size.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: backgroundColor == Colors.white
                ? Colors.black.withOpacity(0.10)
                : backgroundColor.withOpacity(0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: backgroundColor,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Icon(icon, size: 20.sp, color: iconColor),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final color = _getStatusColor(status);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_getStatusIcon(status), size: 14.sp, color: color),
          SizedBox(width: 6.w),
          Text(
            status,
            style: TextStyle(
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeBadge(String rawType) {
    final color = _getTaskTypeColor(rawType);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_getTaskTypeIcon(rawType), size: 14.sp, color: color),
          SizedBox(width: 6.w),
          Text(
            _getTaskTypeLabel(rawType),
            style: TextStyle(
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: color.withOpacity(0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.sp, color: color),
          SizedBox(width: 6.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required List<Widget> children,
    EdgeInsetsGeometry? padding,
  }) {
    return Container(
      width: double.infinity,
      padding: padding ?? EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildSectionTitle(String title, {String? subtitle}) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              if (subtitle != null) ...[
                SizedBox(height: 4.h),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOverviewStatCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 14.h, horizontal: 10.w),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: color.withOpacity(0.18)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20.sp),
            SizedBox(height: 7.h),
            Text(
              value,
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            SizedBox(height: 3.h),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required String value,
    required Color color,
  }) {
    final selected = _selectedFilter == value;

    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.14) : AppColors.secondaryBg,
          borderRadius: BorderRadius.circular(999.r),
          border: Border.all(
            color: selected ? color.withOpacity(0.26) : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5.sp,
            fontWeight: FontWeight.w700,
            color: selected ? color : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard({
    required int doingCount,
    required int newCount,
    required int pausedCount,
    required int doneCount,
  }) {
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 0),
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 16.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(28.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48.w,
                height: 48.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withOpacity(0.12),
                ),
                child: Icon(
                  Icons.assignment_rounded,
                  color: AppColors.primary,
                  size: 22.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Task của tôi',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Ưu tiên task đang làm trước, sau đó đến task mới nhận.',
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              _buildCircleActionButton(
                icon: Icons.history_rounded,
                onTap: _openCompleteHistory,
                backgroundColor: AppColors.primary,
                iconColor: Colors.white,
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              _buildCountChip(
                icon: Icons.autorenew_rounded,
                label: '$doingCount đang làm',
                color: AppColors.info,
              ),
              _buildCountChip(
                icon: Icons.fiber_new_rounded,
                label: '$newCount mới tạo',
                color: AppColors.warning,
              ),
              _buildCountChip(
                icon: Icons.pause_circle_rounded,
                label: '$pausedCount tạm dừng',
                color: const Color(0xFFF39C12),
              ),
              _buildCountChip(
                icon: Icons.check_circle_rounded,
                label: '$doneCount hoàn thành',
                color: AppColors.success,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTaskActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    required Color backgroundColor,
    required Color foregroundColor,
    bool outlined = false,
  }) {
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18.sp, color: foregroundColor),
        SizedBox(width: 8.w),
        Text(
          label,
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.w800,
            color: foregroundColor,
          ),
        ),
      ],
    );

    if (outlined) {
      return SizedBox(
        height: 46.h,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: AppColors.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.r),
            ),
            backgroundColor: Colors.white,
          ),
          child: child,
        ),
      );
    }

    return SizedBox(
      height: 46.h,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
        ),
        child: child,
      ),
    );
  }

  Widget _buildTaskCard(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final title = _displayValue(data['title'], fallback: 'Chưa có tiêu đề');
    final status = _displayValue(data['status'], fallback: 'Mới tạo');
    final desc = _displayValue(data['description'], fallback: 'Không có mô tả');
    final rawType = (data['type'] ?? '').toString().trim();
    final branchId = (data['branchId'] ?? '').toString().trim();
    final toolIds = _readToolIds(data);
    final updatedAt = data['updatedAt'];
    final createdAt = data['createdAt'];

    final bool canConfirm = status == 'Mới tạo' || status == 'Tạm dừng';
    final bool canComplete = status == 'Đang làm';

    return FutureBuilder<String>(
      future: _getBranchName(branchId),
      builder: (context, snapshot) {
        final branchName = snapshot.data ?? 'Đang tải chi nhánh...';

        return Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.96),
            borderRadius: BorderRadius.circular(24.r),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8.w,
                runSpacing: 8.h,
                children: [
                  _buildStatusBadge(status),
                  _buildTypeBadge(rawType),
                ],
              ),
              SizedBox(height: 12.h),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  height: 1.35,
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                desc,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
              SizedBox(height: 14.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: AppColors.secondaryBg,
                  borderRadius: BorderRadius.circular(18.r),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38.w,
                          height: 38.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.primary.withOpacity(0.12),
                          ),
                          child: Icon(
                            Icons.business_rounded,
                            size: 18.sp,
                            color: AppColors.primary,
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'CHI NHÁNH',
                                style: TextStyle(
                                  fontSize: 10.5.sp,
                                  color: AppColors.textTertiary,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                branchName,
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
                    SizedBox(height: 12.h),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14.r),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'TOOLS',
                                  style: TextStyle(
                                    fontSize: 10.sp,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textTertiary,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                SizedBox(height: 4.h),
                                Text(
                                  '${toolIds.length} thiết bị',
                                  style: TextStyle(
                                    fontSize: 12.5.sp,
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Container(
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14.r),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'CẬP NHẬT',
                                  style: TextStyle(
                                    fontSize: 10.sp,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textTertiary,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                SizedBox(height: 4.h),
                                Text(
                                  _formatTimestamp(updatedAt ?? createdAt),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5.sp,
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: 14.h),
              Row(
                children: [
                  Expanded(
                    child: _buildTaskActionButton(
                      label: 'Chi tiết',
                      icon: Icons.visibility_outlined,
                      onTap: () => _openTaskDetail(doc),
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.textPrimary,
                      outlined: true,
                    ),
                  ),
                  if (canConfirm || canComplete) SizedBox(width: 10.w),
                  if (canConfirm)
                    Expanded(
                      child: _buildTaskActionButton(
                        label: 'Nhận task',
                        icon: Icons.play_circle_fill_rounded,
                        onTap: () => _confirmTask(doc),
                        backgroundColor: AppColors.info,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  if (canComplete)
                    Expanded(
                      child: _buildTaskActionButton(
                        label: 'Hoàn thành',
                        icon: Icons.task_alt_rounded,
                        onTap: () => _openCompleteTask(doc),
                        backgroundColor: AppColors.success,
                        foregroundColor: Colors.white,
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

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72.w,
              height: 72.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.textSecondary.withOpacity(0.08),
              ),
              child: Icon(
                Icons.assignment_late_outlined,
                size: 32.sp,
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              'Bạn chưa có task phù hợp bộ lọc',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              'Khi admin phân công task hoặc khi bạn đổi bộ lọc, danh sách sẽ hiển thị tại đây.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.sp,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(Object error) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
              'Không thể tải danh sách task',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.sp,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_staffId == null) {
      return Scaffold(
        backgroundColor: AppColors.primaryBg,
        body: Center(
          child: Text(
            'Không tìm thấy người dùng đăng nhập',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.pageGradient,
        ),
        child: SafeArea(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _taskServices.getTasksForStaffStream(_staffId!),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _buildErrorState(snapshot.error!);
              }

              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }

              final rawDocs = snapshot.data?.docs ?? [];
              final sortedDocs = _sortTasks(rawDocs);
              final filteredDocs = _applyFilter(sortedDocs);

              int doingCount = 0;
              int newCount = 0;
              int pausedCount = 0;
              int doneCount = 0;

              for (final doc in rawDocs) {
                final status = _displayValue(doc.data()['status'], fallback: '');
                if (status == 'Đang làm') doingCount++;
                if (status == 'Mới tạo') newCount++;
                if (status == 'Tạm dừng') pausedCount++;
                if (status == 'Hoàn thành') doneCount++;
              }

              return FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: Column(
                    children: [
                      _buildHeaderCard(
                        doingCount: doingCount,
                        newCount: newCount,
                        pausedCount: pausedCount,
                        doneCount: doneCount,
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionCard(
                                children: [
                                  _buildSectionTitle(
                                    'Sắp xếp công việc',
                                    subtitle:
                                        'Danh sách đã được ưu tiên theo khả năng xử lý thực tế của staff.',
                                  ),
                                  SizedBox(height: 12.h),
                                  Wrap(
                                    spacing: 8.w,
                                    runSpacing: 8.h,
                                    children: [
                                      _buildFilterChip(
                                        label: 'Tất cả',
                                        value: 'all',
                                        color: AppColors.primary,
                                      ),
                                      _buildFilterChip(
                                        label: 'Đang làm',
                                        value: 'Đang làm',
                                        color: AppColors.info,
                                      ),
                                      _buildFilterChip(
                                        label: 'Mới tạo',
                                        value: 'Mới tạo',
                                        color: AppColors.warning,
                                      ),
                                      _buildFilterChip(
                                        label: 'Tạm dừng',
                                        value: 'Tạm dừng',
                                        color: const Color(0xFFF39C12),
                                      ),
                                      _buildFilterChip(
                                        label: 'Hoàn thành',
                                        value: 'Hoàn thành',
                                        color: AppColors.success,
                                      ),
                                      _buildFilterChip(
                                        label: 'Hủy',
                                        value: 'Hủy',
                                        color: AppColors.error,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              SizedBox(height: 14.h),
                              _buildSectionCard(
                                children: [
                                  _buildSectionTitle(
                                    'Tổng quan hôm nay',
                                    subtitle:
                                        'Ưu tiên 1 là task đang làm, ưu tiên 2 là task mới nhận, sau đó mới tới task tạm dừng.',
                                  ),
                                  SizedBox(height: 14.h),
                                  Row(
                                    children: [
                                      _buildOverviewStatCard(
                                        icon: Icons.autorenew_rounded,
                                        label: 'Đang làm',
                                        value: '$doingCount',
                                        color: AppColors.info,
                                      ),
                                      SizedBox(width: 10.w),
                                      _buildOverviewStatCard(
                                        icon: Icons.fiber_new_rounded,
                                        label: 'Mới tạo',
                                        value: '$newCount',
                                        color: AppColors.warning,
                                      ),
                                      SizedBox(width: 10.w),
                                      _buildOverviewStatCard(
                                        icon: Icons.pause_circle_rounded,
                                        label: 'Tạm dừng',
                                        value: '$pausedCount',
                                        color: const Color(0xFFF39C12),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              SizedBox(height: 14.h),
                              if (filteredDocs.isEmpty)
                                _buildEmptyState()
                              else
                                ...filteredDocs.map((doc) {
                                  return Padding(
                                    padding: EdgeInsets.only(bottom: 12.h),
                                    child: _buildTaskCard(doc),
                                  );
                                }).toList(),
                              SizedBox(height: 8.h),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}